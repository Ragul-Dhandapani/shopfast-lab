// cell-router: CloudFront Function (runtime cloudfront-js-2.0, event type viewer-request).
//
// Sends every request to the cell that owns the customer:
//   1. customer_id from header "x-customer-id" or query string "?customer_id="
//   2. KeyValueStore "cell-map":  customer#<id> -> <cell>,  cell#<cell> -> active | failing-over
//   3. cf.selectRequestOriginById(<cell>)  - origin IDs in the distribution MUST be named
//      exactly dev-cell-1, prd-cell-1, prd-cell-2 (the cell names stored in the KVS).
//
// AWS docs used (verified):
//   KVS helpers (import cf from 'cloudfront'; cf.kvs(); await kvs.get(key) throws if key missing):
//     https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/functions-custom-methods.html
//   Origin selection (cf.selectRequestOriginById(originId), viewer-request + runtime 2.0 only):
//     https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/helper-functions-origin-modification.html
//
// The KVS must be associated with this function. cf.kvs() with no argument uses the associated store.

import cf from 'cloudfront';

const kvs = cf.kvs();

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

    // Level 1: customer -> cell
    const cell = await lookup('customer#' + customerId);
    if (!cell) {
        return json(404, 'Not Found', { error: 'unknown customer', customer_id: customerId });
    }

    // Level 2: cell -> status (missing status is treated as active)
    const status = await lookup('cell#' + cell);
    if (status === 'failing-over') {
        return json(503, 'Service Unavailable', { error: 'temporarily unavailable', cell: cell });
    }

    // Route to the cell's origin (an origin already defined in this distribution).
    cf.selectRequestOriginById(cell);

    // Let the cell (and its logs) see which customer/cell the router picked.
    request.headers['x-customer-id'] = { value: customerId };
    request.headers['x-routed-cell'] = { value: cell };
    return request;
}
