# Contributing to Kahlali

[繁體中文](CONTRIBUTING.zh-TW.md)

Thank you for your interest. Kahlali is a small project, so please read this first — it saves time on both sides.

## Scope

Kahlali has one goal: **when managed apps on a device crash or hang, Kahlali gets them running again automatically, whether there is one managed app or several.** Changes that serve this goal are welcome. Consumer features and UI polish that does not serve it will be closed as `out-of-scope`, however well made.

## Where to contribute

| Repository | Pull requests | Issues |
|---|---|---|
| `kahlali-porting-kit`, `kahlali-sample`, `kahlali-sdk`, `kahlali-container` (host scripts and docs) | Yes | Yes |
| The container image / system layer (source not public in this preview) | — | Yes: bugs, compatibility reports, feature requests |

Not accepted in any repository:
- Files extracted from vendor images or covered by an NDA.
- Prebuilt binaries without source and a clear license.
- Models, datasets or media without a clear license, or containing personal data (faces, vehicle registration numbers).
- Default endpoints pointing at any real server.

## Before you open an issue

- **Bug in the container**: attach `host-preflight.sh --json`, the image tag, and `docker logs <name>` with the line containing the initial admin password **removed**.
- **Porting Kit**: attach the `kahlali-port-check --json` report for the part that fails.
- **New host**: run `host-preflight.sh` and attach the report. Bring-up for a specific product is commercial work; we will say so plainly.
- **Questions**: use GitHub Discussions (Q&A). Where each kind of message goes: [SUPPORT.md](SUPPORT.md).
- **Security issues**: do **not** open a public issue — see [SECURITY.md](SECURITY.md).

## Response times

There is no guaranteed response time for community issues and pull requests.

## Pull requests

1. Open an issue first for anything larger than a small fix, so we can agree it is in scope.
2. One topic per PR. Keep the existing style of the file you touch.
3. Every new file carries an SPDX header, e.g. `// SPDX-License-Identifier: Apache-2.0`. There is no public CI yet: the maintainer checks the license headers, runs a secret scan and runs the tests before merging.
4. Say how you tested it, on what (host, image tag, device). "Builds" is not "works".
5. Public interfaces — the SDK's AIDL stubs and the console's `/api/v1` — are **add-only**. Removing or changing an existing method will not be merged.

## Developer Certificate of Origin (DCO)

We use the [DCO](https://developercertificate.org/) instead of a CLA. Every commit must be signed off by a person:

```
git commit -s      # adds: Signed-off-by: Your Name <you@example.com>
```

The sign-off means you wrote the change or otherwise have the right to submit it under the repository's license, and that you take responsibility for it.

### AI-assisted contributions

- The `Signed-off-by` must be a human who has read and understood the change and can answer questions about it. An AI tool cannot sign off.
- You are encouraged (not required) to add a trailer such as `Assisted-by: <tool>`. Co-author trailers naming a tool are fine and are not treated as sign-offs.
- Do not submit large generated code whose origin you cannot explain. Maintainers may ask.

## License of contributions

Contributions are accepted under the license of the repository they go into (inbound = outbound). Brand assets do not accept contributions.
