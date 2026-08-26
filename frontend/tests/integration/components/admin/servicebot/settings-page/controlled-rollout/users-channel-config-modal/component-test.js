import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { selectChoose } from 'ember-power-select/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import toggleWithCard from 'freshservice/tests/pages/components/ui-components/toggle-with-card';
import usersChannelConfig from 'freshservice/tests/pages/components/admin/servicebot/settings/controlled-rollout/users-channel-config';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

const REQUESTER1 = {
	id: 'req1',
	details: 'Requester 1 <requester_1@email.com>',
	value: 'Requester 1',
	email: 'requester_1@email.com',
	helpdesk_agent: false,
};
const AGENT1 = {
	id: 'agent1',
	details: 'Agent name <agent_1@email.com>',
	value: 'Agent 1',
	email: 'agent_1@email.com',
	helpdesk_agent: true,
};

module(
	'Integration | Component | admin/servicebot/settings-page/users-channel-config-modal',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(function () {
			this.store = this.owner.lookup('service:store');
			this.set('showEditGroupsModal', true);
			this.set('appName', 'msteams');
			this.closeConfigModalAction = () => {/*do nothing */};
		});

		async function renderComponent() {
			await render(hbs`
				<Admin::Servicebot::SettingsPage::ControlledRollout::UsersChannelConfigModal
					@showUserChannelConfigModal= {{true}}
					@appName			= {{this.appName}}
					@testModeUsers		= {{this.testModeUsers}}
					@channelId			= {{this.channelinkInfo.channelId}}
					@showOnlyUsers		= {{this.showOnlyUsers}}
					@showCreateChannel  = {{this.showCreateChannel}}
					@onCloseConfigModalAction = {{this.closeConfigModalAction}}
					@workspaceId={{this.workspaceId}}
					@workspaceName={{this.workspaceName}}
				 />`)
			}

		test('it renders the modal properties correctly when show users and channel are true', async function (assert) {
			this.showOnlyUsers = true;
			this.showCreateChannel = true;
			await renderComponent();

			assert.ok( usersChannelConfig.configModal.usersDropdown.isVisible, 'User dropdown is rendered' );
			assert.ok( toggleWithCard.toggleWrapper.objectAt(0).toggleCard.isVisible, 'Toggle wrapper is rendered' );

			assert.ok(usersChannelConfig.configModal.submitButton.isDisabled, 'Modal submit button is in disabled state');
			assert.equal(usersChannelConfig.configModal.header.title, this.intl.t('fs.servicebot.controlled_rollout.user_channel_config.modal_title'));
			assert.equal(usersChannelConfig.configModal.submitButton.text, this.intl.t('fs.servicebot.controlled_rollout.user_channel_config.launch_now'));
		});

		test('Toggle should render as checked if the isSelected is sent as true and othe option should be false', async function (assert) {
			this.showOnlyUsers = true;
			this.showCreateChannel = true;
			await renderComponent();

			await toggleWithCard.toggleWrapper.objectAt(0).toggleCard.inputField.click();

			assert.ok(toggleWithCard.toggleWrapper.objectAt(0).toggleCard.inputField.isChecked, 'First toggle card is checked');
			assert.notOk(toggleWithCard.toggleWrapper.objectAt(1).toggleCard.inputField.isChecked, 'Second toggle card is not checked');
		});


		test('it renders only user search dropdown when showUser property is true', async function (assert) {
			this.showOnlyUsers = true;
			this.showCreateChannel = false;
			await renderComponent();

			assert.ok( usersChannelConfig.configModal.usersDropdown.isVisible, 'User dropdown is not rendered' );
			assert.notOk( toggleWithCard.toggleWrapper.objectAt(0).toggleCard.isVisible, 'Toggle wrapper is not rendered' );
			assert.notOk( usersChannelConfig.channelFields.isVisible, 'User dropdown is not rendered' );

			assert.equal(usersChannelConfig.configModal.header.title, this.intl.t('fs.servicebot.controlled_rollout.user_channel_config.user_edit_title'));
			assert.equal(usersChannelConfig.configModal.submitButton.text, this.intl.t('fs.common.update'));
		});

		test('it enbles the submit button only when changes the users list', async function (assert) {
			this.showOnlyUsers = true;
			this.showCreateChannel = false;
			this.testModeUsers = [REQUESTER1, AGENT1];
			await renderComponent();

			assert.ok(usersChannelConfig.configModal.submitButton.isDisabled, 'Modal submit button is in disables state');
			assert.ok( usersChannelConfig.configModal.usersDropdown.isVisible, 'User dropdown is not rendered' );

			await usersChannelConfig.usersField.value
				.objectAt(0)
				.removeBtn.click();
			assert.notOk(usersChannelConfig.configModal.submitButton.isDisabled, 'Modal submit button is in enable state');
		});

		test('it renders only create channel fields when showChannels property is true', async function (assert) {
			this.showOnlyUsers = false;
			this.showCreateChannel = true;
			await renderComponent();

			assert.notOk( usersChannelConfig.configModal.usersDropdown.isVisible, 'User dropdown is not rendered' );
			assert.notOk( toggleWithCard.toggleWrapper.objectAt(0).toggleCard.isVisible, 'Toggle wrapper is not rendered' );
			assert.ok( usersChannelConfig.channelFields.isVisible, 'User dropdown is not rendered' );

			assert.equal(usersChannelConfig.configModal.header.title, this.intl.t('fs.servicebot.controlled_rollout.channel.create_channel'));
			assert.equal(usersChannelConfig.configModal.submitButton.text, this.intl.t('fs.common.create'));
		});

		test('GChat: shows Create space title and Space name label when creating channel only', async function (assert) {
			this.showOnlyUsers = false;
			this.showCreateChannel = true;
			this.appName = 'gchat';
			await renderComponent();

			assert.equal(
				usersChannelConfig.configModal.header.title,
				this.intl.t('fs.gchat.controlled_rollout.channel.create_space'),
				'Modal title uses Create space for gchat'
			);

			const labelEl = document.querySelector('label[for="channel-name-input"]');
			assert.ok(labelEl, 'channel name label exists');
			assert.equal(
				labelEl.textContent.replace('*', '').trim(),
				this.intl.t('fs.gchat.controlled_rollout.channel.space_name'),
				'Channel name label uses Space name for gchat'
			);
		});

		test('GChat: success toast uses testing period copy on submit', async function (assert) {
			const successFlash = spyFlashMessage('success');
			const sinon = getSinonContext();
			sinon.stub(this, 'closeConfigModalAction');

			this.server.put('/api/_/gchat', () => ({}));

			this.showOnlyUsers = true;
			this.showCreateChannel = true;
			this.testModeUsers = [REQUESTER1];
			this.appName = 'gchat';

			await renderComponent();

			await usersChannelConfig.channelFields.channelName.fillIn('freshservice_mee');
			await usersChannelConfig.configModal.submitButton.click();

			assert.ok(successFlash.calledOnce);
			assert.ok(
				successFlash.calledWith(this.intl.t('fs.gchat.controlled_rollout.testing_period_begins')),
				'shows gchat-specific success message'
			);
		});

		test('Submit action performs correctly', async function (assert) {
			const successFlash = spyFlashMessage('success');
			const sinon = getSinonContext();
			sinon.stub(this, 'closeConfigModalAction');

			const updateConfigsSpy = sinon.stub().returns({});

			this.server.put('/api/_/slack', updateConfigsSpy);

			this.showOnlyUsers = true;
			this.showCreateChannel = true;
			this.testModeUsers = [REQUESTER1];
			this.appName = 'slack';

			await renderComponent();

			await usersChannelConfig.channelFields.channelName.fillIn('freshservice_mee');
			assert.notOk(usersChannelConfig.configModal.submitButton.isDisabled, 'Modal submit button is in enable state');

			await usersChannelConfig.configModal.submitButton.click();
			assert.ok(successFlash.calledOnce);
			assert.ok(this.closeConfigModalAction.calledOnce, 'should invoked call back function');
		});



		test('it throws error message properly', async function (assert) {
			this.showCreateChannel = true;
			await renderComponent();

			await usersChannelConfig.configModal.submitButton.click();

			assert.ok(
				usersChannelConfig.channelFields.teamErrorMessage.isVisible,
				'Team error message is shown'
			);
			assert.ok(
				usersChannelConfig.channelFields.channelErrorMessage.isVisible,
				'Channel error message is shown'
			);



			await selectChoose(usersChannelConfig.channelFields.teams.dropdown, 'Quality Assurance');

			assert.notOk(
				usersChannelConfig.channelFields.teamErrorMessage.isVisible,
				'Team error message is not shown'
			);

			await usersChannelConfig.channelFields.channelName.fillIn('freshservice_mee_freshservice_meefreshservice_meefreshservice_meefreshservice_mee');
			assert.equal(usersChannelConfig.channelFields.channelErrorMessage.text, this.intl.t('fs.servicebot.controlled_rollout.user_channel_config.channel_name_length_error'));

			await usersChannelConfig.channelFields.channelName.fillIn('freshservice_mee');
			assert.notOk(
				usersChannelConfig.channelFields.channelErrorMessage.isVisible,
				'Channel error message is not shown'
			);


		});

		test('Should triggers callback actions when modal closec', async function (assert) {
			this.showCreateChannel = true;
			const sinon = getSinonContext();
			sinon.stub(this, 'closeConfigModalAction');

			await renderComponent();

			await usersChannelConfig.channelFields.channelName.fillIn('freshservice_mee');
			await usersChannelConfig.configModal.cancelButton.click();

			assert.ok(this.closeConfigModalAction.calledOnce, 'should invoked call back function');

		});

		test('It should throws an error message on save API failure', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			this.showCreateChannel = true;
			this.appName = 'slack'
			this.server.get('/api/_/msteams', {}, 500);

			await renderComponent();
			await usersChannelConfig.channelFields.channelName.fillIn('freshservice_mee');
			await usersChannelConfig.configModal.submitButton.click();

			assert.ok(dangerFlash.calledOnceWithExactly(this.intl.t('fs.errors.something_went_wrong')), 'It throws an error message');
		});

		module('slack multi-workspace', function(hooks){

			hooks.beforeEach(function(){
				this.workspaceId = 'test-ws';
				this.workspaceName = 'Test WS';
			});

			test('should pass respective workspace id on submit action', async function(assert){

				const sinon = getSinonContext();
				const updateConfigsSpy = sinon.stub().returns({});

				this.server.put('/api/_/slack', updateConfigsSpy);

				this.showOnlyUsers = true;
				this.showCreateChannel = true;
				this.testModeUsers = [REQUESTER1];
				this.appName = 'slack';

				await renderComponent();

				await usersChannelConfig.channelFields.channelName.fillIn('freshservice_mee');
				assert.notOk(usersChannelConfig.configModal.submitButton.isDisabled, 'Modal submit button is in enable state');

				await usersChannelConfig.configModal.submitButton.click();

				const updateCall = updateConfigsSpy.getCall(0);
				const requestBody = JSON.parse(updateCall.args[1].requestBody); //req body is passed as second argument
				assert.equal(requestBody.workspace_id, this.workspaceId, 'should pass respective workspace id in update request');
			});
		})
	}
);
