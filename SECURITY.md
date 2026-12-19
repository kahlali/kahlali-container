# Security Policy

[繁體中文](SECURITY.zh-TW.md)

## Reporting a vulnerability

Please **do not** open a public issue. Report it privately:

- **Preferred:** GitHub private vulnerability reporting ("Report a vulnerability" on the Security tab of the affected repository).
- **If you do not use GitHub:** email **security@kahlali.org**. We do not publish a PGP key yet; if you need encrypted mail, say so in a first message without details and we will arrange it.

Include the build ID (`adb shell getprop ro.cel.os.build_id`, or **System › About › Build number** in the web console; older images: `adb shell getprop ro.cel.os.version` plus the image tag), the host (`host-preflight.sh --json`), steps to reproduce, and the impact you see. **Do not include the admin password or adb private keys.**

What to expect:
- We read every report. Kahlali is maintained by one person, so there is **no guaranteed time** for a reply, an assessment or a fix.
- We will tell you whether we consider it in scope, and what we plan to do about it.
- Coordinated disclosure: we ask for up to **90 days** before public disclosure, shorter if a fix ships sooner or the issue is actively exploited. Reporters are credited unless they prefer not to be.

## How we handle a report

| Step | What happens |
|---|---|
| 1. Acknowledge | We tell you that we have read the report. |
| 2. Triage | We reproduce it, decide scope and severity (CVSS v4.0), and tell you the result. |
| 3. Fix | If we fix it, the fix goes into a later preview release. There is no fixed release schedule. |
| 4. Publish | a GitHub Security Advisory on the affected repository and a line in the release notes, with a CVE where one applies; reporters credited unless they decline |

None of these steps has a guaranteed time. If a vulnerability is being **actively exploited**, tell us so in the first message: we look at it first, and may publish a mitigation before a fix is ready.

Issues in upstream components (AOSP, Mesa, the host kernel …) are reported upstream by us when they affect the image. When a release includes an upstream fix, the release notes say so.

## Supported versions

- Fixes, if any, go only into the **latest preview release**, on a best-effort basis. There is **no committed support period**, no fixed update schedule and no guaranteed patch schedule for the preview.
- We do not promise regular security releases. The release notes of each release state its Android security patch level.
- Support periods and response times for deployed products are part of a commercial agreement, not of this repository.

## Software bill of materials

Each release of the container image comes with an SPDX 2.3 SBOM (`kahlali-container-<version>.spdx.json`) attached to the same GitHub Release, next to the corresponding source bundle. It lists the components we could identify in that image, with their licenses; it is an engineering inventory, not a legal opinion or a warranty that the list is complete.

## Release signing key

Each release manifest is signed with an OpenSSH key; `kahlali-update.sh` verifies it against the public keys in [`kahlali-release-keys.txt`](kahlali-release-keys.txt). Before you trust that file, check that its fingerprint is the one listed here:

```sh
ssh-keygen -lf kahlali-release-keys.txt
```

| Key | SHA256 fingerprint |
|---|---|
| `kahlali-release-1`: in use | `SHA256:D4EF4H2rdoeru3Grdq/ZjCg9uxH4Ie4dDtU7SJJOO/c` |
| `kahlali-release-2`: offline backup | `SHA256:izgr1a9M/bBBzSdqh83a2bM4rFYU9YBpiIEKmluH5uc` |

If the fingerprints differ, do not use the file: download it again from the release page and report it to us (see above).

A release may be signed with either key; we sign with the second one only if the first is lost or exposed. `kahlali-update.sh` trusts the keys in the copy of `kahlali-release-keys.txt` next to it and does not replace that file. If a key stops being valid we say so here and in the release notes; then download the file again and check the fingerprints.

## Scope

In scope: code in Kahlali repositories and the container image we build (system layer, web console, container init, SDK, sample app, porting kit).

The preview image comes without warranty (see [LICENSE-IMAGE](LICENSE-IMAGE), sections 7–8); this policy describes how we handle reports, not a support commitment.

**Out of scope** — please report these to their maintainers:
- the host kernel and host OS that run the container; Docker / LXC themselves;
- upstream Android Open Source Project code we have not changed (report to Google; tell us too if it affects the image);
- your own apps, and builds you modified yourself.

## Known limitations

We list known, unfixed weaknesses here rather than hide them.

- **Password recovery needs host root.** The console has no "forgot password" link, and the image is a user build with no `adb root`. If you lose the admin password, recover it from the host by placing a one-time password in a bootstrap directory mounted at `/cel/bootstrap` (see the README). Anyone with root on the host can do the same, which is why the host itself must be trusted.
- **Only a user build is published.** An authorized adb key gives a shell and app installs, not `adb root`. Even so, the container runs `--privileged`: whoever controls Docker on the host controls the container, so the host itself must be trusted.

- **The container is privileged.** It is meant for evaluation hosts, not for hosts that also run untrusted workloads.
- **No SELinux inside the container.** The Android SELinux policy is not enforced in the container on any host (`getenforce` reports `Disabled`): the host kernel cannot load it next to its own policy. Separation between apps, and between apps and system processes, relies mainly on per-app users (uid), permissions and file permissions. For system properties the image adds a rule of its own: an ordinary app (any app user ID, including its isolated processes) cannot set system properties, and cannot start or stop services through them; the platform's own components, root and an authorized adb shell still can. The other effects of having no SELinux remain. Do not run apps you do not trust in it.

- **The web console is plain HTTP.** Bind its port to `127.0.0.1` (as in the README) and use an SSH tunnel for remote access.

- **Signed with shared community keys.** The image is signed with the Kahlali community keys (`O=Kahlali, CN=Kahlali Community`), not the AOSP test keys. Every copy of the preview uses the same keys; they are not per-product keys. The preview image is not for commercial use as is. For commercial customization, contact us ([Working with us](docs/details.md#working-with-us)); the signing keys are settled there. Re-signing the image yourself is not a way around this (no OS source in this release; LICENSE-IMAGE section 4).

- **The security patch level string may not reflect the fixes included.** The Android 16 base follows the AOSP security branch; release notes state which bulletins are covered.

- The first admin password, if you let the container generate it, stays in the Docker log of that container until the log is rotated or removed. Anyone who can read `docker logs` can already enter the container.

- **No automatic updates, and no fixed update schedule.** Updating is a manual step (`kahlali-update.sh`, see the README); an unattended device stays on the version you installed until you update it.

