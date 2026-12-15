<!--- Release Notes for v6.0.2 -- Do not move --->
## Concourse kit 6.0.2

This is a small fix release. It changes the order in which the full manifest starts its instance groups, and nothing else.

### Breaking changes

There are none. You don't need to change any environment file or parameter to take this release.

### What to expect on your next deploy

The manifest now lists the database group before the web group and sets `update.serial: true` on the database. BOSH will finish the database before it starts the web nodes, so a deploy on a new environment no longer lets the web node race the database's post-start script. Existing environments will see the instance groups reordered in the deploy diff, and that is the only difference.

### Genesis minimum

This kit needs Genesis 3.1.0 or later, the same as 6.0.1.

### BOSH releases the kit pins

The default manifests pin these releases.

- concourse 8.3.4
- postgres 52
- bpm 1.4.20
- haproxy 14.1.1+2.8.10
- locker 0.2.1
- shout 0.1.0
- slack-notification-resource 9

The `resolute` feature pins newer builds of four of them. Those are bpm 1.4.41, haproxy 16.13.0+3.2.25, locker 0.2.3, and postgres 57.0.0.

### Fixes

The full manifest, the `ocfp` mode, and the `resolute` overlays now start the database before the web nodes. Before this change, BOSH updated the two groups in parallel, and on a fresh deploy the web node could still be waiting for the database when its canary watch ended, which failed the deploy.
