import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import {
	ALERT_ID_PREFIX,
	INCIDENT_ID_PREFIX,
} from 'freshservice/constants/app-constants';
import { ALERT_STATES } from 'freshservice/constants/ams/common';

module('Unit | Model | alert', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);

	// Replace this with your real tests.
	test('it exists', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = store.createRecord('alert', {});
		assert.ok(model);
	});

	test('should create a new record', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = store.createRecord('alert', {
			id: '1',
			subject: 'https://ams-test.freshvvs.com Alert subject 1',
			description: '<div>sample html description</div>',
			incidentId: '55',
			state: 'open',
			additional_info: {
				name: 'VolumeId',
				AlarmName: 'BurstBalance_ThresholdAlarm',
				Statistic: 'AVERAGE',
				Threshold: '95',
				AWSAccountId: '442227716440',
			},
		});
		assert.ok(model);
		assert.equal(
			model.subject,
			'https://ams-test.freshvvs.com Alert subject 1'
		);
		assert.equal(model.id, '1');
		assert.equal(model.description, '<div>sample html description</div>');
		assert.equal(model.displayId, `${ALERT_ID_PREFIX}${model.id}`);
		assert.equal(model.humanDisplayId, `${ALERT_ID_PREFIX}${model.id}`);
		assert.equal(
			model.formattedSubject,
			'https://ams-test.freshvvs.com Alert subject 1',
			'Alert subject start with https:// starts with lowercase letter'
		);
		assert.equal(model.descriptionText, 'https://ams-test.freshvvs.com Alert subject 1');
		assert.equal(model.formattedState, this.intl.t(ALERT_STATES[model.state]));
		assert.equal(
			model.formattedIncidentId,
			`${INCIDENT_ID_PREFIX}${model.incidentId}`
		);
	});

	test('should peek the record', function (assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('alert');
		const payload = {
			alerts: [
				{
					id: '1',
					subject: 'alert subject 1',
					description: '<div>sample html description</div>',
				},
			],
		};
		serializer.pushPayload(store, payload);

		let model = store.peekRecord('alert', 1);
		assert.ok(model);
		assert.equal(model.subject, 'alert subject 1');
		assert.equal(model.id, '1');
		assert.equal(model.formattedSubject, 'Alert subject 1');
		assert.equal(model.description, '<div>sample html description</div>');
		assert.equal(model.descriptionText, 'alert subject 1');
	});
});
