import test from 'node:test';
import assert from 'node:assert/strict';
import { routeFromHash, routeTop, sectionForRoute, routeForSection, routeForActive } from './routes.js';

test('parses hash routes while ignoring query parameters and normalizing unknown paths', () => {
  assert.equal(routeFromHash('#/quiz'), 'quiz');
  assert.equal(routeFromHash('#/admin/builder?week=12'), 'admin/builder');
  assert.equal(routeFromHash('#/admin/'), 'admin/overview');
  assert.equal(routeFromHash('#/not-a-route'), 'home');
});

test('admin sections map both ways and share a top-level scroll context', () => {
  for (const route of ['admin/overview', 'admin/retakes', 'admin/analytics', 'admin/resets', 'admin/builder', 'admin/feedback']) {
    assert.equal(routeTop(route), 'admin');
    assert.equal(routeForSection(sectionForRoute(route)), route);
  }
  assert.equal(routeTop('results'), 'results');
});

test('active navigation preserves the selected admin route', () => {
  assert.equal(routeForActive('Admin', 'admin/builder'), 'admin/builder');
  assert.equal(routeForActive('Admin', 'quiz'), 'admin/overview');
  assert.equal(routeForActive('Progress'), 'results');
});
