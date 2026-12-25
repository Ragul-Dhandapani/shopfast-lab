# tfdoc: Terraform "help" for any resource, data source or nested block

`terraform` has no `help <resource>` command. `tfdoc` fills that gap: it reads the **provider schema** of the folder you're in
and lists which arguments are **REQUIRED**, which are **optional**, which are **read-only** attributes, and which nested
`{ }` blocks exist, plus the exact registry docs link. Works for **any provider** (AWS, Google, Azure, Kubernetes, Helm…).

```text
$ tfdoc aws_s3_bucket_versioning
  block     versioning_configuration { ... }   (list, min 1)  -> tfdoc aws_s3_bucket_versioning.versioning_configuration
  optional  expected_bucket_owner
  optional  mfa
  optional  region
  REQUIRED  bucket
provider: hashicorp/aws (resources)
docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning

$ tfdoc aws_s3_bucket_versioning.versioning_configuration
  optional  mfa_delete
  REQUIRED  status
```

## Quick start: per project / per terminal (nothing installed, no shell config touched)

The function lives in this folder: `tfdoc.sh` (Mac/Linux/WSL/Git Bash) and `tfdoc.ps1` (Windows PowerShell 7).
Load it into the terminal you're working in; it lasts until you close that terminal.

| Machine | Step 1: load it (once per terminal) | Step 2: use it (inside a folder where `terraform init` ran) |
|---|---|---|
| macOS / Linux / WSL / Git Bash | `source ~/shopfast-lab/tools/tfdoc/tfdoc.sh` | `tfdoc aws_s3_bucket_versioning.versioning_configuration` |
| Windows PowerShell 7 | `. $HOME\shopfast-lab\tools\tfdoc\tfdoc.ps1` | `tfdoc aws_s3_bucket_versioning.versioning_configuration` |

Use your clone's real path. Mac/Linux needs `jq`; Windows needs PowerShell 7.
Want it in **every** new terminal automatically? Use the permanent install in sections A/B below instead.

| Platform | Shell | Permanent install |
|---|---|---|
| macOS, Linux, **WSL**, **Git Bash** on Windows | zsh or bash | [A. macOS / Linux](#a-macos--linux--wsl--git-bash) |
| Windows | **PowerShell 7** | [B. Windows PowerShell](#b-windows-powershell-7) |

Each permanent-install section has the same 3 steps: **1. look at what's there now (read-only) → 2. install (backs up, then creates or replaces) → 3. verify.**

---

## A. macOS / Linux / WSL / Git Bash

**Needs:** `terraform`, `jq` (`brew install jq` · `sudo apt install jq` · Git Bash: `winget install jqlang.jq`).
**Installs to:** `~/.tfdoc.sh`, loaded by `~/.zshrc` (zsh) or `~/.bashrc` (bash).

### A1. Look first (read-only, changes nothing)
```bash
echo "shell: $SHELL"
type tfdoc 2>/dev/null | head -5 || echo "tfdoc not loaded in this terminal"
ls -l ~/.tfdoc.sh ~/.tfdoc.zsh 2>/dev/null || echo "no tfdoc file yet"
head -5 ~/.tfdoc.sh 2>/dev/null                     # version line of the current file, if any
grep -n 'tfdoc' ~/.zshrc ~/.bashrc ~/.profile 2>/dev/null || echo "no tfdoc lines in shell config"
```
What you may see:
- *no tfdoc file / no lines* → step A2 creates everything.
- `~/.tfdoc.sh` or the older `~/.tfdoc.zsh` exists → step A2 backs it up as `<file>.bak-<timestamp>` and replaces it.
- a line like `tfdoc() {` **inside** `~/.zshrc`/`~/.bashrc` (pasted by hand) → A2 warns you; delete that block yourself.

### A2. Install or replace (backs up first)
Paste the whole block into the terminal:
```bash
# ---- tfdoc installer for macOS / Linux / WSL / Git Bash (zsh or bash) ----
TFDOC_FILE="$HOME/.tfdoc.sh"
case "$(basename "${SHELL:-bash}")" in
  zsh)  RC="$HOME/.zshrc" ;;
  bash) RC="$HOME/.bashrc" ;;
  *)    RC="$HOME/.profile" ;;
esac
STAMP=$(date +%Y%m%d-%H%M%S)
echo "== tfdoc installer: function file $TFDOC_FILE, shell config $RC"

# 1) back up an existing function file (new name or the older ~/.tfdoc.zsh)
for f in "$TFDOC_FILE" "$HOME/.tfdoc.zsh"; do
  if [ -f "$f" ]; then
    cp "$f" "$f.bak-$STAMP" && echo "   backup: $f -> $f.bak-$STAMP"
  fi
done

# 2) write the new function file (created if missing, replaced if present)
cat > "$TFDOC_FILE" <<'TFDOC_EOF'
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
TFDOC_EOF
echo "   wrote: $TFDOC_FILE"

# 3) make the shell config load it (backup first, only if a change is needed)
touch "$RC"
if ! grep -qxF 'source ~/.tfdoc.sh' "$RC" || grep -qxF 'source ~/.tfdoc.zsh' "$RC"; then
  cp "$RC" "$RC.bak-$STAMP" && echo "   backup: $RC -> $RC.bak-$STAMP"
  grep -vxF 'source ~/.tfdoc.zsh' "$RC.bak-$STAMP" > "$RC"          # drop the old loader line
  grep -qxF 'source ~/.tfdoc.sh' "$RC" || echo 'source ~/.tfdoc.sh' >> "$RC"
  echo "   $RC now loads ~/.tfdoc.sh"
else
  echo "   $RC already loads ~/.tfdoc.sh (unchanged)"
fi
[ -f "$HOME/.tfdoc.zsh" ] && rm "$HOME/.tfdoc.zsh" && echo "   removed old ~/.tfdoc.zsh (backup kept)"

# 4) warn about tfdoc functions pasted straight into the config (not removed automatically)
if grep -nE '^[[:space:]]*(function[[:space:]]+)?tfdoc[[:space:]]*\(\)' "$RC" >/dev/null 2>&1; then
  echo "   WARNING: $RC also defines tfdoc inline - delete that block, or it may override the new one:"
  grep -nE '^[[:space:]]*(function[[:space:]]+)?tfdoc[[:space:]]*\(\)' "$RC"
fi

# 5) load it in this terminal
unset -f tfdoc 2>/dev/null; source "$TFDOC_FILE" && echo "== done: tfdoc v2 loaded. Try: tfdoc aws_s3_bucket_versioning.versioning_configuration"
```
What it does, in order: backs up any existing `~/.tfdoc.sh` / `~/.tfdoc.zsh` → writes the new `~/.tfdoc.sh` → backs up your
shell config and makes it load `~/.tfdoc.sh` (only if needed; running it twice changes nothing) → warns about any `tfdoc`
pasted straight into the config → loads the new version in this terminal.

### A3. Verify
```bash
head -1 ~/.tfdoc.sh                  # "# tfdoc v2: ..."
cd <a folder where terraform init was run>
tfdoc aws_s3_bucket_versioning.versioning_configuration
```

---

## B. Windows PowerShell 7

**Needs:** `terraform`, **PowerShell 7** (`winget install Microsoft.PowerShell`). No `jq` needed: PowerShell reads JSON itself.
The old built-in *Windows PowerShell 5.1* is not supported (no `-AsHashtable`; struggles with the large AWS schema).
**Installs to:** `%USERPROFILE%\tfdoc.ps1`, loaded by your PowerShell `$PROFILE`.

> ⚠️ The PowerShell version mirrors the bash version line by line but was **not** run on a Windows machine when this README
> was written. Run step B3 once and check the output matches the example at the top.

### B1. Look first (read-only, changes nothing)
```powershell
$PSVersionTable.PSVersion                                   # must be 7.x
Get-Command tfdoc -ErrorAction SilentlyContinue             # loaded in this window?
Test-Path "$HOME\tfdoc.ps1"
Get-Content "$HOME\tfdoc.ps1" -TotalCount 5 -ErrorAction SilentlyContinue   # version line, if any
"profile: $PROFILE"
Select-String -Path $PROFILE -Pattern 'tfdoc' -ErrorAction SilentlyContinue  # lines that mention tfdoc
```
If you get *running scripts is disabled* later, allow your own scripts once:
`Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`

### B2. Install or replace (backs up first)
Paste the whole block into PowerShell 7:
```powershell
# ---- tfdoc installer for Windows PowerShell 7 ----
$File  = "$HOME\tfdoc.ps1"
$Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
Write-Host "== tfdoc installer: function file $File, profile $PROFILE"

# 1) back up an existing function file
if (Test-Path $File) { Copy-Item $File "$File.bak-$Stamp"; Write-Host "   backup: $File -> $File.bak-$Stamp" }

# 2) write the new function file (created if missing, replaced if present)
@'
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
'@ | Set-Content -Path $File -Encoding UTF8
Write-Host "   wrote: $File"

# 3) make the profile load it (backup first, only if a change is needed)
$Loader = '. $HOME\tfdoc.ps1'
if (-not (Test-Path $PROFILE)) { New-Item -ItemType File -Path $PROFILE -Force | Out-Null }
if (-not (Select-String -Path $PROFILE -SimpleMatch $Loader -Quiet)) {
  Copy-Item $PROFILE "$PROFILE.bak-$Stamp"; Write-Host "   backup: $PROFILE -> $PROFILE.bak-$Stamp"
  Add-Content -Path $PROFILE -Value $Loader; Write-Host "   profile now loads $File"
} else { Write-Host "   profile already loads $File (unchanged)" }

# 4) warn about a tfdoc function pasted straight into the profile (not removed automatically)
$inline = Select-String -Path $PROFILE -Pattern '^\s*function\s+tfdoc\b'
if ($inline) { Write-Warning "$PROFILE also defines tfdoc inline - delete that block:"; $inline | ForEach-Object { "   line $($_.LineNumber): $($_.Line)" } }

# 5) load it in this window
Remove-Item Function:\tfdoc -ErrorAction SilentlyContinue
. $File
Write-Host "== done: tfdoc v2 loaded. Try: tfdoc aws_s3_bucket_versioning.versioning_configuration"
```

### B3. Verify
```powershell
Get-Content "$HOME\tfdoc.ps1" -TotalCount 1      # "# tfdoc v2: ..."
cd <a folder where terraform init was run>
tfdoc aws_s3_bucket_versioning.versioning_configuration
```

---

## Using tfdoc

| Command | Shows |
|---|---|
| `tfdoc aws_s3_bucket` | arguments and blocks of a resource |
| `tfdoc aws_caller_identity` | a data source (it says `(data-sources)` and links the right page) |
| `tfdoc aws_s3_bucket_versioning.versioning_configuration` | inside a nested block; follow the `-> tfdoc …` hint on each `block` line |
| `tfdoc google_storage_bucket.lifecycle_rule.condition` | any depth, any provider |

How to read the output:
- `REQUIRED`: you must set it · `optional`: has a default · `read-only`: you can only reference it (e.g. `.arn`)
- `block … (list, min 1)`: a nested `{ }` section; `min 1` = required, `min 0` = optional
- It shows the **exact provider version** this folder uses (from `.terraform/`), so it matches your code
- Run it where that provider is initialised: `tfdoc google_storage_bucket` in an AWS-only folder says *not found*
- A few names are both a resource and a data source (e.g. `archive_file`); tfdoc shows the resource

## Roll back / uninstall

| | macOS / Linux | Windows PowerShell |
|---|---|---|
| Go back to the previous version | `cp ~/.tfdoc.sh.bak-<stamp> ~/.tfdoc.sh && source ~/.tfdoc.sh` (or restore `~/.tfdoc.zsh.bak-<stamp>`) | `Copy-Item "$HOME\tfdoc.ps1.bak-<stamp>" "$HOME\tfdoc.ps1"; . $HOME\tfdoc.ps1` |
| Restore the shell config | `cp ~/.zshrc.bak-<stamp> ~/.zshrc` | `Copy-Item "$PROFILE.bak-<stamp>" $PROFILE` |
| Remove completely | `rm ~/.tfdoc.sh` and delete the `source ~/.tfdoc.sh` line | `Remove-Item $HOME\tfdoc.ps1` and delete the `. $HOME\tfdoc.ps1` line from `$PROFILE` |

## Troubleshooting

| Symptom | Fix |
|---|---|
| `command not found: tfdoc` | open a new terminal, or `source ~/.tfdoc.sh` (PowerShell: `. $HOME\tfdoc.ps1`) |
| Still the old output | an older `tfdoc` is still loaded or pasted in the config: A1/B1 shows where; re-run A2/B2 |
| `run 'terraform init' in this folder first` | you're not in an initialised Terraform folder |
| `… not found in the providers of this folder` | typo, or that provider isn't used in this folder |
| `tfdoc needs jq` | install jq (see A) |
| PowerShell: `-AsHashtable` error | you're in Windows PowerShell 5.1; start `pwsh` (7.x) |
