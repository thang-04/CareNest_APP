import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..');

test('dev PWA nginx uses host networking and listens only on loopback', () => {
  const result = spawnSync('docker', ['compose', '-f', 'compose.dev.yaml', 'config', '--format', 'json'], {
    cwd: root, encoding: 'utf8', windowsHide: true,
  });
  assert.equal(result.status, 0, `Compose config failed: ${result.stderr}`);
  const web = JSON.parse(result.stdout).services.web;
  assert.equal(web.network_mode, 'host');
  assert.equal(web.ports, undefined);
  const nginx = readFileSync(resolve(root, 'deploy/nginx.conf'), 'utf8');
  assert.match(nginx, /listen\s+127\.0\.0\.1:18302\s*;/);
});

test('app code is revalidated on every load', () => {
  const nginx = readFileSync(resolve(root, 'deploy/nginx.conf'), 'utf8');
  const block = nginx.match(/location \/ \{([^}]*)\}/)?.[1] ?? '';
  assert.match(block, /add_header Cache-Control "no-cache";/);
});

test('a missing push service worker is a 404, not the index page', () => {
  const nginx = readFileSync(resolve(root, 'deploy/nginx.conf'), 'utf8');
  const block = nginx.match(/location = \/firebase-messaging-sw\.js \{([^}]*)\}/)?.[1] ?? '';
  assert.match(block, /no-cache/);
  assert.match(block, /try_files \$uri =404;/);
});
