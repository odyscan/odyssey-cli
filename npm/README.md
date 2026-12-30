# @odyscan/odyssey

The npm package of the `odyssey` CLI, the command-line tool for the Odyssey platform.

```bash
npm install -g @odyscan/odyssey
odyssey login --server https://odyssey.example.com
```

## How it works

`odyssey` is a self-contained program. Each platform has its own npm package that holds it, such as
`@odyscan/odyssey-linux-x64`. `@odyscan/odyssey` lists them all as optional dependencies, so npm installs only the one for
your OS and CPU, from the registry you use. No install script runs, and nothing is downloaded from anywhere else.

If `odyssey` says that a platform package is not installed, npm skipped it. Either optional dependencies were turned off
in a project install (`npm install @odyscan/odyssey --include=optional` turns them on), or your registry does not have the
package.

## Requirements

Node `>= 22`, on Linux, macOS or Windows, each on x64 or arm64. Linux needs glibc, so Alpine does not work.

Every command and the other ways to install are in the
[documentation](https://docs.odyscan.com/platform/odyssey-cli/).

The `odyssey` CLI is not open source: `LICENSE.md` in this package has its licence.
