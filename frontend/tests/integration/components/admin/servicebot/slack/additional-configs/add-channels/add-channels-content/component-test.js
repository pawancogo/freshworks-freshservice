import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { clickTrigger, selectChoose } from 'ember-power-select/test-support/helpers';
import AddChannelsModal from 'freshservice/tests/pages/components/admin/servicebot/slack/add-channels';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | admin/servicebot/slack/additional-configs/add-channels/add-channels-content', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);

  function renderComponent(){
		return render(hbs`
      <div id='add-channel-footer'></div>
      <Admin::Servicebot::Slack::AdditionalConfigs::AddChannels::AddChannelsContent
				@toggleModal = {{this.toggleModal}}
				@modalId = "add-channel-footer"
				@workspaceId = {{this.workspaceId}}
				@workspaceName = {{this.workspaceName}}
    />`);
	}

  hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.createList('channel-group', 10);

    this.channelList = this.server.schema.db.channelGroups;
	  this.whitelistChannels = this.channelList.filter(channel => channel.is_whitelisted);
    this.channelOptions =  this.channelList.filter(channel => !channel.is_whitelisted);
    this.toggleModal = () => {/*do nothing */};
	});


  test('It should render add channels dropdown and auto responce dropdown', async function(assert) {

    await renderComponent();
    assert.ok(AddChannelsModal.dropdown.isVisible, 'should render add channels dropdown');
    assert.notOk(AddChannelsModal.autoResponse.isVisible, 'should not render auto incident dropdown');
  });

  test('It should render expected options in dropdown', async function(assert) {
    const channelList = this.server.schema.db.channelGroups;
		const whitelistChannels = channelList.filter(channel => channel.is_whitelisted);
    const translationParams = {
			selectedCountClass:'',
			selectedCount: whitelistChannels.length,
			selectionLimit: 10
		}
		await renderComponent();

    assert.deepEqual(whitelistChannels.length, AddChannelsModal.options.length, 'should show selected channels');
    assert.equal(AddChannelsModal.dropdownSummaryText ,this.intl.t('fs.servicebot.x_of_y_channels_selected', translationParams), 'should render channels count');
  });

  test('It should show the auto incident toggle only when va_auto_incident_creation is enable', async function(assert) {

    stubCurrentAccount({ temp_features: ['va_auto_incident_creation'] })
    await renderComponent();

    assert.ok(AddChannelsModal.autoResponse.isVisible, 'should render auto incident dropdown');
  });

  test('It should save the changes properly', async function(assert) {
    stubCurrentAccount({ temp_features: ['va_auto_incident_creation'] });

    this.server.put('/api/_/slack', () => {
      return new Response(204, {}, {});
    });

    const successFlash = spyFlashMessage('success');
		const sinon = getSinonContext();
    sinon.stub(this, 'toggleModal');

    await renderComponent();

    await clickTrigger('[data-test-id="add-channels-dropdown"] .ember-basic-dropdown');
    await selectChoose('[data-test-id="add-channels-dropdown"] .ember-basic-dropdown', '#'+this.channelOptions[0].channel_name);

    assert.equal(this.whitelistChannels.length + 1, AddChannelsModal.options.length, 'should show selected option');

    await AddChannelsModal.autoResponse.click();

    await AddChannelsModal.updateButton.click();
		assert.ok(successFlash.calledOnce, 'should flash message on update channels');
		assert.ok(this.toggleModal.calledOnce, 'should close modal after update successful');
  });

  test('It should show proper error message when the server throws 5XX', async function(assert) {
    stubCurrentAccount({ temp_features: ['va_auto_incident_creation'] });
    this.server.put('/api/_/slack', {}, 500);

    const dangerFlash = spyFlashMessage('danger');
		const sinon = getSinonContext();
    sinon.stub(this, 'toggleModal');

    await renderComponent();

    await clickTrigger('[data-test-id="add-channels-dropdown"] .ember-basic-dropdown');
    await selectChoose('[data-test-id="add-channels-dropdown"] .ember-basic-dropdown', '#'+this.channelOptions[0].channel_name);

    assert.equal(this.whitelistChannels.length + 1, AddChannelsModal.options.length, 'should show selected option');


    await AddChannelsModal.updateButton.click();
		assert.ok(dangerFlash.calledOnce, 'should flash message on update channels');
		assert.notOk(this.toggleModal.calledOnce, 'should not close modal after failure');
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

		test('should pass respective workspace id on update channels', async function(assert){
			//slack api stub
			const sinon = getSinonContext();
			const updateConfigsSpy = sinon.stub().returns({});
			this.server.put('/api/_/slack', updateConfigsSpy);

			await renderComponent();
			await AddChannelsModal.updateButton.click();
			const updateCall = updateConfigsSpy.getCall(0);
			const requestBody = JSON.parse(updateCall.args[1].requestBody); //req body is passed as second argument
			assert.equal(requestBody.workspace_id, this.workspaceId, 'should pass respective workspace id in update request');
		});

		test('should pass respective workspace id on query param on fetching slack-groups', async function(assert){
			///slack-group api stub
			const handleSlackGroupsAPI = (schema)=>{
				return {slack_groups: schema.db.channelGroups };
			};
			const sinon = getSinonContext();
			const slackGroupsAPISpy = sinon.spy(handleSlackGroupsAPI);
			this.server.get(`/api/_/servicebot/slack-groups`, slackGroupsAPISpy);

			await renderComponent();

			const slackGroupsCall = slackGroupsAPISpy.getCall(0);
			const queryParams = slackGroupsCall.args[1].queryParams; //request info is passed as second argument
			assert.equal(queryParams.workspace_id, this.workspaceId, 'should pass respective workspace id in query param on fetching slack groups');
		});
	})
});
