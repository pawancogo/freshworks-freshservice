import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { selectChoose } from 'ember-power-select/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import existingChannelCollab from 'freshservice/tests/pages/components/app-components/collab-widget/tools/ms-teams/existing-channel-collab';
import { groupParents, channels, aggregatedList } from 'freshservice/mirage/fixtures/ms-teams-collaboration';
import { A } from '@ember/array';
import sinon from 'sinon';

module('Integration | Component | AppComponents | CollabWidget | Tools | MSTeams | ExistingChannelCollab', function (hooks) {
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

	test('Channel selection is disabled when team without servicebot is selected', async function (assert) {		
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::ExistingChannelCollab
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@contextId={{123}}
						@context={{@context}}
					/>`
		);		
		await selectChoose(existingChannelCollab.teamSelector, 'Product Management');
		assert.equal(existingChannelCollab.channelSelectorDisabled, 'true', 'Channel dropdown is disabled when servicebot is not present');
		await selectChoose(existingChannelCollab.teamSelector, 'Quality Assurance');
		assert.notOk(existingChannelCollab.channelSelectorDisabled, 'Channel dropdown is enabled when servicebot is present');
	});

	test('Shows error when channel load fails', async function (assert) {		
		this.server.get('api/_/collaboration/groups', { error: "error" }, 500);
		let errorFlashSpy = spyFlashMessage('danger');
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::ExistingChannelCollab
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@contextId={{123}}
						@context={{@context}}
					/>`
		);		
		await selectChoose(existingChannelCollab.teamSelector, 'Quality Assurance');
		assert.ok(await errorFlashSpy.calledOnce);
	});

	test('Posts message with correct parameters', async function (assert) {
		let selectedChannel = channels.data.items.find((group) => group.realm_channel_name === "Announcements")
		let selectedTeam = groupParents.data.items.find((groupParent) => groupParent.realm_team_name === "Quality Assurance")
		this.currentContextId = 123
		this.expectedRequest = {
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

		this.server.get('api/_/collaboration/threads', aggregatedList, 200)
		this.server.post('api/_/collaboration/thread', (schema, request) => {
			assert.equal(request.requestBody, JSON.stringify(this.expectedRequest), "All required request paramters are passed")
		})
		assert.expect(4);

		this.collabList = A([]);

		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::ExistingChannelCollab
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@contextId={{this.currentContextId}}
						@context={{@context}}
						@collabList={{this.collabList}}
					/>`
		);
	
		await selectChoose(existingChannelCollab.teamSelector, 'Quality Assurance');
		await selectChoose(existingChannelCollab.channelSelector, 'Announcements');
		await existingChannelCollab.submitButtonClick();
	})

	test('Does not post message to channel if a thread already exists', async function (assert) {
		let selectedChannel = channels.data.items.find((group) => group.realm_channel_name === "Announcements")
		this.currentContextId = 123

		this.server.get('api/_/collaboration/threads', aggregatedList, 200)

		this.collabList = A([{ groupId: selectedChannel.id }])
		const service = this.owner.lookup('service:collaboration');
    const postMessageSpy = sinon.spy(service, 'postMessage');
		assert.expect(2, 'Post message not called and closeModal called');

		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::ExistingChannelCollab
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@contextId={{this.currentContextId}}
						@context={{@context}}
						@collabList={{this.collabList}}
					/>`
		);
		await selectChoose(existingChannelCollab.teamSelector, 'Quality Assurance');
		await selectChoose(existingChannelCollab.channelSelector, 'Announcements');
		await existingChannelCollab.submitButtonClick();
		assert.ok(postMessageSpy.notCalled, 'Method to post message was not invoked');
	})

	test('Handles error when post message fails', async function (assert) {
		let errorFlashSpy = spyFlashMessage('danger');

		this.server.get('api/_/collaboration/threads', aggregatedList, 200)
		this.server.post('api/_/collaboration/thread', {error: "error"}, 500);
		assert.expect(3);

		this.collabList = A([]);

		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::ExistingChannelCollab
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@contextId={{123}}
						@context={{@context}}
						@collabList={{this.collabList}}
					/>`
		);
	
		await selectChoose(existingChannelCollab.teamSelector, 'Quality Assurance');
		await selectChoose(existingChannelCollab.channelSelector, 'General');
		await existingChannelCollab.submitButtonClick();
		assert.ok(await errorFlashSpy.calledOnce, 'Error toast message is shown');
	})

})