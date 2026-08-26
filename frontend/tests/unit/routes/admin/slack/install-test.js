import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import EmberObject from '@ember/object';

module('unit | route | admin/slack/install', function(hooks) {
  setupTest(hooks);

  // Define the mock data
  const mockData = {
    uninstall_in_progress: false,
  };

  test('model hook should return the model from admin.slack', function(assert) {
    let route = this.owner.lookup('route:admin/slack/install');

    // Mock the modelFor method
    route.modelFor = function() {
      return mockData;
    };

    let model = route.model();
    assert.deepEqual(model, mockData, 'The model hook should return the correct mock data');
  });

  test('setupController should set the controller model', function(assert) {
    let route = this.owner.lookup('route:admin/slack/install');

    // Create a mock controller using EmberObject
    let controller = EmberObject.create();

    // Call setupController
    route.setupController(controller, mockData);

    assert.deepEqual(controller.get('model'), mockData, 'The controller model should set correctly with mock data');
  });
});
