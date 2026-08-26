import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { run } from '@ember/runloop';

module('Unit | Model | document-template', function(hooks) {
  setupTest(hooks);

  test('it exists', function(assert) {
    let store = this.owner.lookup('service:store');
    let model = run(() => store.createRecord('document-template'));

    assert.ok(model, 'The model exists');
  });

  test('it has the correct default attributes', function(assert) {
    let store = this.owner.lookup('service:store');
    let model = run(() => store.createRecord('document-template', {
      name: 'Test Template',
      description: 'Test Description',
      state: 'active',
      workspaceId: 42,
      srLinked: false,
      restricted: true
    }));

    assert.equal(model.name, 'Test Template', 'Name is set correctly');
    assert.equal(model.description, 'Test Description', 'Description is set correctly');
    assert.equal(model.state, 'active', 'State is set correctly');
    assert.equal(model.workspaceId, 42, 'Workspace ID is set correctly');
    assert.notOk(model.srLinked, 'srLinked defaults to false');
    assert.ok(model.restricted, 'Restricted is set correctly');
  });

  test('it computes transformedState correctly', function(assert) {
    let store = this.owner.lookup('service:store');
    let model = run(() => store.createRecord('document-template', {
      state: 'active'
    }));

    assert.equal(model.transformedState, 1, 'Transformed state is mapped correctly for active');
    run(() => model.set('state', 'inactive'));
    assert.equal(model.transformedState, 0, 'Transformed state is mapped correctly for inactive');
  });

  test('it validates presence of name', async function(assert) {
    let store = this.owner.lookup('service:store');
    let model = run(() => store.createRecord('document-template', {
      name: null
    }));

    let { validations } = await model.validate();
    assert.notOk(validations.isValid, 'Validation fails when name is null');
    assert.equal(validations.errors[0].message, "This field can't be blank", "Correct validation msg is shown when validation fails");
  });
});