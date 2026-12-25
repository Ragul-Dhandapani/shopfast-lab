// cell-router (directory edition) — Optional O5. CloudFront Function, runtime cloudfront-js-2.0, viewer-request.
//
// Same contract as cell-router.js, plus bucket placement for customers that have no explicit entry:
//   1. customer_id from header "x-customer-id" or query string "?customer_id="
//   2. override:  customer#<id>     -> <cell>          (big / pinned / migrating customers)
//   3. if config#placement == "buckets":
//        bucket = hash(customer_id) % 64,  bucket#<n> -> <cell>   (the long tail — no per-customer key needed)
//      otherwise unknown customers still get 404 (identical to the core lab, so chapter 11 checks keep working)
//   4. cell#<cell> -> active | failing-over   (503 when failing-over)
//   5. cf.selectRequestOriginById(<cell>)
//
// The KVS is a read-only edge copy. The source of truth is DynamoDB table shopfast-lab-cell-directory
// (pk = the same key, value = the same value), pushed to the KVS by scripts/directory-sync.sh.
// The hash below MUST stay identical to bucket_of() in scripts/onboard-customer.sh.

import cf from 'cloudfront';

const kvs = cf.kvs();
const BUCKETS = 64;

function json(statusCode, statusDescription, payload) {
    return {
        statusCode: statusCode,
        statusDescription: statusDescription,
        headers: {
            'content-type': { value: 'application/json' },
            'cache-control': { value: 'no-store' }
        },
        body: JSON.stringify(payload)
    };
}

async function lookup(key) {
    try {
        return await kvs.get(key); // throws when the key does not exist
    } catch (e) {
        return null;
    }
}

// Small deterministic string hash (31-multiplier, kept below 2^31 so plain JS numbers stay exact).
function bucketOf(id) {
    let h = 0;
    for (let i = 0; i < id.length; i++) {
        h = (h * 31 + id.charCodeAt(i)) % 2147483647;
    }
    return h % BUCKETS;
}

async function handler(event) {
    const request = event.request;

    let customerId = null;
    if (request.headers['x-customer-id']) {
        customerId = request.headers['x-customer-id'].value;
    } else if (request.querystring['customer_id']) {
        customerId = request.querystring['customer_id'].value;
    }

    if (!customerId || !/^[0-9]{1,12}$/.test(customerId)) {
        return json(400, 'Bad Request', { error: 'customer_id (header x-customer-id or query string) is required' });
    }

    // Level 1a: explicit override
    let cell = await lookup('customer#' + customerId);
    let via = 'override';

    // Level 1b: bucket placement (only when switched on)
    if (!cell && (await lookup('config#placement')) === 'buckets') {
        const b = bucketOf(customerId);
        cell = await lookup('bucket#' + b);
        via = 'bucket#' + b;
    }

    if (!cell) {
        return json(404, 'Not Found', { error: 'unknown customer', customer_id: customerId });
    }

    // Level 2: cell -> status (missing status is treated as active)
    const status = await lookup('cell#' + cell);
    if (status === 'failing-over') {
        return json(503, 'Service Unavailable', { error: 'temporarily unavailable', cell: cell });
    }

    cf.selectRequestOriginById(cell);

    request.headers['x-customer-id'] = { value: customerId };
    request.headers['x-routed-cell'] = { value: cell };
    request.headers['x-routed-via'] = { value: via };
    return request;
}
