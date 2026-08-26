import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { run } from '@ember/runloop';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { AUDIENCE_STRINGS } from 'freshservice/constants/dashboard/announcement-widget';

module('Unit | Model | announcement', function(hooks) {
	setupTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		const store = this.owner.lookup('service:store');
		this.announcement = run(() => store.createRecord('announcement', {
			additionalEmails: [],
			sendEmail: true,
			visibility: AUDIENCE_STRINGS.AGENTS_ONLY,
			additionalConfig: {
				email_all_audience: false
			}
		}));
	});

	test('it should pass validation when visibility is not NONE and additionalEmails is not empty', function(assert) {
		this.announcement.set('additionalEmails', ['test@example.com']);
		assert.ok(this.announcement.get('validations.attrs.additionalEmails.isValid'), 'Valid when additionalEmails is provided');
	});

	test('it should fail validation when visibility is not NONE, additionalEmails is empty, and email_all_audience is false', function(assert) {
		this.announcement.set('additionalEmails', []);
		this.announcement.set('additionalConfig.email_all_audience', false);
		assert.notOk(this.announcement.get('validations.attrs.additionalEmails.isValid'), 'Invalid when additionalEmails is empty and email_all_audience is false');
	});

	test('it should fail groupIds validation when visibility is grouped visibility and groupDepartmentIds is empty and groupIds is not present', function(assert) {
		this.announcement.set('visibility', AUDIENCE_STRINGS.GROUPED_VISIBILITY);
		this.announcement.set('groupDepartmentIds', []);
		assert.notOk(this.announcement.get('validations.attrs.groupIds.isValid'), 'should fail validation when groupIds not present');
	});

	test('it should fail groupIds validation when requester groups is chosen and groupIds is not present', function(assert) {
		this.announcement.set('requesters', AUDIENCE_STRINGS.GROUPS);
		assert.notOk(this.announcement.get('validations.attrs.groupIds.isValid'), 'should fail validation when groupIds not present');
	});

	test('it should skip validation when sendEmail is false', function(assert) {
		this.announcement.set('sendEmail', false);
		assert.ok(this.announcement.get('validations.attrs.additionalEmails.isValid'), 'Validation is skipped when sendEmail is false');
	});

	module('multi-slack workspace', function () {

		test('Slack workspace field validation', function (assert) {
			stubCurrentAccount({ temp_features: [] });
			this.announcement.set('additionalConfig.slack.enabled', true); // Slack is enabled

			// Case 1: Should fail validation when workspace is not selected
			assert.notOk(
				this.announcement.get('validations.attrs.additionalConfig.slack.workspace_id.isValid'),
				'Should fail validation when workspace is not selected'
			);

			// Case 2: Should pass validation when workspace is selected
			this.announcement.set('additionalConfig.slack.workspace_id', 'ABCD1234');
			assert.ok(
				this.announcement.get('validations.attrs.additionalConfig.slack.workspace_id.isValid'),
				'Should pass validation when workspace is selected'
			);

			// Case 3: Should skip validation when slack is not enabled
			this.announcement.set('additionalConfig.slack.enabled', false);
			assert.ok(
				this.announcement.get('validations.attrs.additionalConfig.slack.workspace_id.isValid'),
				'Should skip validation when slack is not enabled'
			);
		});
	})

});
