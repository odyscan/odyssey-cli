#!/usr/bin/env node
// Runs the binary of the platform package npm installed next to this one.
import { spawn } from 'node:child_process'
import { binaryPath } from './binary.js'

function fail (message) {
  console.error(`odyssey: ${message}`)
  process.exitCode = 1
}

function run (binary, argv) {
  const child = spawn(binary, argv, { stdio: 'inherit' })
  child.on('error', error => fail(`failed to run ${binary} (${error.message})`))
  child.on('exit', status => { process.exitCode = status ?? 1 })
  // The terminal sends Ctrl+C to odyssey too, so this process only has to wait for it to finish.
  process.on('SIGINT', () => {})
  for (const signal of ['SIGTERM', 'SIGHUP']) process.on(signal, () => child.kill(signal))
}

try {
  run(binaryPath(), process.argv.slice(2))
} catch (error) {
  fail(error.message)
}
