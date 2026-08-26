import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';

import Notifications from 'freshservice/tests/pages/components/admin/servicebot/slack/notifications';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

module('Integration | Component | admin/servicebot/slack/additional-configs/notifications/notifications-content', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);

  function renderComponent(){
		return render(hbs`
      <div id='config-notifications-modal'></div>
      <Admin::Servicebot::Slack::AdditionalConfigs::Notifications::NotificationsContent
        @onSuccessCallback = {{this.onSuccessCallback}}
				@isSetupModal      = {{false}}
				@modalId           = "config-notifications-modal"
				@workspaceId		 	 = {{this.workspaceId}}
				@workspaceName		 = {{this.workspaceName}}
    />`);
	}

    hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.createList('slack-notification', 1);
    this.onSuccessCallback = () => {/*do nothing */};
	});

  test('It should render notifications content', async function(assert) {

    await renderComponent();
    assert.ok(Notifications.brRuleToggle.isVisible, 'should render add channels dropdown');
    assert.ok(Notifications.brRuleToggle.isToggledOn, 'should enabled toggle')
    assert.equal(Notifications.updateButton.hasText, this.intl.t('fs.common.update'));
  });

  test('MSP_ENV: should render msp version of notifications content', async function (assert) {
		stubCurrentAccount({
			currentWorkspaceId: 3
		});
	await renderComponent();

	assert.notOk(Notifications.brRuleToggle.isVisible, 'should not render business rule toggle');
    assert.equal(Notifications.updateButton.hasText, this.intl.t('fs.common.update'));
	assert.notOk(Notifications.isMandateBrRuleVisible, 'should not render mandate business rule');
	assert.equal(Notifications.notificationConfigsList.length, 1, 'should render notification configs');
	assert.equal(Notifications.notificationConfigsList[0].title, this.intl.t('fs.servicebot.triggers_for_requesters'), 'should render notification configs title');
  })

  test('It should save the changes properly', async function(assert) {
    const successFlash = spyFlashMessage('success');
	  const sinon = getSinonContext();
    sinon.stub(this, 'onSuccessCallback');
    const updateConfigsSpy = sinon.stub().returns({});
		this.server.put('/api/_/slack', updateConfigsSpy);

		await renderComponent();
    await Notifications.brRuleToggle.click();
    await Notifications.updateButton.click();
		// const saveRequest = updateConfigsSpy.getCall(0).args[1];
		// const updatedConfig = JSON.parse(saveRequest.requestBody).configs;
		assert.notOk(Notifications.brRuleToggle.isToggledOn, 'should update business rule config');
		assert.ok(successFlash.calledOnce, 'should show flash message when saved configs');
		assert.ok(this.onSuccessCallback.calledOnce, 'should close modal after save');
    assert.ok(successFlash.calledOnce, 'should flash message on update channels');
    assert.ok(this.onSuccessCallback.calledOnce, 'should close modal after update successful');
  });

  test('It should disabled the submit button when the server throws 5XX on save call', async function(assert) {
    this.server.get('/api/_/slack', {}, 500);
    await renderComponent();

    assert.ok(Notifications.updateButton.isDisabled);
  });

  test('It should show proper error message when the server throws 5XX on save call', async function(assert) {
    this.server.put('/api/_/slack', {}, 500);

    const dangerFlash = spyFlashMessage('danger');
	  const sinon = getSinonContext();
    sinon.stub(this, 'onSuccessCallback');

    await renderComponent();
    await Notifications.updateButton.click();

		assert.ok(dangerFlash.calledOnce, 'should flash message on update channels');
		assert.notOk(this.onSuccessCallback.calledOnce, 'should not close modal after failure');
  });

	module('slack multi-workspace', function(hooks){

		function overrideSlackAPIResponse(server, response){
			server.get('/api/_/slack', ()=>{
				return response;
			});
		}

		hooks.beforeEach(function(){
			const slackMultiWSResponse = this.server.create('slack-multiworkspace');

			overrideSlackAPIResponse(this.server, slackMultiWSResponse);

			const workspace = slackMultiWSResponse.workspaces[0];
			this.workspaceId = workspace.id;
			this.workspaceName = workspace.name;
		});

		test('should pass respective workspace id on update notifications', async function(assert){
			const sinon = getSinonContext();
			const updateConfigsSpy = sinon.stub().returns({});
			this.server.put('/api/_/slack', updateConfigsSpy);
			await renderComponent();
			await Notifications.updateButton.click();
			const updateCall = updateConfigsSpy.getCall(0);
			const requestBody = JSON.parse(updateCall.args[1].requestBody); //req body is passed as second argument
			assert.equal(requestBody.workspace_id, this.workspaceId, 'should pass respective workspace id in update request');
		});
	})
});
