# Where the jobs run

| Workflow | Runner | Why |
|---|---|---|
| `ci.yml` | GitHub's `ubuntu-24.04` | The Dart checks need only Flutter and Git. A pull request from a fork runs `ci.yml` as the fork wrote it, so it must never reach a self-hosted machine. |
| `release.yml`, job `release` | A self-hosted Windows runner with the label `winphone-build`, registered only to the private repository `flutter-winphone-build`. The workflow lives only there | The phone engines and the runner app need Visual Studio 2015's ARM tools, the Windows 10 SDK 10.0.10586 libraries and Visual Studio 2022's compiler, which no GitHub image has. |
| `release.yml`, job `publish` | GitHub's `ubuntu-24.04`, in the private build repository | It fetches the public repository's token from the owner's secret store, whose fetch action needs Linux, then runs `scripts/release-publish.sh`. |

## The Windows runner

- Its paths name no user or machine, since build paths end up inside the binaries; `scripts/release-build.ps1` fails when a shipped file names the build machine or its user.
- `release.yml` runs only for a pushed `v*` tag, the weekly schedule or a manual start, never for a pull request. The Windows job holds `contents: write` and `issues: write` through `GITHUB_TOKEN` and no other secret. Only the publish job gets the public repository's token, a fine-grained token limited to that repository's contents and workflows.
- The runner signs nothing for distribution: the runner template is packaged with a local test certificate and then unpacked, so no signature ships.
- A runner registered to a public repository can be reached by any pull request that edits a workflow to ask for its labels. While this repository is public, the Windows runner must be registered somewhere a fork cannot reach.

The v0.1.0 run failed before its first step: the runner splits a custom shell line at spaces, so `release.yml` names Git Bash as `C:\PROGRA~1\Git\bin\bash.exe`. Plain `bash` on a machine with WSL is WSL's.
