# Building from source (coming in a later release)

**Status: planned.** The OS source tree is not part of this preview, so there is nothing to build yet. This page tells you what kind of computer to plan for, so you can decide early. The figures come from our own builds of the same Android 16 tree plus the Kahlali layer. We will check the numbers again against the first source release.

You do **not** need any of this to run the container image, to build the [sample app](https://github.com/kahlali/kahlali-sample) or to use the [Porting Kit](https://github.com/kahlali/kahlali-porting-kit). For those, see [Requirements](details.md#requirements) and the "Development machine" section of each of those repositories.

## What to plan for

| | Minimum | Recommended | Basis |
|---|---|---|---|
| **OS** | 64-bit Linux on x86_64 | Ubuntu LTS | The AOSP build requirements. AOSP builds do not support macOS. |
| **CPU** | 8 cores | 16 cores or more | A cold build took 4 h 11 min on 8 cores (*measured*). |
| **RAM** | 64 GB | 96 GB or more | 64 GB is the minimum AOSP states. The 96 GB is *suggested*, so that a parallel build with 16 or more jobs does not run out of memory. We have not measured peak memory for this tree. |
| **Disk** | 400 GB free | 500 GB free, SSD or NVMe | 400 GB is the minimum AOSP states. Our Android 16 (AOSP) tree plus build output used 326 GB (*measured*). The 500 GB is *suggested*: that, plus a compiler cache of up to 80 GB, plus headroom. A second build variant or a second Android version needs about 250 to 300 GB more (*estimated*). |
| **Network** | A fast connection for the first sync | | The source checkout is about 150 to 200 GB on disk, and all of it is downloaded. |

A cold build starts from an empty output directory. A compiler cache keeps compiled files so that later builds can reuse them.

## Build times we have seen

| What | Time | Where it came from |
|---|---|---|
| First full build from an empty output directory | **4 h 11 min** on 8 cores | *Measured*, August 2026. |
| Same, on 24 cores with 20 parallel jobs | 1 to 2 h | *Estimate*, not measured. |
| System image again after a small change | about 2 to 3 min | *Measured*. |
| Whole release flow again after a small change (image, container parts, checks, host tests) | 8 to 11 min | *Measured*, three runs on a 16-thread machine with about 109 GB RAM. This includes the checks, so the build itself takes at most this long. |
| First `repo sync` | 40 min to several hours | *Estimate*. Google rate-limits parallel downloads, so we sync with 4 jobs and retry. |

An incremental build reuses the output of the last build. In such a tree, do not change the compiler-cache setting halfway. It makes every file look changed, and everything is built again.
