import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | location', function(hooks) {
  setupTest(hooks);

  test('it exists', function(assert) {
    let store = this.owner.lookup('service:store');
    let model = store.createRecord('location', {});
    assert.ok(model);
  });

  test('it has the correct attributes', function(assert) {
    let store = this.owner.lookup('service:store');
    let model = store.createRecord('location', {
      name: 'Test Location',
      locationPath: '/test/location',
      contact_name: 'John Doe',
      email: 'john.doe@example.com',
      phone: '123-456-7890',
      parentLocationId: 1,
      level: 2,
      address: {
        line1: '123 Main St',
        line2: 'Apt 4B',
        city: 'Test City',
        state: 'Test State',
        country: 'Test Country',
        zipcode: '12345'
      },
      createdAt: new Date(),
      updatedAt: new Date(),
      isPrimary: true
    });

    assert.equal(model.name, 'Test Location');
    assert.equal(model.locationPath, '/test/location');
    assert.equal(model.contact_name, 'John Doe');
    assert.equal(model.email, 'john.doe@example.com');
    assert.equal(model.phone, '123-456-7890');
    assert.equal(model.parentLocationId, 1);
    assert.equal(model.level, 2);
    assert.deepEqual(model.address, {
      line1: '123 Main St',
      line2: 'Apt 4B',
      city: 'Test City',
      state: 'Test State',
      country: 'Test Country',
      zipcode: '12345'
    });
    assert.ok(model.createdAt instanceof Date);
    assert.ok(model.updatedAt instanceof Date);
    assert.true(model.isPrimary);
  });
});