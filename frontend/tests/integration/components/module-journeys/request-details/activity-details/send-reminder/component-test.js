import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import ActivityDetails from 'freshservice/tests/pages/components/module-journey/activity-details/activity-details';
import { JOURNEY_ENTITY_STATUS_MAP } from 'freshservice/constants/module-journeys';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

module('Integration | Component | module-journeys/request-details/activity-details/send-reminder', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentUser({ privileges: ['edit_journey_requests'] });
	});

	hooks.afterEach(async function () {
		await this.store.unloadAll();
		this.owner.destroy('service:store');
	});

	async function renderComponent({ _this, traits, options = {} }) {
		const activityJson = _this.server.create('journey-request-activity', ...traits, options);
		_this.store.pushPayload({ 'journey-request-activity': activityJson });
		_this.activity = _this.store.peekRecord('journey-request-activity', activityJson.id);

		await render(hbs`
			<ModuleJourneys::RequestDetails::ActivityDetails::SendReminder 
				@journeyRequestId = "1"
				@activityDetails  = {{this.activity}}
				@classes          = "btn send-reminder-btn"
				@type             = "button"
			/>`);
	}

	test('it should be able to send reminder for in progress task activity', async function (assert) {
		assert.expect(4);

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress
			}
		});

		await ActivityDetails.clickSendReminderBtn();

		assert.notOk(ActivityDetails.isSendReminderBtnIconVisible, 'Send reminder button icon should be absent after sending reminder');

		assert.ok(ActivityDetails.isReminderSentBtnIconVisible, 'Reminder sent button icon is visible after sending reminder');

		assert.equal(ActivityDetails.sendReminderLabel, this.intl.t('fs.common.reminder_sent'), 'Reminder sent label is present after sending reminder');

		assert.ok(ActivityDetails.isSendReminderBtnDisabled, 'Reminder sent menu item is disabled after sending reminder');
	});

	test('it should display error toaster if send reminder API throws 5XX error', async function (assert) {
		const errorFlashSpy = spyFlashMessage('danger');

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress
			}
		});

		this.server.post('/api/_/journeys/requests/:reqId/activities/:activityId/reminder', {}, 500);

		await ActivityDetails.clickSendReminderBtn();

		assert.ok(errorFlashSpy.calledOnce, 'Send reminder error toaster message is displayed');
	});

});
