import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const source = readFileSync(resolve(root, 'web/firebase-messaging-sw.js'), 'utf8');

function load(windows = []) {
  const steps = [];
  const listeners = {};
  const opened = [];
  const self = {
    location: { origin: 'https://app.test' },
    addEventListener: (type, handler) => {
      steps.push(`listen:${type}`);
      listeners[type] = handler;
    },
    clients: {
      matchAll: async () => windows,
      openWindow: async (url) => opened.push(url),
    },
  };
  const firebase = {
    initializeApp: () => steps.push('firebase'),
    messaging: () => steps.push('messaging'),
  };
  vm.runInNewContext(source, { self, firebase, importScripts: () => steps.push('import'), URL });
  return { steps, opened, click: (data) => click(listeners.notificationclick, data) };
}

async function click(handler, data) {
  let closed = false;
  let stopped = false;
  let pending;
  handler({
    notification: { data, close: () => { closed = true; } },
    stopImmediatePropagation: () => { stopped = true; },
    waitUntil: (promise) => { pending = promise; },
  });
  await pending;
  return { closed, stopped };
}

const push = (notificationId) => ({ FCM_MSG: { data: { notificationId } } });

function client({ visible = false, failFocus = false } = {}) {
  const calls = [];
  return {
    calls,
    visibilityState: visible ? 'visible' : 'hidden',
    focus: async () => {
      if (failFocus) throw new Error('focus refused');
      calls.push('focus');
    },
    postMessage: (message) => calls.push(message.type, message.id),
  };
}

test('listens for clicks before Firebase registers its own listener', () => {
  const { steps } = load();
  assert.ok(steps.indexOf('listen:notificationclick') < steps.indexOf('import'));
  assert.ok(steps.includes('messaging'));
});

test('opens the App at the notification when no window is open', async () => {
  const worker = load();
  const result = await worker.click(push('42'));
  assert.deepEqual(worker.opened, ['/?notification=42']);
  assert.deepEqual(result, { closed: true, stopped: true });
});

test('reuses the open window', async () => {
  const hidden = client();
  const visible = client({ visible: true });
  const worker = load([hidden, visible]);
  await worker.click(push('42'));
  assert.deepEqual(visible.calls, ['focus', 'carenest-open-notification', 42]);
  assert.deepEqual(hidden.calls, []);
  assert.deepEqual(worker.opened, []);
});

test('opens a new window when the old one cannot be focused', async () => {
  const worker = load([client({ failFocus: true })]);
  await worker.click(push('42'));
  assert.deepEqual(worker.opened, ['/?notification=42']);
});

test('opens the home screen when the id is missing or malformed', async () => {
  for (const data of [undefined, push(undefined), push('1&x=2'), push('-3')]) {
    const worker = load();
    await worker.click(data);
    assert.deepEqual(worker.opened, ['/']);
  }
});
