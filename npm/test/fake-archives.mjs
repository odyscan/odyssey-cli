// Release archives with a shell script in place of the binary, named like the ones the release has.
import { execFileSync } from 'node:child_process'
import { copyFile, mkdir, writeFile } from 'node:fs/promises'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

import { buildPackages } from '../build-packages.mjs'

const fixtures = join(dirname(fileURLToPath(import.meta.url)), 'fixtures')
const script = `
[ "$1" = wait ] && trap 'sleep 0.3; echo finished; exit 7' INT TERM
echo "odyssey $*"
turns=0
while [ "$1" = wait ] && [ $turns -lt 100 ]; do sleep 0.05; turns=$((turns + 1)); done
[ "$1" = die ] && kill -TERM $$
[ "$1" = exit ] && exit "$2"
exit 0
`

export async function writeFakeArchives (dir) {
  await mkdir(dir, { recursive: true })
  await writeFile(join(dir, 'LICENSE.md'), 'license\n')
  for (const rid of ['linux-x64', 'linux-arm64', 'osx-x64', 'osx-arm64']) {
    await writeFile(join(dir, 'odyssey'), `#!/bin/sh\n# fake ${rid}${script}`, { mode: 0o755 })
    execFileSync('tar', ['-czf', join(dir, `odyssey-${rid}.tar.gz`), '-C', dir, 'odyssey', 'LICENSE.md'])
  }
  for (const rid of ['win-x64', 'win-arm64']) {
    await copyFile(join(fixtures, `odyssey-${rid}.zip`), join(dir, `odyssey-${rid}.zip`))
  }
}

export async function buildFromFakeArchives (root) {
  const archives = join(root, 'archives')
  const packages = join(root, 'packages')
  await writeFakeArchives(archives)
  buildPackages('1.2.3', archives, packages)
  return packages
}
