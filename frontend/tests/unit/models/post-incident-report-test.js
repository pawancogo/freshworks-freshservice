import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | post incident report', function (hooks) {
	setupTest(hooks);

	test('it exists', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = store.createRecord('post-incident-report', {});
		assert.ok(model);
	});

	test('should create a new record', function(assert) {
    let store = this.owner.lookup('service:store');
    let model = store.createRecord('post-incident-report', {
			id: '1',
			subject: 'PIR subject 1',
			contentHtml: '<div>sample html</div>',
			ticketId: 1,
			state: 1
		});
    assert.ok(model);
		assert.equal(model.subject, 'PIR subject 1');
		assert.equal(model.id, '1');
		assert.equal(model.contentHtml, '<div>sample html</div>');
  });

	test('should peek the record', function(assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('post-incident-report');
		const payload = {
			'post_incident_reports': [{
				id: 1,
				subject: 'PIR subject 1',
				content_html: '<div>sample html</div>',
				ticket_id: 1,
				state: 1
			}]
		}
		serializer.pushPayload(store, payload);

		let pir = 	store.peekRecord('post-incident-report', 1)
    assert.ok(pir);
		assert.equal(pir.id, 1);
		assert.equal(pir.subject, 'PIR subject 1');
		assert.equal(pir.contentHtml, '<div>sample html</div>');
  });
});
