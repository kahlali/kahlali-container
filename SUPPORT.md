# Getting help

[繁體中文](SUPPORT.zh-TW.md)

Kahlali is a small project. This page says where each kind of message goes and what you can expect.

## Three ways in

| You have… | Go to | Notes |
|---|---|---|
| **A bug**: something does not work as the documentation says | [Open an issue](https://github.com/kahlali/kahlali-container/issues/new/choose) → *Bug report* | The form asks for the build ID, host platform and steps to reproduce. Attach a diagnostic bundle or `host-preflight.sh --json`. |
| **A question**: how to set something up, whether something is possible | [Discussions › Q&A](https://github.com/kahlali/kahlali-container/discussions/categories/q-a) | Other users can answer too, and the answer stays findable for the next person. |
| **A security vulnerability** | [SECURITY.md](SECURITY.md) | Report it privately. **Do not** open a public issue or discussion. |

Ideas go to [Discussions › Ideas](https://github.com/kahlali/kahlali-container/discussions/categories/ideas) or, when you can describe the problem concretely, to an issue with the *Feature request* form. Devices and apps you built with Kahlali are welcome in [Show and tell](https://github.com/kahlali/kahlali-container/discussions/categories/show-and-tell).

## What to expect

- Issues and discussions are read and sorted when the maintainer can, on a best-effort basis, with no fixed schedule. There is **no guaranteed response time** and no service-level agreement for community support. Kahlali on boards is for demonstration and trial ([Main limitations](README.md#main-limitations)).
- We reply first to reports we can reproduce. A report without a build ID or steps to reproduce gets the `needs-info` label; if the information does not arrive, the issue may be closed. You can reopen it by adding the information.
- Requests outside the project's goal are closed as `out-of-scope`, with a short reason. The goal is that when managed apps on a device crash or hang, Kahlali gets them running again automatically, whether there is one or several. See [CONTRIBUTING.md](CONTRIBUTING.md#scope).
- Security reports go privately, as [SECURITY.md](SECURITY.md) describes, not through issues.

## Before you post

1. Check that you are on the latest preview image; older ones are not fixed (see [SECURITY.md](SECURITY.md#supported-versions)).
2. Search existing issues and discussions.
3. Find your build ID: `adb shell getprop ro.cel.os.build_id`, or **System › About › Build number** in the web console. Older images: `adb shell getprop ro.cel.os.version` plus the image tag.
4. Remove the admin password, adb private keys, tokens, IP and MAC addresses, Wi-Fi names, serial numbers and account names from anything you paste or attach. The console's diagnostic bundle masks these automatically when your image has it; look through the file anyway before uploading.

### If the console won't open

You can still get the build ID and the logs on the host (use your container's name if it is not `kahlali`):

```sh
docker inspect kahlali --format '{{index .Config.Labels "io.lali.build_id"}}'   # build ID
docker inspect kahlali --format '{{.Config.Image}}  {{.State.Status}}'         # image and state
docker logs --since 10m kahlali 2>&1 | grep -v "initial admin password"       # last 10 minutes of the log
```

Check the log for the items in step 4 before you paste it.

## Commercial help

Help with a specific board, app or deployment is outside community support. See *Working with us* in [Kahlali in detail](docs/details.md#working-with-us).
