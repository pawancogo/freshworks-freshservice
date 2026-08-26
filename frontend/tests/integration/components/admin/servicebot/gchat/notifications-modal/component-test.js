import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import {
	GCHAT_AGENT_NOTIFICATIONS,
	GCHAT_REQUESTER_NOTIFICATIONS,
} from 'freshservice/constants/admin/servicebot/gchat';
import { BR_CONFIG_NAME } from 'freshservice/constants/admin/servicebot/common';
import NotificationsModal from 'freshservice/tests/pages/components/admin/servicebot/msteams/notifications-modal';
import MSteams from 'freshservice/tests/pages/components/admin/servicebot/msteams';

const MOCK_RESPONSE = {
	feature_configs: [
		{
			name: 'virtual_agent',
			configs: {
				notifications: {
					ticket_reply: false,
					ticket_status_change: true,
					sr_approval: true,
					change_approval: true,
				},
				mandate_business_rules: true,
			},
		},
	],
};

module(
	'Integration | Component | admin/servicebot/gchat/notifications-modal',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);
		setupMirage(hooks);

		function renderComponent() {
			return render(hbs`
				<Admin::Servicebot::Gchat::NotificationsModal
					@showNotificationsModal={{this.showNotificationsModal}}
					@toggleModal={{this.toggleModal}}
					@isSetupModal={{this.isSetupModal}}
				/>
			`);
		}

		hooks.beforeEach(function () {
			this.showNotificationsModal = true;
			this.isSetupModal = false;
			this.toggleModal = () => {};
			this.server.get('/api/_/gchat', () => MOCK_RESPONSE);
		});

		test('it should render side-modal', async function (assert) {
			await renderComponent();
			await settled();

			assert.ok(NotificationsModal.brConfig.isVisible, 'should render br config');
			assert.equal(
				NotificationsModal.submitBtn.text,
				this.intl.t('fs.common.update'),
				'should render expected submit button text'
			);
			assert.notOk(
				NotificationsModal.isCustomHeaderVisible,
				'should not render custom header on side modal'
			);
			assert.ok(NotificationsModal.isModalTitleVisisble, 'should render modal title');
		});

		test('it should render expected notifications list', async function (assert) {
			await renderComponent();
			await settled();

			const expectedConfigsList = [
				...GCHAT_AGENT_NOTIFICATIONS(this.intl),
				...GCHAT_REQUESTER_NOTIFICATIONS(this.intl),
			];
			const expectedUncheckedConfigs = ['ticket_reply'];
			const expectedCheckedConfigs = expectedConfigsList
				.filter((config) => !expectedUncheckedConfigs.includes(config.name))
				.map((config) => config.name);

			const notificationConfigs = MSteams.settingsPage.notificationConfigsList;
			const renderedConfigsList = [
				...notificationConfigs[0].configsList,
				...notificationConfigs[1].configsList,
			];
			const uncheckedConfigs = renderedConfigsList
				.filter((config) => !config.input.isChecked)
				.map((config) => config.input.name);
			const checkedConfigs = renderedConfigsList
				.filter((config) => config.input.isChecked)
				.map((config) => config.input.name);

			assert.deepEqual(
				uncheckedConfigs,
				expectedUncheckedConfigs,
				'should render expected unchecked notifications'
			);
			assert.deepEqual(
				checkedConfigs,
				expectedCheckedConfigs,
				'should render expected checked notifications'
			);
			assert.ok(
				NotificationsModal.brConfig.isToggledOn,
				'Business Rule config should be toggled on'
			);
		});

		test('it should save config and close modal', async function (assert) {
			const sinon = getSinonContext();
			const updateConfigsSpy = sinon.stub().returns({});
			const successFlash = spyFlashMessage('success');
			sinon.stub(this, 'toggleModal');

			this.server.put('/api/_/gchat', updateConfigsSpy);

			await renderComponent();
			await settled();

			await NotificationsModal.brConfig.click();
			const notificationConfigs = MSteams.settingsPage.notificationConfigsList[0];
			const notificationCheckbox = notificationConfigs.configsList.findOneBy(
				'input.name',
				'ticket_reply'
			);
			await notificationCheckbox.input.click();
			await NotificationsModal.submitBtn.click();

			const saveRequest = updateConfigsSpy.getCall(0).args[1];
			const updatedConfig = JSON.parse(saveRequest.requestBody).configs;
			assert.notOk(updatedConfig.mandate_business_rules, 'should update business rule config');
			assert.ok(updatedConfig.notifications.ticket_reply, 'should update ticket_reply in notifications');
			assert.ok(
				successFlash.calledWith(this.intl.t('fs.gchat.notifications_changes_saved')),
				'should show gchat success flash when saved'
			);
			assert.ok(this.toggleModal.calledOnce, 'should close modal after save');
		});

		test('it should show error message when not able to get configs', async function (assert) {
			this.server.get('/api/_/gchat', {}, 500);
			await renderComponent();
			await settled();

			assert.equal(
				NotificationsModal.errorText,
				this.intl.t('fs.gchat.unable_to_get_notifications'),
				'should show expected error message'
			);
		});

		test('it should show danger flash message when not able to save configs', async function (assert) {
			this.server.put('/api/_/gchat', {}, 500);
			const dangerFlash = spyFlashMessage('danger');

			await renderComponent();
			await settled();

			await NotificationsModal.submitBtn.click();
			assert.ok(dangerFlash.calledOnce, 'should show danger flash message');
		});

		test('it should not show modal if showNotificationsModal is false', async function (assert) {
			this.showNotificationsModal = false;
			await renderComponent();
			await settled();

			assert.notOk(NotificationsModal.isVisible, 'should not show notifications modal');
		});

		module('Setup modal', function (setupHooks) {
			setupHooks.beforeEach(function () {
				this.isSetupModal = true;
			});

			test('it should render setup-modal', async function (assert) {
				await renderComponent();
				await settled();

				assert.notOk(NotificationsModal.brConfig.isVisible, 'should not render br config');
				assert.equal(
					NotificationsModal.submitBtn.text,
					this.intl.t('fs.common.save'),
					'should render expected submit button text'
				);
				assert.ok(
					NotificationsModal.isCustomHeaderVisible,
					'should render custom header on setup modal'
				);
				assert.notOk(
					NotificationsModal.isModalTitleVisisble,
					'should not render modal title'
				);
			});

			test('it should not include business rule config on save', async function (assert) {
				const sinon = getSinonContext();
				const updateConfigsSpy = sinon.stub().returns({});
				this.server.put('/api/_/gchat', updateConfigsSpy);

				await renderComponent();
				await settled();

				await NotificationsModal.submitBtn.click();
				const saveRequest = updateConfigsSpy.getCall(0).args[1];
				const updatedConfig = JSON.parse(saveRequest.requestBody).configs;
				assert.notOk(
					Object.hasOwn(updatedConfig, BR_CONFIG_NAME),
					'should not include business rule config'
				);
			});
		});
	}
);
