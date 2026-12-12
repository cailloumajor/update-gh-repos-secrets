# GitHub repositories secrets updater

The script checks every page of repositories owned by the authenticated user,
skips archived and disabled repositories, and lists GitHub Actions secret names.

## Usage

The recommended way to run the updater is `mise run update`.
This command loads the project environment, including variables defined in
`mise.local.toml`, and runs the script with the project's version of GitHub CLI (`gh`).

You can also run `./update.sh` directly if Bash, `gh` and the required environment variables
are already available in your shell.

Both commands write secrets by default. Set `DRY_RUN=true` to preview the selection.

## Configuration

Authenticate with `gh auth login` locally or set `GH_TOKEN` in CI. The account must be able to
read repository metadata and list Actions secrets. Applying updates also requires write access to secrets.

* `SECRET_NAME` names the secret to create or overwrite.
* `FILTER_SECRET_NAME` selects repositories that already have this secret. It defaults to `SECRET_NAME`,
  so existing configurations update only repositories that already have the target secret.
* Set either `SECRET_VALUE` or `SECRET_VALUE_FILE` for updates. The script passes the text to
  `gh secret set` on standard input, preserving trailing newlines. Empty values and files are rejected.
* `DRY_RUN=true` lists matching repositories and their count without reading the file or writing secrets.
  No value is required. The default is `false`.

## Preview the GitHub App migration

Add these settings to the `[env]` section of `mise.local.toml` in the project root.
Git ignores this file. Replace the key path with your own and leave `SECRET_VALUE` unset.

```toml
[env]
FILTER_SECRET_NAME = "RELEASE_PLEASE_TOKEN"
SECRET_NAME = "RELEASE_APP_PRIVATE_KEY"
SECRET_VALUE_FILE = "/secure/path/app.pem"
DRY_RUN = "true"
```

Run `mise run update` and check that the preview lists the nine expected repositories.
To apply the update, change `DRY_RUN` to `"false"` in the file and run `mise run update` again.
Restore `DRY_RUN = "true"` afterward so the next run previews the selection.

The script evaluates the filter again and leaves `RELEASE_PLEASE_TOKEN` intact.
A listing error stops the script. Failed writes are logged and processing continues.
The command exits with a nonzero status if any write failed.

## Tests

Run `mise run test` (Bats) for offline tests with a fake GitHub CLI or `mise run ci` to include lint checks.

## Markdown preview in Helix

With the mise environment active, opening a Markdown file in Helix automatically launches
a live preview in your default browser via `mpls`.
