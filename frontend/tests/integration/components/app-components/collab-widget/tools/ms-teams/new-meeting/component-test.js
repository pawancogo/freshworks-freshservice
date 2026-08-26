import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import newMeetingCollab from 'freshservice/tests/pages/components/app-components/collab-widget/tools/ms-teams/new-meeting';
import { selectChoose } from 'ember-power-select/test-support';
import AgentGroups from 'freshservice/mirage/fixtures/agents_groups';

const testCurrentAccount = {
	installedApps: {
		msteams: {
			version: 'V4',
		},
	},
	temp_features: [],
	isMultiWorkspaceMode: true,
};

module(
	'Integration | Component | AppComponents | CollabWidget | Tools | MSTeams | NewMeeting',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function (assert) {
			this.store = this.owner.lookup('service:store');
			this.server.loadFixtures("tickets");
			this.toggleView = function () {};
			this.closeModal = function () {
				assert.ok('close modal called');
			};
			this.showLoader = function () {
				assert.ok('show loader called');
			};
		});

		test('Show new version content if MS Teams version is not supported', async function (assert) {
			stubCurrentAccount({
				installedApps: {
					msteams: { version: 'V3' },
				},
			});
			await render(
				hbs`<AppComponents::CollabWidget::Tools::MsTeams::NewMeeting
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@contextId={{17}}
						@context={{@context}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@isMeetingPresent={{false}}
					/>`
			);
			await assert.true(
				newMeetingCollab.newMeetingVersionUpgrade,
				'Version upgrade content is shown'
			);
			await assert.false(
				newMeetingCollab.showNewMeetingForm,
				'New Meeting form is hidden'
			);
		});

		test('Show Ongoing Meeting Warning content if there is any active meetings', async function (assert) {
			stubCurrentAccount(testCurrentAccount);
			await render(
				hbs`<AppComponents::CollabWidget::Tools::MsTeams::NewMeeting
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@contextId={{17}}
						@context={{@context}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@isMeetingPresent={{'true'}}
					/>`
			);
			await assert.true(
				newMeetingCollab.ongoingMeetingWarning,
				'Ongoing Meeting warning content is shown'
			);
		});

		test('Show new meeting form', async function (assert) {
			const currentAccountTest = {
				installedApps: {
					msteams: {
						version: 'V4',
					},
				},
				isMultiWorkspaceMode: true,
			};
			stubCurrentAccount(currentAccountTest);
			this.contextObject = await this.store.findRecord('ticket', 342);
			await render(
				hbs`<AppComponents::CollabWidget::Tools::MsTeams::NewMeeting
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@contextId={{17}}
						@context={{@context}}
						@contextObject={{this.contextObject}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@isMeetingPresent={{false}}
					/>`
			);
			await assert.true(
				newMeetingCollab.showNewMeetingForm,
				'New Meeting form is shown'
			);
		});

		test('Disable Start Meeting if the form is invalid', async function (assert) {
			stubCurrentAccount(testCurrentAccount);
			this.contextObject = {
				humanDisplayId: 'INC',
				subject: 'This is test subject',
			};
			await render(
				hbs`<AppComponents::CollabWidget::Tools::MsTeams::NewMeeting
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@contextId={{17}}
						@context={{@context}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@isMeetingPresent={{false}}
						@contextObject={{this.contextObject}}
					/>`
			);
			assert.equal(
				newMeetingCollab.subjectNameValue,
				this.contextObject.humanDisplayId + ' - ' + this.contextObject.subject,
				'Subject is prefilled with ticket ID and ticket name'
			);

			assert.notOk(
				newMeetingCollab.submitButtonDisabled,
				'Start Meeting button is enabled if the form is valid'
			);
			await newMeetingCollab.subjectNameFill('');
			assert.ok(
				newMeetingCollab.submitButtonDisabled,
				'Start Meeting button is disabled if the form is invalid'
			);
		});

		test('Show the Error message and disable the Start Meeting Button if more than 100 people are added', async function (assert) {
			const currentAccountData = {
				installedApps: {
					msteams: {
						version: 'V4',
					},
				},
				temp_features: [],
			};
			stubCurrentAccount(currentAccountData);
			this.contextObject = await this.store.findRecord('ticket', 342);
			this.server.get('api/_/servicebot/filter-user', {}, 200);

			await render(
				hbs`<AppComponents::CollabWidget::Tools::MsTeams::NewMeeting
						@isExpanded={{true}}
						@toggleVisiblity={{this.toggleView}}
						@contextId={{17}}
						@context={{@context}}
						@contextObject={{this.contextObject}}
						@closeModal={{this.closeModal}}
						@showSliderLoader={{this.showLoader}}
						@isMeetingPresent={{false}}
					/>`
			);
			await newMeetingCollab.subjectNameFill('test');
			const formattedAgentGroups = [];
			const formatAgentGroups = () => {
				AgentGroups.groups.forEach(group => {
					if (group.agent_ids?.length > 0) {
						const updatedGrp = {
							id: group.id,
							name: `${group.name} (${group.agent_ids.length})`
						};
						formattedAgentGroups.push(updatedGrp);
					}
				});
			}
			formatAgentGroups();
			for (let i = 0; i < formattedAgentGroups.length; i++) {
				await selectChoose(newMeetingCollab.agentGroupSelector, formattedAgentGroups[i].name);
			}
			assert.true(
				newMeetingCollab.isUserMaxErrorVisible,
				'User Count max error is shown'
			);
			assert.ok(
				newMeetingCollab.submitButtonDisabled,
				'Start Meeting button is disabled'
			);
		});
	}
);
