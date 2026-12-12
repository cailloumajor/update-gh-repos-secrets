#!/usr/bin/env bash
set -euo pipefail

die() {
    echo "$1" >&2
    exit 1
}

# Keep AUTH_TOKEN as the caller-facing option. gh reads GH_TOKEN.
export GH_TOKEN="${AUTH_TOKEN:?AUTH_TOKEN is required}"
: "${SECRET_NAME:?SECRET_NAME is required}"

# By default, only update repositories that already have the target secret.
# A different filter lets us create a new secret wherever the old one exists.
filter=${FILTER_SECRET_NAME:-$SECRET_NAME}

# Normalize the accepted spellings to the Bash builtins true and false.
# This lets us use "$dry_run" as a condition without executing arbitrary input.
case ${DRY_RUN-false} in
    true|TRUE|True|1|t|T) dry_run=true ;;
    false|FALSE|False|0|f|F) dry_run=false ;;
    *) die 'Invalid DRY_RUN' ;;
esac

if [[ -n ${SECRET_VALUE_FILE:-} && -n ${SECRET_VALUE:-} ]]; then
    die 'Set only one of SECRET_VALUE and SECRET_VALUE_FILE'
fi

# Keep the value in the shell and drop the original variables before running gh.
value=${SECRET_VALUE:-}
unset SECRET_VALUE AUTH_TOKEN

# A preview only needs secret names, so it can run without the private key.
if ! "$dry_run"; then
    if [[ -n ${SECRET_VALUE_FILE:-} ]]; then
        [[ -f $SECRET_VALUE_FILE ]] || die 'Expected a regular secret file'
        # Bash strips trailing newlines from $(...). Append a dot so the
        # newlines are internal, then remove just that final dot.
        value=$(cat -- "$SECRET_VALUE_FILE" && printf .)
        value=${value%.}
    fi
    [[ -n $value ]] || die 'Provide a non-empty SECRET_VALUE or SECRET_VALUE_FILE'
fi

# Fetch all active, owned repositories first. If any page fails, set -e
# stops the script before we start writing to a partial list.
repos=$(gh api --paginate '/user/repos?affiliation=owner&per_page=100' \
    --jq '.[] | select(.archived == false and .disabled == false) | .full_name')

matched=0
failed=0
# Feed the list to the loop with <<< so both counters stay in this shell.
while IFS= read -r repo; do
    [[ -n $repo ]] || continue
    names=$(gh api --paginate "/repos/$repo/actions/secrets?per_page=100" --jq '.secrets[].name')
    # Match a whole line literally: TOKEN must not match TOKEN_BACKUP.
    grep -Fxq -- "$filter" <<< "$names" || continue

    ((matched += 1))
    if "$dry_run"; then
        echo "[dry-run] Would set $SECRET_NAME on $repo"
    # Pass the value on stdin to keep it out of command-line arguments.
    # Handle write failures here so the remaining repositories still run.
    elif ! printf '%s' "$value" | gh secret set "$SECRET_NAME" --repo "$repo"; then
        echo "Failed to set $SECRET_NAME on $repo" >&2
        ((failed += 1))
    else
        echo "Set $SECRET_NAME on $repo"
    fi
done <<< "$repos"

echo "$matched repositories matched $filter, $failed writes failed"
# Return 1 if any write failed, regardless of how many succeeded.
exit "$((failed > 0))"
