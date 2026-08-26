import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { selectChoose } from 'ember-power-select/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import newChannelCollab from 'freshservice/tests/pages/components/app-components/collab-widget/tools/ms-teams/new-channel-collab';
import { groupParents, channels } from 'freshservice/mirage/fixtures/ms-teams-collaboration';

module('Integration | Component | AppComponents | CollabWidget | Tools | MSTeams | NewChannelCollab', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function (assert) {
		this.toggleView = function() {};
		this.closeModal = function() {
			assert.ok('close modal called')
		};
		this.showLoader = function() {
			assert.ok('show loader called')
		};
	})

	test('Allows addition of channel based on servicebot', async function (assert) {		
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::NewChannelCollab
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@contextId={{123}}
						@context={{@context}}
					/>`
		);		
		await selectChoose(newChannelCollab.teamSelector, 'Product Management');
		assert.equal(newChannelCollab.channelInputDisabled, 'disabled', 'Channel input is disabled when team does not have servicebot');
		await selectChoose(newChannelCollab.teamSelector, 'Quality Assurance');
		assert.notOk(newChannelCollab.channelInputDisabled, 'Channel input is enabled when team has servicebot');
	
	});

	test('Show error when special characters are used in new channe name', async function(assert) {
		await render(
			hbs`
					<AppComponents::CollabWidget::Tools::MsTeams::NewChannelCollab
						@isExpanded={{true}}
						@contextId={{@contextId}}
						@context={{@context}}
						@showSliderLoader={{this.showLoader}}
						@toggleVisiblity={{this.toggleView}}
					/>
				`
		);
		await selectChoose(newChannelCollab.teamSelector, 'Quality Assurance');
		await newChannelCollab.channelNameFill('test@');
		await newChannelCollab.submitButtonClick();

		assert.equal(newChannelCollab.channelErrorText, this.intl.t('fs.collaborate.collab_widget.teams.new_channel_name_error'));
	});

	test('Shows error when channel name is a duplicate', async function (assert) {
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::NewChannelCollab
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@contextId={{123}}
						@context={{@context}}
					/>`
			);


		//Channel name duplicate error shown 
		await selectChoose(newChannelCollab.teamSelector, 'Quality Assurance')
		await newChannelCollab.channelNameFill('General')
		await newChannelCollab.submitButtonClick()
		assert.equal(newChannelCollab.channelErrorText, this.intl.t('collab_widget.channel_name_error'))
	});

	test('Posts message when form is submitted', async function (assert) {
		let selectedChannel = channels.data.items.find((group) => group.realm_channel_name === "Announcements")
		let selectedTeam = groupParents.data.items.find((groupParent) => groupParent.realm_team_name === "Quality Assurance")
		this.currentContextId = 123
		let expectedRequest = {
			tool: "ms_teams",
			context_id: this.currentContextId,
			realm_channel_name: selectedChannel.realm_channel_name,
			realm_channel_id: selectedChannel.realm_channel_id,
			group_id: selectedChannel.id,
			realm_team_name: selectedTeam.realm_team_name,
			realm_team_id: selectedTeam.realm_team_id,
			group_parent_id: selectedTeam.group_parent_id,
			adaptive_card_template: "ticket_collaboration"
		}
		this.server.post('api/_/collaboration/thread', (schema, request) => {
			assert.equal(request.requestBody, JSON.stringify(expectedRequest), "All required request paramters are passed")
		})
		assert.expect(4);
		this.server.singleGroupOnly = true;
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::NewChannelCollab
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@contextId={{this.currentContextId}}
					/>`
		);
		await selectChoose(newChannelCollab.teamSelector, 'Quality Assurance')
		await newChannelCollab.channelNameFill('Announcements')
		this.server.singleGroupOnly = false;
		newChannelCollab.submitButtonClick()
	})

	test('Handles error when messsage is not posted', async function (assert) {
		let errorFlashSpy = spyFlashMessage('danger');
		this.server.post('api/_/collaboration/thread', {error: "error"}, 500);
		assert.expect(3);
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::NewChannelCollab
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@contextId={{123}}
						@context={{@context}}
					/>`
		);
	
		await selectChoose(newChannelCollab.teamSelector, 'Quality Assurance')
		await newChannelCollab.channelNameFill('New channel')
		await newChannelCollab.submitButtonClick()
		assert.ok(await errorFlashSpy.calledOnce, 'Error toast message is shown');
	})
})