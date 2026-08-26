import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | post incident report template', function (hooks) {
	setupTest(hooks);

	test('it exists', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = store.createRecord('post-incident-report-template', {});
		assert.ok(model);
	});

	test('should create a new record', function(assert) {
    let store = this.owner.lookup('service:store');
    let model = store.createRecord('post-incident-report-template', {
			id: '1',
			title: 'PIR Template subject 1',
			default: 1,
			state: 1
		});
    assert.ok(model);
		assert.equal(model.title, 'PIR Template subject 1');
		assert.equal(model.id, '1');
		assert.equal(model.state, 1);
  });

	test('should peek the record', function(assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('post-incident-report-template');
		const payload = {
			'post_incident_report_templates': [{
				id: '1',
			title: 'PIR Template subject 1',
			default: 1,
			state: 1
			}]
		}
		serializer.pushPayload(store, payload);

		let pir = 	store.peekRecord('post-incident-report-template', 1)
    assert.ok(pir);
		assert.equal(pir.id, 1);
		assert.equal(pir.title, 'PIR Template subject 1');
		assert.equal(pir.state, 1);
  });
});
