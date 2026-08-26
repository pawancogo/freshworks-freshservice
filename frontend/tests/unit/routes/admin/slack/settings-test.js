import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import EmberObject from '@ember/object';

module('unit | route | admin/slack/settings', function(hooks) {
  setupTest(hooks);

  // Define the mock data
  const mockData = {
    uninstall_in_progress: false,
  };

  test('model hook returns the model from admin.slack', function(assert) {
    let route = this.owner.lookup('route:admin/slack/settings');

    // Mock the modelFor method
    route.modelFor = function() {
      return mockData;
    };

    let model = route.model();
    assert.deepEqual(model, mockData, 'The model hook returns the correct mock data');
  });

  test('setupController sets the controller model', function(assert) {
    let route = this.owner.lookup('route:admin/slack/settings');

    // Create a mock controller using EmberObject
    let controller = EmberObject.create();

    // Call setupController
    route.setupController(controller, mockData);

    assert.deepEqual(controller.get('model'), mockData, 'The controller model is set correctly with mock data');
  });
});
