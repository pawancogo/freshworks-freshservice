import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import collabList from 'freshservice/tests/pages/components/app-components/collab-widget/tools/ms-teams/collab-list';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { aggregatedList } from 'freshservice/mirage/fixtures/slack-collaboration';
import AgentGroups from 'freshservice/mirage/fixtures/agents_groups'
import newChannelCollab from 'freshservice/tests/pages/components/app-components/collab-widget/tools/slack/new-channel-collab';
import { selectChoose } from 'ember-power-select/test-support';
import slackUsers from 'freshservice/mirage/fixtures/slack-users';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import conversations from "freshservice/mirage/fixtures/ms-teams-thread-conversation";
import importSlider from 'freshservice/tests/pages/components/app-components/collab-widget/import/import-slider';
import { NOTE_TYPES } from 'freshservice/constants/tickets/conversation';
import { getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import workspaceData from 'freshservice/mirage/fixtures/workspaces/edit';


const testLatestBotAccount = {
	installedApps: {
		msteams: {
			version: 'V4'
		},
		service_bot_slack: {
			version: 4
		}
	},
	subscription: {
		subscription_plan: 'Enterprise',
	},
	isFreddyCopilotEnabled: true,
	isTicketSummaryEnabled: true
}

const testImportUser = {
	scoped_privileges: { 0: ['ticket_summary_generator']}
}

const threadsApi = '/api/_/collaboration/threads';
const userInfoApi = '/api/_/servicebot/channel-user';
const slackUsersAPI = '/api/_/servicebot/filter-user';

const list = aggregatedList.data.items;

const newChannelName = 'test-channel';
const selectedSlackUser = slackUsers.data.items[0];
const selectedAgentGroup = AgentGroups.groups[0];

module(
	'Integration | Component | AppComponents | CollabWidget | Tools | Slack | CollabList',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			this.sinon = getSinonContext();
			this.store = this.owner.lookup('service:store');
			this.server.get(threadsApi, aggregatedList, 200);
			this.server.get(userInfoApi, { slack: { oauth_done : true, version: 4}});
			this.server.get(slackUsersAPI, slackUsers);
			this.setProperties({
				context: 'tickets',
				contextId: '10',
				selectedTab: 'slack',
				ticketDetails: { type : 'Service Request' }
			});
			this.store.pushPayload({ workspace: [workspaceData[0].workspace] });
			this.store.createRecord('ticket', {id: this.contextId})
		});

		test('Should show the auth error in the slider', async function (assert) {
			this.server.get(userInfoApi, {slack: { oauth_done : false}})
			await render(
				hbs`
				<div id='ember-body-content' />
				<AppComponents::CollabWidget::Tools::Slack::CollabList
					@context={{this.context}}
					@contextId={{this.contextId}}
					@selectedTab={{this.selectedTab}}
				/>`
			);
			await collabList.clickStartNew();
			assert.equal(collabList.isAuthErrorVisible, true);
		});

		test('Should show the member text based on the member count', async function (assert) {
			await render(
				hbs`
				<div id='ember-body-content' />
				<AppComponents::CollabWidget::Tools::Slack::CollabList
					@context={{this.context}}
					@contextId={{this.contextId}}
					@selectedTab={{this.selectedTab}}
				/>`
			);

			const oneMemberText = list[4].members.items[0].member_user_realm_name.split(" ")[0];
			const twoMembersText = this.intl.t('collab_widget.channel_two_members_text', {
				member1: list[3].members.items[0].member_user_realm_name.split(" ")[0],
				member2: list[3].members.items[1].member_user_realm_name.split(" ")[0]
			});
			const moreMembersText = this.intl.t('collab_widget.channel_members_text', {
				member1: list[2].members.items[0].member_user_realm_name.split(" ")[0],
				member2: list[2].members.items[1].member_user_realm_name.split(" ")[0],
				count: 18
			});

			await collabList.clickShowMore();

			assert.equal(collabList.collabChannel.objectAt(0).membersText, "");

			assert.equal(collabList.collabChannel.objectAt(1).membersText, oneMemberText, 'checking the members when there is only one memeber');

			assert.equal(
				collabList.collabChannel.objectAt(2).membersText, twoMembersText, "checking the members text when there is 2 members")

			assert.equal(
				collabList.collabChannel.objectAt(3).membersText,
				moreMembersText,
				"checking the members text when there is more than 2 members"
			);

		});


		test('Should throw Something went wrong error while loading the collab conversation list in case of error response', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			this.server.get(threadsApi, {}, 500);

			await render(
				hbs`
				<div id='ember-body-content' />
				<AppComponents::CollabWidget::Tools::Slack::CollabList
					@context={{this.context}}
					@contextId={{this.contextId}}
					@selectedTab={{this.selectedTab}}
				/>`
			);

			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')) // Something went wrong. Please try again later.
			);
		});

		test('Should create a new channel with slack users and agents and post the thread', async function(assert) {
			stubCurrentUser(testImportUser);
			stubCurrentAccount(testLatestBotAccount);

			const expectedChannelDetails = {
				realm_channel_name: newChannelName,
				tool: 'slack',
				agent_ids: selectedAgentGroup.agent_ids,
				agent_emails: [selectedSlackUser.email]
			}

			const expectPostMessageDetails = {
				tool: 'slack',
					context: this.context,
					context_id: this.contextId,
					group_id: '7839866231326690983',
					realm_channel_name: newChannelName,
					adaptive_card_template: 'sr_ticket_collaboration',
					type: 'PUBLIC',
			}

			this.server.post('/api/_/collaboration/group', (schema, request) => {
				assert.equal(request.requestBody, JSON.stringify(expectedChannelDetails), "All required request paramters of channel creation are passed");
				return { data : { item : { id : '7839866231326690983', failed: [] } } }
			})

			this.server.post('/api/_/collaboration/thread', (schema, request) => {
				assert.equal(request.requestBody, JSON.stringify(expectPostMessageDetails), "All required request paramters of posting thread are passed")
			})

			await render(
				hbs`
				<div id='ember-body-content' />
				<AppComponents::CollabWidget::Tools::Slack::CollabList
					@context={{this.context}}
					@contextId={{this.contextId}}
					@selectedTab={{this.selectedTab}}
					@source={{this.ticketDetails}}
				/>`
			);

			await collabList.clickStartNew();
			await newChannelCollab.clickNewChannelAccordion();
			await newChannelCollab.channelNameFill(newChannelName);
			await selectChoose(newChannelCollab.slackUserSelector, `${selectedSlackUser.realms.slack.first_name} ${selectedSlackUser.realms.slack.last_name}`);
			await selectChoose(newChannelCollab.agentGroupSelector, selectedAgentGroup.name);
			await newChannelCollab.submitButtonClick();
		});

		test('Should show the failed user emails while creating new channel thread and close the slider on click of close button', async function(assert) {
			this.server.post('/api/_/collaboration/group', { data : { item : { id : '7839866231326690983', failed: [selectedSlackUser.email, 'testGroup@abc.com'] } } });
			this.server.post('/api/_/collaboration/thread', {});

			await render(
				hbs`
				<div id='ember-body-content' />
				<AppComponents::CollabWidget::Tools::Slack::CollabList
					@context={{this.context}}
					@contextId={{this.contextId}}
					@selectedTab={{this.selectedTab}}
				/>`
			);

			await collabList.clickStartNew();
			await newChannelCollab.clickNewChannelAccordion();
			await newChannelCollab.channelNameFill(newChannelName);
			await selectChoose(newChannelCollab.slackUserSelector, `${selectedSlackUser.realms.slack.first_name} ${selectedSlackUser.realms.slack.last_name}`);
			await selectChoose(newChannelCollab.agentGroupSelector, selectedAgentGroup.name);
			await newChannelCollab.submitButtonClick();

			assert.equal(newChannelCollab.isFailedEmailToasterVisible, true, 'Failed user email toaster msg is shown');

			await newChannelCollab.clickViewFailedEmails();

			assert.equal(newChannelCollab.isFailedEmailSliderVisible, true, 'Failed user email slider is visible');
			assert.equal(newChannelCollab.isFailedEmailToasterVisible, false, 'Failed user email toaster msg is closed');
			assert.equal(newChannelCollab.failedUserEmails.length , 2);
			assert.equal(newChannelCollab.failedUserEmails[0].text, selectedSlackUser.email);
			assert.equal(newChannelCollab.failedUserEmails[1].text, 'testGroup@abc.com');
		})

		test('Should not open the Slack slider on click of start new button incase of operation not allowed', async function (assert) {
			this.server.get(userInfoApi, {}, 200);
			await render(
				hbs`
				<div id='ember-body-content' />
				<AppComponents::CollabWidget::Tools::Slack::CollabList
					@context={{this.context}}
					@contextId={{this.contextId}}
					@selectedTab={{this.selectedTab}}
				/>`
			);

			await collabList.clickStartNew();

			assert.equal(collabList.isSliderVisible, false);
		});

		test('Should throw Something went wrong error while fetching the user-info in case of error response', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			this.server.get(userInfoApi, null, 500);

			await render(
				hbs`
				<div id='ember-body-content' />
				<AppComponents::CollabWidget::Tools::Slack::CollabList
					@context={{this.context}}
					@contextId={{this.contextId}}
					@selectedTab={{this.selectedTab}}
				/>`
			);

			await collabList.clickStartNew();

			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.collaborate.collab_widget.channel_user_err', {app: "Slack"}))
			);
		});

		test('Should open the import conversaton slider on click on import icon', async function (assert) {
			stubCurrentAccount(testLatestBotAccount);
			stubCurrentUser(testImportUser);
			this.server.get('/api/_/collaboration/:id/conversations', { data: { items: conversations, next_cursor: "test" } }, 200);
			await render(
				hbs`
						<div id='ember-body-content' />
						<AppComponents::CollabWidget::Tools::Slack::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);
			await collabList.clickImportConversation();
			assert.true(importSlider.isImportSliderVisible, 'Import Slider is visible');
			// Note: Here VerticalCollection is used for infinity scrolling, since there is limitation to scroll to the top element as the list is lazily loaded,
			// So, Assertion equality check is done based on data-test attribute value dynamically populated with number of items expected in the list
			await assert.equal(importSlider.threadRepliesId, 'msg-list-12', 'Listed the thread replies');
		});

		test('Should be able to Open conversation summary form and select note type and notify team', async function (assert) {
			stubCurrentAccount(testLatestBotAccount);
			stubCurrentUser(testImportUser);

			await render(
				hbs`
						<div id='ember-body-content' />
						<AppComponents::CollabWidget::Tools::Slack::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);
			await collabList.clickImportConversation();
			await importSlider.clickConversationSummaryBtn();
			assert.equal(importSlider.importSliderHeadingText, this.intl.t('fs.collaborate.collab_widget.import.conv_summary'), 'Conversation Summary form is opened');
			await selectChoose(importSlider.chooseNoteType, NOTE_TYPES[0].id);
			await importSlider.triggeraddToChannelCheckBox();
			await importSlider.clickCancelimportSliderBtn();
			assert.false(importSlider.isImportSliderVisible, 'Import Slider is closed');
		});

		test('Should be able to submit entire conversation form', async function (assert) {
			stubCurrentAccount(testLatestBotAccount);
			stubCurrentUser(testImportUser);
			const successFlash = spyFlashMessage('success');
			this.updatedConversationList = this.sinon.spy();

			await render(
				hbs`
						<div id='ember-body-content' />
						<AppComponents::CollabWidget::Tools::Slack::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
							@restrictBusinessAgentAccess={{true}}
							@updateConversationList={{this.updatedConversationList}}
						/>`
			);
			await collabList.clickImportConversation();
			await importSlider.clickEntireConversationBtn();
			await importSlider.clickAddNoteSliderBtn();
			assert.ok(successFlash.called, 'Success notification shown');
			assert.ok(this.updatedConversationList.called, 'Update conversation list in ticket detail page')
			assert.notOk(importSlider.isImportSliderVisible, 'Import Slider is closed');
		});	

		test('Should limit business agent from seeing actions in IT workspaces', async function (assert) {
			stubCurrentAccount(testLatestBotAccount);
			stubCurrentUser({isBusinessAgent: true});
			this.ticket = this.store.createRecord('ticket', {id: 11, workspaceId: workspaceData[0].workspace.id })

			await render(
				hbs`
						<div id="ember-body-content" />
						<AppComponents::CollabWidget::Tools::Slack::CollabList
							@context={{this.context}}
							@contextId={{this.ticket.contextId}}
							@selectedTab={{this.selectedTab}}
							@source={{this.ticket}}
						/>`
			);
			assert.false(collabList.startNewVisible);
			assert.false(collabList.importConversationVisible);
			assert.false(collabList.threadRemoveMenuBtnVisible);
		})
	}
);
