// SPDX-License-Identifier: GPL-2.0-only
import test from 'node:test';
import assert from 'node:assert/strict';
import { capacityPlan, capacityRequest, overlaySizes } from '../entry/src/main/ets/storage/OverlayCapacity.ts';

const disk = 'harmosail-vm-test.erofs';
const other = 'harmosail-vm-second.erofs';

test('all disk size transitions, reselecting the current size and cancelling', () => {
  for (const current of overlaySizes) {
    for (const target of overlaySizes) {
      const saved = capacityRequest(disk, current, target);
      assert.equal(saved === '', current === target);
      assert.deepEqual(capacityPlan(disk, current, saved, 8192),
        { target, shrinkFrom: current > target ? current : 0 });
      // A completed operation must not repeat, even if preferences lag behind.
      assert.deepEqual(capacityPlan(disk, target, saved, 8192), { target, shrinkFrom: 0 });
      assert.deepEqual(capacityPlan(disk, current, '', target), { target: current, shrinkFrom: 0 });
    }
  }
});

test('a shrink cannot be inferred from a stale default, another image or an invalid request', () => {
  for (const stale of [capacityRequest(other, 8192, 2048), capacityRequest(disk, 4096, 2048),
                        disk + '|8192|1', disk + '|8192|2048 ', '2048', '']) {
    assert.deepEqual(capacityPlan(disk, 8192, stale, 2048), { target: 8192, shrinkFrom: 0 });
  }
  assert.equal(capacityRequest(disk, 8192, 3072), '');
  assert.equal(capacityRequest(disk + '.img', 8192, 2048), '');
  assert.deepEqual(capacityPlan(disk, 0, '', 8192), { target: 0, shrinkFrom: 0 });
  assert.deepEqual(capacityPlan(other, 0, capacityRequest(disk, 2048, 8192), 8192),
    { target: 0, shrinkFrom: 0 });
  assert.deepEqual(capacityPlan(other, 3072, '', 8192), { target: 0, shrinkFrom: 0 });
  assert.deepEqual(capacityPlan('', 4096, '', 1024), { target: 1024, shrinkFrom: 0 });
  assert.deepEqual(capacityPlan('test.android', 8192, '', 0), { target: 0, shrinkFrom: 0 });
});

test('repeated changes leave only the final choice and selecting the current size clears it', () => {
  for (const current of overlaySizes) {
    let pending = '';
    for (let i = 0; i < 1000; ++i) {
      const target = overlaySizes[i % overlaySizes.length];
      pending = capacityRequest(disk, current, target);
      assert.equal(capacityPlan(disk, current, pending, 0).target, target);
      assert.equal(capacityPlan(other, current, pending, 0).target, current);
    }
    pending = capacityRequest(disk, current, current);
    assert.equal(pending, '');
    assert.deepEqual(capacityPlan(disk, current, pending, 0), { target: current, shrinkFrom: 0 });
  }
});
