// The bin, run as installed: build-packages.mjs builds the packages from fake archives, and each test lays them out
// in a node_modules folder.
import { after, before, test } from 'node:test'
import assert from 'node:assert/strict'
import { spawn, spawnSync } from 'node:child_process'
import { once } from 'node:events'
import { cp, mkdtemp, readFile, rm, writeFile } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

import { binaryPath } from '../lib/binary.js'
import { buildFromFakeArchives } from './fake-archives.mjs'

const thisPlatformPackage = `odyssey-${process.platform}-${process.arch}`
let root
let packages

before(async () => {
  root = await mkdtemp(join(tmpdir(), 'odyssey-npm-'))
  packages = await buildFromFakeArchives(root)
})

after(() => rm(root, { recursive: true, force: true }))

async function install (...names) {
  const project = await mkdtemp(join(root, 'project-'))
  const scope = join(project, 'node_modules', '@odyscan')
  for (const name of names) await cp(join(packages, name), join(scope, name), { recursive: true })
  return scope
}

function runOdyssey (scope, ...argv) {
  return spawnSync(process.execPath, [join(scope, 'odyssey', 'lib', 'odyssey.js'), ...argv], { encoding: 'utf8' })
}

test('odyssey runs the binary of the platform package with its arguments and exit code', async () => {
  const result = runOdyssey(await install('odyssey', thisPlatformPackage), 'exit', '3')
  assert.equal(result.stdout, 'odyssey exit 3\n', result.stderr)
  assert.equal(result.status, 3)
})

test('odyssey exits with 1 when a signal ends the binary', async () => {
  assert.equal(runOdyssey(await install('odyssey', thisPlatformPackage), 'die').status, 1)
})

// Ctrl+C reaches the whole process group; other signals only the process they are sent to.
for (const [signal, toGroup] of [['SIGINT', true], ['SIGTERM', false]]) {
  test(`odyssey waits for the binary to finish after ${signal}`, async () => {
    const scope = await install('odyssey', thisPlatformPackage)
    const child = spawn(process.execPath, [join(scope, 'odyssey', 'lib', 'odyssey.js'), 'wait'], { detached: true })
    let output = ''
    child.stdout.on('data', data => {
      if (output === '') process.kill(toGroup ? -child.pid : child.pid, signal)
      output += data
    })
    const [status] = await once(child, 'close')
    assert.equal(output, 'odyssey wait\nfinished\n')
    assert.equal(status, 7)
  })
}

test('odyssey says how to reinstall when the platform package is missing', async () => {
  const result = runOdyssey(await install('odyssey'))
  assert.equal(result.status, 1)
  assert.match(result.stderr, new RegExp(`^odyssey: the package @odyscan/${thisPlatformPackage} 1\\.2\\.3 is not installed.*registry has @odyscan/${thisPlatformPackage}\\.\n$`, 's'))
  assert.match(result.stderr, /--include=optional/)
})

test('odyssey does not run a platform package of another version from a parent folder', async () => {
  const scope = await install('odyssey', thisPlatformPackage)
  const manifestPath = join(scope, thisPlatformPackage, 'package.json')
  const manifest = JSON.parse(await readFile(manifestPath, 'utf8'))
  await writeFile(manifestPath, JSON.stringify({ ...manifest, version: '0.0.1' }))
  const result = runOdyssey(scope)
  assert.equal(result.status, 1)
  assert.equal(result.stdout, '')
  assert.match(result.stderr, /1\.2\.3 is not installed/)
})

test('odyssey exits with 1 and a message when the binary cannot run', async () => {
  const scope = await install('odyssey', thisPlatformPackage)
  await rm(join(scope, thisPlatformPackage, 'odyssey'))
  await writeFile(join(scope, thisPlatformPackage, 'odyssey'), 'not executable\n')
  const result = runOdyssey(scope)
  assert.equal(result.status, 1)
  assert.match(result.stderr, /^odyssey: failed to run /)
})

test('binaryPath names the computer when odyssey has no build for it', () => {
  assert.throws(() => binaryPath('freebsd', 'x64'), /^Error: odyssey has no build for freebsd-x64$/)
  assert.throws(() => binaryPath('linux', 'ia32'), /^Error: odyssey has no build for linux-ia32$/)
})
