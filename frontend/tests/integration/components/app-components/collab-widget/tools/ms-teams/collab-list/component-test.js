import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import collabList from 'freshservice/tests/pages/components/app-components/collab-widget/tools/ms-teams/collab-list';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { aggregatedList, meetings } from 'freshservice/mirage/fixtures/ms-teams-collaboration';
import AgentGroups from 'freshservice/mirage/fixtures/agents_groups';
import slider from 'freshservice/tests/pages/components/app-components/collab-widget/tools/ms-teams/slider';
import { selectChoose } from 'ember-power-select/test-support';
import newMeetingCollab from 'freshservice/tests/pages/components/app-components/collab-widget/tools/ms-teams/new-meeting';
import importSlider from 'freshservice/tests/pages/components/app-components/collab-widget/import/import-slider';
import conversations from "freshservice/mirage/fixtures/ms-teams-thread-conversation";
import { NOTE_TYPES } from 'freshservice/constants/tickets/conversation';
import { getSinonContext } from 'freshservice/tests/lib/sinon-context';
import workspaceData from 'freshservice/mirage/fixtures/workspaces/edit';

const testAdminUser = {
	isAdmin: true,
	isAssumedUser: false,
	userData: {
		privileged_workspaces: { view_admin: [0] }
	},
	privileges: ['view_admin']
};


const testUser = {
	isAssumedUser: false
};

const testCollabMeeting = {
	installedApps: {
		msteams: {
			version: 'V4'
		}
	},
	subscription: {
		subscription_plan: 'Enterprise',
	},
	isFreddyCopilotEnabled: true,
	isTicketSummaryEnabled: true,
	temp_features: [],
};

const testLatestBotAccount = {
	installedApps: {
		msteams: {
			version: 'V4'
		}
	},
	subscription: {
		subscription_plan: 'Enterprise',
	},
	temp_features: []
}

const testImportUser = {
	scoped_privileges: { 0: ['ticket_summary_generator']}
}

const threadsApi = '/api/_/collaboration/threads';

const list = aggregatedList.data.items;

const selectedAgentGroup = AgentGroups.groups[0];
let teamsUsers;
let selectedTeamsUser;

module(
	'Integration | Component | AppComponents | CollabWidget | Tools | MSTeams | CollabList',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			this.sinon = getSinonContext();
			this.setProperties({
				context: 'tickets',
				contextId: '10',
				selectedTab: 'ms-teams',
			});
			this.server.createList('ms-team-user', 3);
			teamsUsers = this.server.db.msTeamUsers;
			selectedTeamsUser = teamsUsers[0];
			stubCurrentUser(testAdminUser);
			this.store = this.owner.lookup('service:store');
			this.store.pushPayload({ workspace: [workspaceData[0].workspace] });
		});

		test('Should show only 2 threads by default and show all the threads on click of Show more button', async function (assert) {
			stubCurrentAccount(testLatestBotAccount);
			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);

			assert.equal(collabList.listCount, 2); // by default
			await collabList.clickShowMore();

			assert.equal(collabList.listCount, 4);
		});

		test('Should show the member text based on the member count', async function (assert) {
			stubCurrentAccount(testLatestBotAccount);

			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);

			const oneMemberText = list[3].members.items[0].member_user_realm_name.split(" ")[0];
			const twoMembersText = this.intl.t('collab_widget.channel_two_members_text', {
				member1: list[1].members.items[0].member_user_realm_name.split(" ")[0],
				member2: list[1].members.items[1].member_user_realm_name.split(" ")[0]
			});
			const moreMembersText = this.intl.t('collab_widget.channel_members_text', {
				member1: list[0].members.items[0].member_user_realm_name.split(" ")[0],
				member2: list[0].members.items[1].member_user_realm_name.split(" ")[0],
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

		test('Should not show any conversation link when there is no collaboration started', async function (assert) {
			stubCurrentAccount(testLatestBotAccount);

			this.server.get(threadsApi, {
				data: [],
			});

			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);

			assert.equal(collabList.listCount, 0);
		});

		test('Should open the MS teams slider on click of start new when teams realm is not present', async function (assert) {
			stubCurrentAccount(testLatestBotAccount);
			this.server.get('/api/_/servicebot/channel-user', {}, 200);
			await render(
				hbs`<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
  						@selectedTab={{this.selectedTab}}
						/>`
			);

			await collabList.clickStartNew();

			assert.true(collabList.isSliderVisible);
		});

		test('Should show serice bot update message if user is non admin', async function (assert) {
			stubCurrentUser(testUser);
			this.server.get(threadsApi, {
				data: [],
			});

			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);

			assert.equal(
				collabList.serviceBotMsg,
				this.intl.t('collab_widget.non_admin_teams_service_bot_link_text')
			);
		});

		test('Should show serice bot update message with collaborate page link if user is admin', async function (assert) {
			this.server.get(threadsApi, {
				data: [],
			});

			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);

			assert.equal(
				collabList.serviceBotMsg,
				`${this.intl.t(
					'collab_widget.teams_service_bot_link_text1'
				)} ${this.intl.t('collab_widget.servicebot')} ${this.intl.t(
					'collab_widget.teams_service_bot_link_text2'
				)}`
			);
		});

		test('Should throw Something went wrong error while loading the collab conversation list in case of error response', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			this.server.get(threadsApi, {}, 500);

			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);

			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')) // Something went wrong. Please try again later.
			);
		});

		test('Should throw Something went wrong error while fetching the user-info in case of error response', async function (assert) {
			stubCurrentAccount(testLatestBotAccount);

			const dangerFlash = spyFlashMessage('danger');
			this.server.get('/api/_/servicebot/channel-user', null, 500);

			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);

			await collabList.clickStartNew();

			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.collaborate.collab_widget.channel_user_err', {app: "Teams"}))
			);
		});

		test('Should create a new meeting with teams users and agents', async function (assert) {
			assert.expect(3)
			stubCurrentAccount(testCollabMeeting);
			this.server.get('api/_/collaboration/meetings', { });
			const meetingDetailsPayload = {
				tool: 'ms_teams',
				context: this.context,
				context_id: this.contextId,
				title: 'test',
				agent_ids: selectedAgentGroup.agent_ids,
				agent_emails: [selectedTeamsUser.email]
			};

			this.server.post('api/_/collaboration/meeting', (schema, request) => {
				assert.equal(request.requestBody, JSON.stringify(meetingDetailsPayload), "All required request paramters are passed for new meeting creation");
				return { data: { item: meetings[0] } }
			})
			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);

			await collabList.clickStartNew();
			await slider.newMeetingPanelHeader();
			await newMeetingCollab.subjectNameFill('test');
			await selectChoose(newMeetingCollab.teamUserSelector, `${selectedTeamsUser.realms.ms_teams.first_name} ${selectedTeamsUser.realms.ms_teams.last_name}`);
			await selectChoose(newMeetingCollab.agentGroupSelector, selectedAgentGroup.name);
			await newMeetingCollab.submitButtonClick();
			assert.notOk(collabList.isSliderVisible, 'Slider is closed');
			assert.true(collabList.isActiveMeetingListsVisible, 'New Meeting is created and listed under meeting list');
		})

		test('Should show the list of unidentified users while creating a new meeting in slider', async function (assert) {
			stubCurrentAccount(testCollabMeeting);
			this.server.post('api/_/collaboration/meeting', {data: { item: { failed: [selectedTeamsUser.email, teamsUsers[1].email] }}});
			this.server.get('api/_/collaboration/meetings', { });
			await render(
				hbs`
						<UiComponents::AppToaster />
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);

			await collabList.clickStartNew();
			await slider.newMeetingPanelHeader();
			await newMeetingCollab.subjectNameFill('test');
			await selectChoose(newMeetingCollab.teamUserSelector, `${selectedTeamsUser.realms.ms_teams.first_name} ${selectedTeamsUser.realms.ms_teams.last_name}`);
			await selectChoose(newMeetingCollab.agentGroupSelector, selectedAgentGroup.name);
			await newMeetingCollab.submitButtonClick();
			assert.ok(newMeetingCollab.isUnVerifiedEmailToasterVisible, 'Unverified user email toaster msg is shown');
			await newMeetingCollab.clickViewFailedEmails();
			assert.ok(newMeetingCollab.isUnVerifiedEmailSliderVisible, 'Unverified user email slider is visible');
			assert.notOk(newMeetingCollab.isUnVerifiedEmailToasterVisible, 'Unverified user email toaster msg is closed');
			assert.equal(newMeetingCollab.unVerifiedUserEmails.length , 2);
			assert.equal(newMeetingCollab.unVerifiedUserEmails[0].text, selectedTeamsUser.email);
			assert.equal(newMeetingCollab.unVerifiedUserEmails[1].text, teamsUsers[1].email);
		})

		test('Should show something went wrong when create meeting api is failed', async function (assert) {
			stubCurrentAccount(testCollabMeeting);
			const dangerFlash = spyFlashMessage('danger');
			this.server.get('api/_/collaboration/meetings', { });
			this.server.post('api/_/collaboration/meeting', { }, 500);
			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);
			await collabList.clickStartNew();
			await slider.newMeetingPanelHeader();
			await newMeetingCollab.subjectNameFill('test');
			await selectChoose(newMeetingCollab.teamUserSelector, `${selectedTeamsUser.realms.ms_teams.first_name} ${selectedTeamsUser.realms.ms_teams.last_name}`);
			await selectChoose(newMeetingCollab.agentGroupSelector, selectedAgentGroup.name);
			await newMeetingCollab.submitButtonClick();
			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong'))
			);
		})

		test('Should show the list of active meetings in Collab widget', async function (assert) {
			stubCurrentAccount(testCollabMeeting);

			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);

			assert.true(collabList.isActiveMeetingListsVisible, 'Active Meeting is visible')
		});

		test('Should throw Something went wrong error while loading the active meeting list in case of error response', async function (assert) {
			stubCurrentAccount(testCollabMeeting);
			const dangerFlash = spyFlashMessage('danger');
			this.server.get('api/_/collaboration/meetings', {}, 500);

			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);
			assert.false(collabList.isActiveMeetingListsVisible, 'Active meeting is not visible')
			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong'))
			);
		});

		test('Should remove the active meeting from the meeting list', async function (assert) {
			stubCurrentAccount(testCollabMeeting);
			this.server.delete('api/_/collaboration/meeting', { }, 200);
			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);
			assert.true(collabList.isActiveMeetingListsVisible, 'Active Meeting List is available');
			await collabList.hoverMoreMenuBtn();
			await collabList.clickRemoveMenuBtn();
			assert.true(collabList.isRemoveThreadModalVisible, 'Modal is opened');
			await collabList.clickModalSubmitBtn();
			assert.false(collabList.isRemoveThreadModalVisible, 'Modal is closed after click on remove button');
			assert.false(collabList.isActiveMeetingListsVisible, 'Meeting is removed');
		});

		test('Should show something went wrong when deleting the meeting incase of error response', async function (assert) {
			stubCurrentAccount(testCollabMeeting);
			const dangerFlash = spyFlashMessage('danger');
			this.server.delete('api/_/collaboration/meeting', { }, 500);
			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);
			assert.true(collabList.isActiveMeetingListsVisible, 'Active Meeting List is available');
			await collabList.hoverMoreMenuBtn();
			await collabList.clickRemoveMenuBtn();
			assert.true(collabList.isRemoveThreadModalVisible, 'Modal is opened');
			await collabList.clickModalSubmitBtn();
			assert.false(collabList.isRemoveThreadModalVisible, 'Modal is closed after click on remove button');
			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong'))
			);
			assert.true(collabList.isActiveMeetingListsVisible, 'Active Meeting List is available');
		});

		test('Should close the modal when click on cancel button in remove modal', async function (assert) {
			stubCurrentAccount(testCollabMeeting);

			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
						/>`
			);
			assert.true(collabList.isActiveMeetingListsVisible, 'Active Meeting List is available');
			await collabList.hoverMoreMenuBtn();
			await collabList.clickRemoveMenuBtn();
			assert.true(collabList.isRemoveThreadModalVisible, 'Modal is opened')
			await collabList.clickModalCancelBtn();
			assert.false(collabList.isRemoveThreadModalVisible, 'Modal is closed after click on cancel button');
			assert.true(collabList.isActiveMeetingListsVisible, 'Active Meeting List is available');
		});

		test('Should open the import conversaton slider on click on import icon', async function (assert) {
			stubCurrentUser(testImportUser)
			stubCurrentAccount(testCollabMeeting);
			this.server.get('/api/_/collaboration/:id/conversations', { data: { items: conversations, next_cursor: "test" } }, 200);
			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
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
			stubCurrentAccount(testCollabMeeting);
			stubCurrentUser(testImportUser)

			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
							@restrictBusinessAgentAccess={{false}}
						/>`
			);
			await collabList.clickImportConversation();
			assert.true(importSlider.isImportSliderVisible, 'Import Slider is visible');
			await importSlider.clickConversationSummaryBtn();
			assert.equal(importSlider.importSliderHeadingText, this.intl.t('fs.collaborate.collab_widget.import.conv_summary'), 'Conversation Summary form is opened');
			await selectChoose(importSlider.chooseNoteType, NOTE_TYPES[0].id);
			assert.equal(importSlider.selectedNoteType, NOTE_TYPES[0].label, 'Selected public note');
			await importSlider.triggeraddToChannelCheckBox();
			await importSlider.clickCancelimportSliderBtn();
			assert.false(importSlider.isImportSliderVisible, 'Import Slider is closed');
		});

		test('Should be able to open entire conversation form', async function (assert) {
			stubCurrentUser(testImportUser)
			stubCurrentAccount(testCollabMeeting);
			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
							@selectedTab={{this.selectedTab}}
							@restrictBusinessAgentAccess={{true}}
						/>`
			);
			await collabList.clickImportConversation();
			assert.true(importSlider.isImportSliderVisible, 'Import Slider is visible');
			await importSlider.clickEntireConversationBtn();
			assert.equal(importSlider.importSliderHeadingText, this.intl.t('fs.collaborate.collab_widget.import.conv_entire'), 'Entire Conversation form is opened');
			await importSlider.clickBackBtn();
			assert.equal(importSlider.importSliderHeadingText, this.intl.t('fs.collaborate.collab_widget.import.heading'), 'Entire Conversation form is closed when click on Back button');
		});


		test('Should be able to submit entire conversation form', async function (assert) {
			stubCurrentAccount(testCollabMeeting);
			const successFlash = spyFlashMessage('success');
			this.updatedConversationList = this.sinon.spy();
			this.store = this.owner.lookup('service:store');

			await render(
				hbs`
						<div id='ember-body-content' />
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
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
			assert.ok(this.updatedConversationList.calledWith(this.store.peekRecord('conversation', 123)))
			assert.notOk(importSlider.isImportSliderVisible, 'Import Slider is closed');
			this.owner.destroy('service:store')
		})

		test('Should delete the thread from the collab list', async function (assert) {
			stubCurrentAccount(testCollabMeeting);
			this.collaboration = this.owner.lookup('service:collaboration');
			this.sinon.stub(this.collaboration, 'removeCollabThread').returns(Promise.resolve());
			
			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
  						@selectedTab={{this.selectedTab}}
						/>`
			);
			assert.equal(collabList.listCount, 2);
			await collabList.clickShowMore();
			assert.equal(collabList.listCount, 4);
			assert.true(collabList.isVisiblethreadMoreMenuBtn, 'More Menu button is visible');
			await collabList.hoverThreadMoreMenuBtn();
			assert.true(collabList.isVisiblethreadRemoveMenuBtn, 'Remove button is visible after clicking on more menu');
			await collabList.clickThreadRemoveMenuBtn();
			assert.true(collabList.isRemoveThreadModalVisible, 'Remove Thread Modal is opened');
			await collabList.clickModalSubmitBtn();
			assert.false(collabList.isRemoveThreadModalVisible, 'Remove Thread Modal is closed after click on remove button');
			await settled();
			assert.equal(collabList.listCount, 3, 'Thread is  deleted from the list');
		})

		test('Should show something went wrong when deleting the thread incase of error response', async function (assert) {
			stubCurrentAccount(testCollabMeeting);
			const dangerFlash = spyFlashMessage('danger');
			this.server.delete('api/_/collaboration/threads', { }, 500);
			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
  						@selectedTab={{this.selectedTab}}
						/>`
			);
			assert.equal(collabList.listCount, 2);
			await collabList.clickShowMore();
			assert.equal(collabList.listCount, 4);
			await collabList.hoverThreadMoreMenuBtn();
			await collabList.clickThreadRemoveMenuBtn();
			assert.true(collabList.isRemoveThreadModalVisible, 'Remove Thread Modal is opened');
			await collabList.clickModalSubmitBtn();
			assert.false(collabList.isRemoveThreadModalVisible, 'Remove Thread Modal is closed after click on remove button');
			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'Something went wrong is shown incase of error response'
			);
			assert.equal(collabList.listCount, 4, 'Thread is not deleted from the list');
		})

		test('Should close the modal when click on cancel button in remove thread modal', async function (assert) {
			stubCurrentAccount(testCollabMeeting);
			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
  						@selectedTab={{this.selectedTab}}
						/>`
			);
			assert.equal(collabList.listCount, 2);
			await collabList.clickShowMore();
			assert.equal(collabList.listCount, 4);
			await collabList.hoverThreadMoreMenuBtn();
			await collabList.clickThreadRemoveMenuBtn();
			assert.true(collabList.isRemoveThreadModalVisible, 'Remove Thread Modal is opened');
			await collabList.clickModalCancelBtn();
			assert.false(collabList.isRemoveThreadModalVisible, 'Modal is closed after click on cancel button');
			assert.equal(collabList.listCount, 4, 'Thread is not deleted from the list');
		})

		test('Should throw the error toaster when the entire conversation is added as a note', async function (assert) {
			stubCurrentAccount(testCollabMeeting);
			stubCurrentUser(testAdminUser);
			this.server.get('/api/_/tickets/:ticket_id/collab-note', null, 500);
			const dangerFlash = spyFlashMessage('danger');

			await render(
				hbs`<AppComponents::CollabWidget::Tools::MsTeams::CollabList
							@context={{this.context}}
							@contextId={{this.contextId}}
  						@selectedTab={{this.selectedTab}}
						/>`
			);

			await collabList.clickImportConversation();
			await importSlider.clickEntireConversationBtn();
			await importSlider.clickAddNoteSliderBtn();

			assert.ok(dangerFlash.called, 'Error Toaster is shown');
		});

		test('Should limit business agent from seeing actions in IT workspaces', async function (assert) {
			stubCurrentAccount(testLatestBotAccount);
			stubCurrentUser({isBusinessAgent: true});
			this.ticket = this.store.createRecord('ticket', {id: 11, workspaceId: workspaceData[0].workspace.id })

			await render(
				hbs`
						<div id="ember-body-content" />
						<AppComponents::CollabWidget::Tools::MsTeams::CollabList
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
