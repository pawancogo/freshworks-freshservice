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
import { aggregatedList ,channels } from 'freshservice/mirage/fixtures/slack-collaboration';
import sinon from 'sinon';
import { htmlSafe } from '@ember/template';
import { A } from '@ember/array';

module('Integration | Component | AppComponents | CollabWidget | Tools | Slack | ExistingChannelCollab', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function (assert) {
		this.toggleView = sinon.spy();
		this.closeModal = function() {
			assert.ok('close modal called')
		};
		this.showLoader = function() {
			assert.ok('show loader called')
		};
	})

	test('Shows error when channel load fails', async function (assert) {
		this.server.get('api/_/collaboration/groups', {}, 200);
		let errorFlashSpy = spyFlashMessage('danger');
		await render(
			hbs`<AppComponents::CollabWidget::Tools::Slack::ExistingChannelCollab
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@contextId={{123}}
						@context="ticket"
					/>`
		);

		assert.equal(errorFlashSpy.calledOnce, true);
	});

	test('Posts message with correct parameters', async function (assert) {
		let selectedChannel = channels.data.items.find((group) => group.realm_channel_name === "slack-integration")
		this.currentContextId = 123
		this.expectedRequest = {
			tool: "slack",
			context: 'ticket',
			context_id: this.currentContextId,
			group_id: selectedChannel.id,
			realm_channel_name: selectedChannel.realm_channel_name,
			realm_channel_id: selectedChannel.realm_channel_id,
			adaptive_card_template: "incident_ticket_collaboration",
			channel_type: 'PUBLIC'
		}

		this.server.get('api/_/collaboration/threads', aggregatedList, 200)
		this.server.get('api/_/collaboration/groups', channels, 200);

		this.server.post('api/_/collaboration/thread', (schema, request) => {
			assert.equal(request.requestBody, JSON.stringify(this.expectedRequest), "All required request paramters are passed")
		})
		this.collabList = A([]);

		assert.expect(4);
		await render(
			hbs`<AppComponents::CollabWidget::Tools::Slack::ExistingChannelCollab
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@contextId={{this.currentContextId}}
						@context="ticket"
						@collabList={{this.collabList}}
					/>`
		);

		await selectChoose(existingChannelCollab.channelSelector, 'slack-integration');
		await existingChannelCollab.submitButtonClick();
	})

	test('Does not post message to channel if a thread already exists', async function (assert) {
		let selectedChannel = channels.data.items.find((group) => group.realm_channel_name === "slack-integration")

		this.server.get('api/_/collaboration/threads', aggregatedList, 200)
		this.server.get('api/_/collaboration/groups', channels, 200);

		this.collabList = A([{ groupId: selectedChannel.id }])

		const service = this.owner.lookup('service:slack-collaboration');
    const postMessageSpy = sinon.spy(service, 'postMessage');
		
		assert.expect(2);
		await render(
			hbs`<AppComponents::CollabWidget::Tools::Slack::ExistingChannelCollab
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@contextId={{this.currentContextId}}
						@context="ticket"
						@collabList={{this.collabList}}
					/>`
		);

		await selectChoose(existingChannelCollab.channelSelector, 'slack-integration');
		await existingChannelCollab.submitButtonClick();
		assert.ok(postMessageSpy.notCalled, 'Method to post message was not invoked');

	})

	test('Handles error when collab thread url is not present', async function (assert) {
		let errorFlashSpy = spyFlashMessage('danger');
		this.server.get('api/_/collaboration/threads', aggregatedList)
		this.server.get('api/_/collaboration/groups', channels, 200);
		this.server.post('api/_/collaboration/thread', {}, 201);
		this.collabList = A([]);

		await render(
			hbs`<AppComponents::CollabWidget::Tools::Slack::ExistingChannelCollab
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@contextId={{123}}
						@context="ticket"
						@collabList={{this.collabList}}
					/>`
		);

		await selectChoose(existingChannelCollab.channelSelector, 'general');
		await existingChannelCollab.submitButtonClick();
		assert.equal(errorFlashSpy.calledOnce, true, 'Error toast message is shown');
	});

	test('Show error when add bot API throws not authorized', async function (assert) {
		let errorFlashSpy = spyFlashMessage('danger');
		this.server.get('api/_/collaboration/threads', aggregatedList)
		this.server.get('api/_/collaboration/groups', channels, 200);
		this.server.post('api/_/collaboration/group-parent/:realm_channel_id/add-bot', { error_type: "NOT_AUTHORIZED" }, 401);
		this.collabList = A([]);

		await render(
			hbs`<AppComponents::CollabWidget::Tools::Slack::ExistingChannelCollab
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@contextId={{123}}
						@context="ticket"
						@collabList={{this.collabList}}
					/>`
		);

		await selectChoose(existingChannelCollab.channelSelector, 'random');
		await existingChannelCollab.submitButtonClick();

		assert.equal(
			errorFlashSpy.calledWith(htmlSafe(this.intl.t('fs.collaborate.collab_widget.channel_user_err', { app: "Slack" }))), true
		);
	})

})
