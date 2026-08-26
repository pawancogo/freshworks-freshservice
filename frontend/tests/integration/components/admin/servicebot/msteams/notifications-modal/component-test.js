import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { AGENT_NOTIFICATIONS, REQUESTER_NOTIFICATIONS } from 'freshservice/constants/admin/servicebot/msteams';
import { BR_CONFIG_NAME } from 'freshservice/constants/admin/servicebot/common';
import NotificationsModal from 'freshservice/tests/pages/components/admin/servicebot/msteams/notifications-modal';
import MSteams from 'freshservice/tests/pages/components/admin/servicebot/msteams';
import { deepCloneNestedObject } from 'freshservice/utils/common';

const MOCK_RESPONSE = {
	feature_configs: [{
		name: 'virtual_agent',
		configs: {
			'agent_updated': true,
			'reply_added': false,
			'note_added': true,
			'status_or_priority_changed': true,
			'group_updated': true,
			'service_request': true,
			'agent_change_approval': true,
			'requester_ticket_reply_added': false,
			'requester_ticket_resolved': true,
			'requester_service_request_approval': true,
			'requester_change_approval': true,
			'ml_suggestions': true,
			'mandate_business_rules': true
		}
	}]
}
module('Integration | Component | admin/servicebot/msteams/notifications-modal', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	function renderComponent(){
		return render(hbs`<Admin::Servicebot::Msteams::NotificationsModal
				@showNotificationsModal = {{this.showNotificationsModal}}
				@toggleModal = {{this.toggleModal}}
				@isSetupModal = {{this.isSetupModal}}
			/>`);
	}

	hooks.beforeEach(function(){
		this.showNotificationsModal = true;
		this.isSetupModal = false;
		this.toggleModal = ()=>{/*do nothing*/};
		this.server.get('/api/_/msteams', ()=>MOCK_RESPONSE)
	})

  test('it should render side-modal', async function(assert) {
		await renderComponent();
    assert.ok(NotificationsModal.brConfig.isVisible, 'should render br config');
    assert.equal(NotificationsModal.submitBtn.text, this.intl.t('fs.common.update'), 'should render expected submit button text');
		assert.notOk(NotificationsModal.isCustomHeaderVisible, 'should not render custom header on side modal');
		assert.ok(NotificationsModal.isModalTitleVisisble, 'should render modal title');
  });

  test('it should render expected notifications list', async function(assert) {
		await renderComponent();

		const expectedConfigsList = [...AGENT_NOTIFICATIONS(this.intl), ...REQUESTER_NOTIFICATIONS(this.intl)];
		const expectedUncheckedConfigs = ['reply_added', 'requester_ticket_reply_added'];
		const expectedCheckedConfigs = expectedConfigsList.filter(config=>!expectedUncheckedConfigs.includes(config.name)).map(config=>config.name);

		const notificationConfigs = MSteams.settingsPage.notificationConfigsList;
		const renderedConfigsList = [...notificationConfigs[0].configsList, ...notificationConfigs[1].configsList];
		const uncheckedConfigs = renderedConfigsList.filter(config=>!config.input.isChecked).map(config=>config.input.name);
		const checkedConfigs = renderedConfigsList.filter(config=>config.input.isChecked).map(config=>config.input.name);

		assert.deepEqual(uncheckedConfigs, expectedUncheckedConfigs, 'should render expected unchecked notifications');
		assert.deepEqual(checkedConfigs, expectedCheckedConfigs, 'should render expected checked notifications');
		assert.ok(NotificationsModal.brConfig.isToggledOn, 'Business Rule config should be toggled on');
  });

	test('it should save config and close modal', async function(assert) {
		const sinon = getSinonContext();
		const updateConfigsSpy = sinon.stub().returns({});
		const successFlash = spyFlashMessage('success');
		sinon.stub(this, 'toggleModal');

		this.server.put('/api/_/msteams', updateConfigsSpy);

		await renderComponent();

		await NotificationsModal.brConfig.click();
		const notificationConfigs = MSteams.settingsPage.notificationConfigsList[0];
		const notificationCheckbox = notificationConfigs.configsList.findOneBy('input.name', 'reply_added');
		await notificationCheckbox.input.click();
		await NotificationsModal.submitBtn.click();
		const saveRequest = updateConfigsSpy.getCall(0).args[1];
		const updatedConfig = JSON.parse(saveRequest.requestBody).configs;
		assert.notOk(updatedConfig[BR_CONFIG_NAME], 'should update business rule config');
		assert.ok(updatedConfig['reply_added'], 'should update regular checkbox config');
		assert.ok(successFlash.calledOnce, 'should show flash message when saved configs');
		assert.ok(this.toggleModal.calledOnce, 'should close modal after save');
  });

	test('it should show error message when not able to get configs', async function(assert) {
		this.server.get('/api/_/msteams', {}, 500);
		await renderComponent();
		assert.equal(NotificationsModal.errorText,this.intl.t('fs.msteams.unable_to_get_notifications'), 'should show expected error message');
  });

	test('it should show danger flash message when not able to save configs', async function(assert) {
		this.server.put('/api/_/msteams', {}, 500);
		const dangerFlash = spyFlashMessage('danger');
		await renderComponent();
		await NotificationsModal.submitBtn.click();
		assert.ok(dangerFlash.calledOnce, 'should show danger flash message');
  });

	test('it should not show modal if showNotificationsModal is false', async function(assert) {
		this.showNotificationsModal = false;
		await renderComponent();
		assert.notOk(NotificationsModal.isVisible, 'should not show notifications modal');
  });

	test('MSP_ENV: Should show service request approvals only if feature service_catalog is enabled', async function(assert) {
		stubCurrentAccount({
			features: ['service_catalog']
		});
		await renderComponent();
		assert.ok(NotificationsModal.agentServiceRequestConfig.isVisible, 'should show agent service request config');
		assert.ok(NotificationsModal.requesterServiceRequestConfig.isVisible, 'should show requester service request config');
	});

	test('MSP_ENV: Should not show service request approvals when feature service_catalog is not enabled', async function(assert) {
		stubCurrentAccount({
			features: []
		});
		await renderComponent();
		assert.notOk(NotificationsModal.agentServiceRequestConfig.isVisible, 'should not show agent service request config');
		assert.notOk(NotificationsModal.requesterServiceRequestConfig.isVisible, 'should not show requester service request config');
	});

	test('MSP_ENV: Should not show change approvals for agent & contacts', async function(assert) {
		stubCurrentAccount({
			features: []
		});
		stubCurrentUser({
			privileges: []
		});
		await renderComponent();
		assert.notOk(NotificationsModal.agentChangeApprovalConfig.isVisible, 'should not show agent change approval config');
		assert.notOk(NotificationsModal.requesterChangeApprovalConfig.isVisible, 'should not show requester change approval config');
	});

	test('MSP_ENV: Should show change approvals for agent & contacts', async function(assert) {
		stubCurrentAccount({
			features: ['itil_modules']
		});
		stubCurrentUser({
			privileges: ['create_changes', 'manage_changes']
		});
		await renderComponent();
		assert.ok(NotificationsModal.agentChangeApprovalConfig.isVisible, 'should not show agent change approval config');
		assert.ok(NotificationsModal.requesterChangeApprovalConfig.isVisible, 'should not show requester change approval config');
	});

	test('MSP_ENV: Should send tenant_id in request body', async function(assert) {
		assert.expect(3);
		stubCurrentAccount({
			currentWorkspaceId: 3
		})
		const tenant_id = "899f0bae-4047-4272-841a-f5c8c83f50e5";
		this.server.get('/api/_/msteams', ()=>{
			const newResponse = deepCloneNestedObject(MOCK_RESPONSE);
			newResponse.id = tenant_id;
			return newResponse;
		})

		const sinon = getSinonContext();
		const updateConfigsSpy = sinon.stub().returns({});
		const successFlash = spyFlashMessage('success');
		sinon.stub(this, 'toggleModal');

		this.server.put('/api/_/msteams', updateConfigsSpy);

		await renderComponent();
		await NotificationsModal.submitBtn.click();
		const saveRequest = updateConfigsSpy.getCall(0).args[1];
		const updatedConfig = JSON.parse(saveRequest.requestBody);
		assert.equal(updatedConfig.tenant_id, tenant_id, 'should send tenant_id in request body');
		assert.ok(successFlash.calledOnce, 'should show flash message when saved configs');
		assert.ok(this.toggleModal.calledOnce, 'should close modal after save');
	})

	module('Setup modal', function(hooks){
		hooks.beforeEach(function(){
			this.isSetupModal = true;
		});

		test('it should render setup-modal', async function(assert) {
			await renderComponent();
			assert.notOk(NotificationsModal.brConfig.isVisible, 'should not render br config');
			assert.equal(NotificationsModal.submitBtn.text, this.intl.t('fs.common.save'), 'should render expected submit button text');
			assert.ok(NotificationsModal.isCustomHeaderVisible, 'should render custom header on side modal');
			assert.notOk(NotificationsModal.isModalTitleVisisble, 'should not render modal title');
		});

		test('it should not include business rule config on save', async function(assert) {
			const sinon = getSinonContext();
			const updateConfigsSpy = sinon.stub().returns({});
			this.server.put('/api/_/msteams', updateConfigsSpy);

			await renderComponent();

			await NotificationsModal.submitBtn.click();
			const saveRequest = updateConfigsSpy.getCall(0).args[1];
			const updatedConfig = JSON.parse(saveRequest.requestBody).configs;
			assert.notOk(Object.hasOwn(updatedConfig, BR_CONFIG_NAME), 'should not include business rule config');
		});

	})

});
