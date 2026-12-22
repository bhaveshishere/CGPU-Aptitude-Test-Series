import test from 'node:test';
import assert from 'node:assert/strict';
import { routeFromPath, pathForRoute, routeTop, sectionForRoute, routeForSection, routeForActive } from './routes.js';

test('maps clean paths to routes and normalizes unknown paths', () => {
  assert.equal(routeFromPath('/'), 'home');
  assert.equal(routeFromPath('/quiz'), 'quiz');
  assert.equal(routeFromPath('/admin/builder/'), 'admin/builder');
  assert.equal(routeFromPath('/admin/'), 'admin/overview');
  assert.equal(routeFromPath('/not-a-route'), 'home');
  assert.equal(pathForRoute('home'), '/');
  assert.equal(pathForRoute('admin/builder'), '/admin/builder');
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
