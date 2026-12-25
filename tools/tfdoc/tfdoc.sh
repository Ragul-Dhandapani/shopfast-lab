# tfdoc v2: list a Terraform resource's / data source's arguments from the provider schema
#   tfdoc aws_s3_bucket_versioning
#   tfdoc aws_s3_bucket_versioning.versioning_configuration
#   tfdoc google_storage_bucket.lifecycle_rule.condition
# Run it inside a folder where `terraform init` has been done. Needs: terraform, jq.
tfdoc() {
  local t=${1%%.*} path_="" json src kind name
  [[ -z $1 ]] && { echo "usage: tfdoc <resource_or_data_source>[.<nested_block>...]"; return 1; }
  command -v jq >/dev/null || { echo "tfdoc needs jq (mac: brew install jq | linux/WSL: sudo apt install jq | Git Bash: winget install jqlang.jq)"; return 1; }
  [[ $1 == *.* ]] && path_=${1#*.}
  json=$(terraform providers schema -json 2>/dev/null) || { echo "run 'terraform init' in this folder first"; return 1; }
  read src kind < <(jq -r --arg t "$t" '.provider_schemas | to_entries[] |
      if .value.resource_schemas[$t] then "\(.key) resources" elif .value.data_source_schemas[$t] then "\(.key) data-sources" else empty end' <<<"$json" | head -1)
  [[ -z $src ]] && { echo "$t: not found in the providers of this folder"; return 1; }
  jq -r --arg t "$t" --arg s "$src" --arg p "$path_" '
    (.provider_schemas[$s] | (.resource_schemas[$t] // .data_source_schemas[$t]) | .block) as $root |
    (if $p == "" then [] else ($p | split(".")) end) as $parts |
    (reduce $parts[] as $k ($root; if . == null then null else .block_types[$k].block end)) as $b |
    if $b == null then "  no nested block \"\($p)\" - run tfdoc \($t) to see the blocks it has"
    else
      (($b.attributes // {}) | to_entries[] | select(.key != "id") |
         "  \(if .value.required then "REQUIRED" elif .value.optional then "optional" else "read-only" end)\t\(.key)"),
      (($b.block_types // {}) | to_entries[] |
         "  block   \t\(.key) { ... }   (\(.value.nesting_mode), min \(.value.min_items // 0))  -> tfdoc \($t).\(if $p == "" then "" else $p + "." end)\(.key)")
    end' <<<"$json" | sort
  name=${t#*_}; src=${src#registry.terraform.io/}
  echo "provider: $src ($kind)"
  echo "docs: https://registry.terraform.io/providers/$src/latest/docs/$kind/$name"
}
