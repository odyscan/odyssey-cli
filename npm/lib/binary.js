import { createRequire } from 'node:module'

const require = createRequire(import.meta.url)

// `rid` is the name .NET and the release archives use for the platform.
export const PLATFORMS = [
  { os: 'linux', cpu: 'x64', rid: 'linux-x64', binary: 'odyssey' },
  { os: 'linux', cpu: 'arm64', rid: 'linux-arm64', binary: 'odyssey' },
  { os: 'darwin', cpu: 'x64', rid: 'osx-x64', binary: 'odyssey' },
  { os: 'darwin', cpu: 'arm64', rid: 'osx-arm64', binary: 'odyssey' },
  { os: 'win32', cpu: 'x64', rid: 'win-x64', binary: 'odyssey.exe' },
  { os: 'win32', cpu: 'arm64', rid: 'win-arm64', binary: 'odyssey.exe' },
]

export function packageName ({ os, cpu }) {
  return `@odyscan/odyssey-${os}-${cpu}`
}

export function binaryPath (os = process.platform, cpu = process.arch) {
  const platform = PLATFORMS.find(candidate => candidate.os === os && candidate.cpu === cpu)
  if (platform === undefined) throw new Error(`odyssey has no build for ${os}-${cpu}`)
  const name = packageName(platform)
  const { version } = require('../package.json')
  if (installedVersion(name) !== version) {
    throw new Error(`the package ${name} ${version} is not installed, and it holds the odyssey program for this computer.\n` +
      'Install @odyscan/odyssey again with optional dependencies turned on (npm: --include=optional).\n' +
      `If that does not help, check that your npm registry has ${name}.`)
  }
  return require.resolve(`${name}/${platform.binary}`)
}

// Node also looks in parent folders, so what it finds can be another version.
function installedVersion (name) {
  try {
    return require(`${name}/package.json`).version
  } catch {
    return undefined
  }
}
