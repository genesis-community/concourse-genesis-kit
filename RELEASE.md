# Unreleased

This release makes a fresh `full` or `ocfp` deploy update the database before the web nodes, so the first deploy no longer fails with `'web/... (0)' is not running after update`.

## Fixes

- **The `db` instance group now updates before `web`, and it updates serially.** The kit's `update` block sets `serial: false`, and BOSH updates consecutive non-serial instance groups in parallel. Because `web` was listed before `db`, BOSH started both at once on a fresh deploy. The web job started before the database's post-start had finished, so it was not running when its 60-second canary watch ended, and the deploy failed. The `db` group now comes first in the `full` manifest and carries `update: {serial: true}`, so BOSH finishes it before it starts `haproxy` and `web`. The `ocfp` mode and the resolute overlays build on the `full` manifest, so they get the same order. The `small-footprint` mode runs postgres and web on one VM, and an environment with `external-db` has no `db` group, so neither is affected.

## Operator actions

None. The change affects the order of an update and not the shape of the deployment. An existing environment sees the new instance group order in its manifest, and BOSH does not recreate any VM because of it.

# v6.0.1

This patch release makes `genesis check` catch an `ocfp` vault URL that Concourse 8.3.4 would refuse, and it makes the kit's check hook fail when any of its checks fails.

## Fixes

- **The `ocfp` feature now checks that the vault URL is an http(s) URL.** Concourse 8.3.1 and later refuse to start the web node when the vault URL has no scheme, and the web job then fails with `credential manager 'vault' misconfigured: invalid scheme ""`. When `params.vault_url` is unset, the `ocfp` overlay falls back to `$GENESIS_TARGET_VAULT`, and that variable holds the vault's name instead of its URL when the deployment repository refers to its vault by name. Concourse 8.2.2 accepted the name without complaint, so an environment like that deployed cleanly on v5.1.0 and breaks on its first v6.0.0 deploy. The check now stops the deploy before it starts, and it tells the operator to set `params.vault_url`.

- **The check hook now fails when one of its checks fails.** It used to report the error and then pass anyway, so a deploy went ahead when `ocfp` and `workers` were both enabled, when more than one authentication method was enabled, or when `vault-approle` was enabled without `vault`. Those environments now stop at `genesis check`.

## Operator actions

1. If an `ocfp` environment does not set `params.vault_url`, run `genesis <env> check` before you deploy v6.0.1 or v6.0.0. If the check reports that the vault URL is not an http(s) URL, set `params.vault_url` to the URL of the vault that holds the concourse AppRole credentials, for example `vault_url: https://10.0.0.5`.

2. If `genesis check` now fails on a feature combination it used to let through, fix the environment file as the error message describes. Those combinations never worked, and the check only reported them before.
