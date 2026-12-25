# tfdoc v2: list a Terraform resource's / data source's arguments from the provider schema
#   tfdoc aws_s3_bucket_versioning
#   tfdoc aws_s3_bucket_versioning.versioning_configuration
# Run it inside a folder where `terraform init` has been done. Needs PowerShell 7.
function tfdoc {
  param([Parameter(Mandatory)][string]$Name)
  $parts = $Name.Split('.'); $type = $parts[0]; $path = @($parts | Select-Object -Skip 1)
  $raw = terraform providers schema -json 2>$null
  if ($LASTEXITCODE -ne 0 -or -not $raw) { "run 'terraform init' in this folder first"; return }
  $schema = $raw | ConvertFrom-Json -AsHashtable -Depth 200
  $src = $null; $kind = $null; $root = $null
  foreach ($p in $schema.provider_schemas.GetEnumerator()) {
    if ($p.Value.resource_schemas -and $p.Value.resource_schemas.ContainsKey($type)) { $src=$p.Key; $kind='resources'; $root=$p.Value.resource_schemas[$type].block; break }
    if ($p.Value.data_source_schemas -and $p.Value.data_source_schemas.ContainsKey($type)) { $src=$p.Key; $kind='data-sources'; $root=$p.Value.data_source_schemas[$type].block; break }
  }
  if (-not $src) { "${type}: not found in the providers of this folder"; return }
  $b = $root
  foreach ($k in $path) { if ($b -and $b.block_types -and $b.block_types.ContainsKey($k)) { $b = $b.block_types[$k].block } else { $b = $null; break } }
  if (-not $b) { "  no nested block `"$($path -join '.')`" - run tfdoc $type to see the blocks it has" }
  else {
    $lines = @()
    if ($b.attributes) { foreach ($a in $b.attributes.GetEnumerator()) {
      if ($a.Key -eq 'id') { continue }
      $req = if ($a.Value.required) {'REQUIRED'} elseif ($a.Value.optional) {'optional'} else {'read-only'}
      $lines += "  $req`t$($a.Key)" } }
    if ($b.block_types) { foreach ($bt in $b.block_types.GetEnumerator()) {
      $prefix = if ($path.Count) { ($path -join '.') + '.' } else { '' }
      $min = if ($bt.Value.min_items) { $bt.Value.min_items } else { 0 }
      $lines += "  block   `t$($bt.Key) { ... }   ($($bt.Value.nesting_mode), min $min)  -> tfdoc $type.$prefix$($bt.Key)" } }
    $lines | Sort-Object
  }
  $short = $type.Substring($type.IndexOf('_') + 1)
  $prov  = $src -replace '^registry\.terraform\.io/', ''
  "provider: $prov ($kind)"
  "docs: https://registry.terraform.io/providers/$prov/latest/docs/$kind/$short"
}
