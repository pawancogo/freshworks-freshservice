import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | communication', function (hooks) {
	setupTest(hooks);

	test('zoomMeetingInfo returns null when no communication channels', function (assert) {
		let store = this.owner.lookup('service:store');
		let communication = store.createRecord('communication', {});
		let zoomMeetingInfo = communication.zoomMeetingInfo;

		assert.equal(zoomMeetingInfo, null);
	});

	test('zoomMeetingInfo returns correct metaInfo details', function (assert) {
		let store = this.owner.lookup('service:store');
		let metaInfo = {
			join_url: 'https://zoom.us/j/123456789',
			meeting_id: '123456789',
			meeting_password: 'securepass',
			status: 'started',
		};
		let channel = store.createRecord('communication-channel', { metaInfo });
		let communication = store.createRecord('communication', {
			communicationChannels: [channel],
		});
		let zoomMeetingInfo = communication.zoomMeetingInfo;
		assert.deepEqual(
			zoomMeetingInfo,
			{
				joinUrl: 'https://zoom.us/j/123456789',
				meetingId: '123456789',
				meetingPassword: 'securepass',
				status: 'started',
			},
			'zoomMeetingInfo returns expected values from metaInfo'
		);
	});
});
