import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { create } from 'ember-cli-page-object';
import { set } from '@ember/object';
import { selectChoose } from 'ember-power-select/test-support';
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { setupLibPhoneNumber } from 'freshservice/tests/lib/test-helpers/setup-libphonenumber';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import workspace from 'freshservice/utils/workspace';
import { getScheduleData } from 'freshservice/tests/integration/helpers/oncall-schedule/schedule';
import { createAllShiftModel } from 'freshservice/utils/modules/oncall-schedule/common';
import { NOTIFICATION_CHANNELS } from 'freshservice/constants/admin/itom/escalation-policy-form';
import EP_FORM from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/escalation-policies/show';
import INVALID_AGENT_CONTACT_MODAL from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/update-agent-phone';

const epForm = create(EP_FORM);

const TEST_USER = {
	privileges: ['manage_schedules', 'manage_agents', 'manage_contacts'],
	userData: {
		privileged_workspaces: {
			manage_schedules: [1],
			manage_agents: [1],
			manage_contacts: [1],
		},
	},
};
const TEST_ACCOUNT = {
	features: ['oncall_scheduling'],
	temp_features: ['ms_teams_v2'],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8,
	isFreshidV2Account: true,
	installedApps: {
		msteams: {
			version: 'V2',
		},
	},
};

async function renderComponent() {
	await render(hbs`
		<Admin::Itom::OncallSchedules::EscalationPolicies::Show @model={{this.model}} />
	`);
}

module(
	'Integration | Component | admin/itom/oncall-schedules/escalation-policies/show',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks, {
			fs: {
				oncall_schedule: {
					ep: {
						show: {
							ep: {
								invalid_ph:
									'Some agents have an invalid phone number configured in their profiles. <a {attrs}>Click here</a> to review and update them.',
							},
						},
					},
				},
			},
		});
		setupSinonSandbox(hooks);
		setupLibPhoneNumber(hooks);

		const CONDITION_FIELD_CONTAINER =
			epForm.conditionContainer.ruleContainer.ruleRows.conditionFieldsContainer.objectAt(
				0
			);
		const EP_PATH_DEFAULT_CONTAINER =
			epForm.epPathAccordian.objectAt(0).epPathDefaultContainer;

		async function createNewEscalationPolicyData() {
			const schedule = await getScheduleData.call(this, true);
			createAllShiftModel.call(this);
			const epNewModel = this.store.createRecord('escalation-policy', {
				schedule: schedule,
				status: 'ACTIVE',
			});
			epNewModel.conditions.createFragment();
			epNewModel.escalationPolicyPaths.createFragment({
				level: 1,
				position: 1,
			});
			set(this, 'model', epNewModel);
		}

		async function createEditEscalationPolicyData() {
			const schedule = await getScheduleData.call(this, true);
			createAllShiftModel.call(this);
			const ep = this.server.create('escalation-policy');
			const epModel = await this.store.findRecord('escalation-policy', ep.id, {
				adapterOptions: { scheduleId: schedule.id },
				reload: true,
			});
			epModel.schedule = schedule;
			set(this, 'model', epModel);
		}

		async function populateEpForm() {
			await epForm.name.input.fillIn('New EP');

			//Choose shifts for the EP
			await selectChoose(
				epForm.shifts.dropdownTrigger,
				t('fs.oncall_schedule.ep.all_shifts')
			);

			//Choose radio option for condition type
			await epForm.conditionContainer.matchCondition.conditionValue
				.objectAt(1)
				.input.click();

			//Fill condition field values
			await selectChoose(CONDITION_FIELD_CONTAINER.propertyField, 'Priority');
			await selectChoose(
				CONDITION_FIELD_CONTAINER.operatorField,
				t('fs.oncall_schedule.ep.show.condition.operators.is')
			);
			await selectChoose(CONDITION_FIELD_CONTAINER.valueField, 'High');

			//Fill EP notifier
			await selectChoose(
				EP_PATH_DEFAULT_CONTAINER.notifiersField.dropdownTrigger,
				t('fs.oncall_schedule.ep.member_group.primary')
			);

			//Fill channel for notifing
			await selectChoose(
				EP_PATH_DEFAULT_CONTAINER.channelsField.dropdownTrigger,
				'Call'
			);
			await EP_PATH_DEFAULT_CONTAINER.notifyInterval.input.fillIn(2);

			//Format for the time interval
			await selectChoose(
				EP_PATH_DEFAULT_CONTAINER.timeUnit.dropdownTrigger,
				t('fs.oncall_schedule.notify_time_format.hours')
			);

			await epForm.repeatCount.input.fillIn(5);

			//Fill stakeholer notifier
			//Choose from agent list
			await clickTrigger(
				epForm.stakeholderSection.notifiersField.dropdownTrigger
			);
			await epForm.stakeholderSection.notifiersField.value.objectAt(0).click();
			await clickTrigger(
				epForm.stakeholderSection.notifiersField.dropdownTrigger
			);

			//Click requester tab in dropdown
			await epForm.stakeholderSection.requesterTab.click();
			//Choose from requester list
			await epForm.stakeholderSection.notifiersField.value.objectAt(0).click();

			//Choose channer for notifing
			await selectChoose(
				epForm.stakeholderSection.channelsField.dropdownTrigger,
				'SMS'
			);

			//Fill interval
			await epForm.stakeholderSection.notifyInterval.input.fillIn(2);
		}

		function mockRequesterApi() {
			this.server.loadFixtures('requesters');
			this.server.get('/api/_/requesters', (schema) => {
				const requesters = schema.db.requesters;
				requesters.unshift({
					id: requesters.length + 1,
					name: 'Requester Sample',
					deleted: false,
					email: 'req.sample@yopmail.com',
					primaryEmail: 'req.sample@yopmail.com',
					mobile: '',
					phone: '',
					value: 'Requester',
					details: 'Requester <req.sample@yopmail.com>',
				});
				requesters.forEach((requester) => (requester.id = 100 + requester.id));
				return {
					requesters,
				};
			});
		}

		hooks.beforeEach(async function () {
			stubCurrentUser(TEST_USER);
			stubCurrentAccount(TEST_ACCOUNT);
			set(this, 'sinon', getSinonContext());
			this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');
			this.store = this.owner.lookup('service:store');
			this.moduleFields = this.owner.lookup('service:module-fields');
			this.agentsGroupsService = this.owner.lookup('service:agents-groups');
			mockRequesterApi.call(this);
			await this.store.findAll('workspace');
			await this.moduleFields.fetchModuleFields.perform('ticket', false, 30);
			await this.agentsGroupsService.taskInstance;
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.owner.destroy('service:router');
			this.owner.destroy('service:module-fields');
			this.owner.destroy('service:agents-groups');
			this.sinon.restore();
		});

		test('it renders', async function (assert) {
			await createNewEscalationPolicyData.call(this);

			await renderComponent();

			assert.equal(
				epForm.header.title,
				t('fs.oncall_schedule.ep.create'),
				'EP title is rendered'
			);
			assert.equal(
				epForm.header.setupLink.text,
				t('fs.oncall_schedule.ep.show.support_link'),
				'EP support link is rendered'
			);
			assert.true(epForm.name.isVisible, 'EP name field is visible');
			assert.true(epForm.shifts.isVisible, 'EP shift names field is visible');
			assert.true(
				epForm.conditionContainer.matchCondition.isVisible,
				'Condition type radio buttons are visible'
			);
			assert.true(
				epForm.conditionContainer.ruleContainer.isVisible,
				'Rule container is visible'
			);
			assert.true(
				epForm.conditionContainer.ruleContainer.addConditionBtn.isVisible,
				'Add condition button is visible'
			);
			assert.equal(epForm.epPathAccordian.length, 1, 'EP accordian is visible');
			assert.true(
				epForm.addEpLvlBtn.isVisible,
				'Add EP level button is visible'
			);
			assert.true(
				epForm.repeatCount.isVisible,
				'Repeat count field is visible'
			);
			assert.true(
				epForm.stakeholderSection.isVisible,
				'Stakeholder section is visible'
			);
		});

		test('it should save EP successfully', async function (assert) {
			const successFlash = spyFlashMessage('success');
			this.router = this.owner.lookup('service:router');
			this.sinon.stub(this.router, 'transitionTo');

			await createNewEscalationPolicyData.call(this);

			await renderComponent();

			await populateEpForm.call(this);

			assert.true(
				epForm.invalidPhBanner.isVisible,
				'Invalid agent phone number banner is visible'
			);

			await epForm.submit.click();
			await epForm.invalidPhWarningModal.proceesInvalidPhDialogBtn.click();

			assert.ok(
				successFlash.calledWith(
					this.intl.t('fs.oncall_schedule.ep.show.submit.create_success')
				)
			);
			assert.ok(
				this.router.transitionTo.calledWithMatch(
					'admin.itom.oncall-schedules.show'
				),
				'Redirected to schedule details page after saving the EP'
			);
		});

		test('it should close invalid ph dialog on cancel', async function (assert) {
			await createNewEscalationPolicyData.call(this);

			await renderComponent();

			await populateEpForm.call(this);
			await epForm.submit.click();

			assert.true(
				epForm.invalidPhWarningModal.isVisible,
				'Invalid phone warning dialog is visible'
			);

			await epForm.invalidPhWarningModal.cancelBtn.click();

			assert.false(
				epForm.invalidPhWarningModal.isVisible,
				'Invalid phone warning dialog is closed'
			);
		});

		test('it should update EP successfully', async function (assert) {
			const successFlash = spyFlashMessage('success');
			this.router = this.owner.lookup('service:router');
			this.sinon.stub(this.router, 'transitionTo');

			await createEditEscalationPolicyData.call(this);

			await renderComponent();

			assert.equal(
				epForm.name.input.value,
				this.model.name,
				'EP name is visible'
			);
			assert.equal(
				epForm.shifts.value.objectAt(0).text,
				t('fs.oncall_schedule.ep.all_shifts'),
				'Shift is visible'
			);
			assert.equal(
				epForm.conditionContainer.ruleContainer.ruleRows
					.conditionFieldsContainer.length,
				2,
				'2 condition rows are visible'
			);
			assert.equal(
				EP_PATH_DEFAULT_CONTAINER.notifiersField.value.objectAt(0).text,
				t('fs.oncall_schedule.ep.member_group.primary')
			);

			const channel = NOTIFICATION_CHANNELS.fieldChoices.find(
				(channel) =>
					channel.value ===
					this.model.escalationPolicyPaths.firstObject.channels[0]
			);
			assert.equal(
				EP_PATH_DEFAULT_CONTAINER.channelsField.value.objectAt(0).text,
				channel.text,
				'EP channel is visible'
			);

			assert.equal(
				EP_PATH_DEFAULT_CONTAINER.notifyInterval.input.value,
				this.model.escalationPolicyPaths.firstObject.notify_interval,
				'Notify interval is visible'
			);
			assert.equal(
				epForm.repeatCount.input.value,
				this.model.repeatCount,
				'Repeat count is visible'
			);

			await epForm.name.input.fillIn('EP updated');
			await selectChoose(
				epForm.shifts.dropdownTrigger,
				this.server.db.shifts[0].name
			);
			await selectChoose(
				epForm.shifts.dropdownTrigger,
				this.server.db.shifts[1].name
			);
			await selectChoose(
				EP_PATH_DEFAULT_CONTAINER.channelsField.dropdownTrigger,
				'SMS'
			);
			await selectChoose(
				EP_PATH_DEFAULT_CONTAINER.channelsField.dropdownTrigger,
				'Call'
			);
			await EP_PATH_DEFAULT_CONTAINER.channelsField.value
				.objectAt(0)
				.removeBtn.click();
			await epForm.submit.click();

			assert.ok(
				successFlash.calledWith(
					this.intl.t('fs.oncall_schedule.ep.show.submit.update_success')
				)
			);
			assert.ok(
				this.router.transitionTo.calledWithMatch(
					'admin.itom.oncall-schedules.show'
				),
				'Redirected to schedule details page after saving the EP'
			);
		});

		test('it should delete EP successfully', async function (assert) {
			const successFlash = spyFlashMessage('success');
			this.router = this.owner.lookup('service:router');
			this.sinon.stub(this.router, 'transitionTo');

			await createEditEscalationPolicyData.call(this);

			await renderComponent();

			await epForm.delete.click();

			assert.equal(
				epForm.deleteModal.modalBody.deleteScope.objectAt(0).text,
				t('fs.oncall_schedule.ep.delete_modal.desc')
			);
			assert.equal(
				epForm.deleteModal.modalBody.deleteScope.objectAt(1).text,
				t('fs.oncall_schedule.ep.delete_modal.note')
			);
			await epForm.deleteModal.modalSubmit.click();

			assert.ok(
				successFlash.calledWith(
					this.intl.t('fs.oncall_schedule.ep.delete_success')
				)
			);
			assert.ok(
				this.router.transitionTo.calledWithMatch(
					'admin.itom.oncall-schedules.show'
				),
				'Redirected to schedule details page after saving the EP'
			);
		});

		test('it should show error message on EP save error', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			this.server.internalServerError = true;

			await createNewEscalationPolicyData.call(this);

			await renderComponent();

			await populateEpForm.call(this);
			await epForm.submit.click();
			await epForm.invalidPhWarningModal.proceesInvalidPhDialogBtn.click();

			assert.ok(
				dangerFlash.calledWith(
					this.intl.t('fs.oncall_schedule.ep.show.submit.create_failure')
				)
			);
		});

		test('it should show error message on EP update error', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			this.server.internalServerError = true;

			await createEditEscalationPolicyData.call(this);

			await renderComponent();

			await epForm.name.input.fillIn('EP updated');
			await epForm.submit.click();

			assert.ok(
				dangerFlash.calledWith(
					this.intl.t('fs.oncall_schedule.ep.show.submit.update_failure')
				)
			);
		});

		test('it should show error message on EP delete error', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			this.server.internalServerError = true;

			await createEditEscalationPolicyData.call(this);

			await renderComponent();

			await epForm.delete.click();
			await epForm.deleteModal.modalSubmit.click();

			assert.ok(
				dangerFlash.calledWith(
					this.intl.t('fs.oncall_schedule.ep.delete_failure')
				)
			);
		});

		test('Validations should work', async function (assert) {
			await createNewEscalationPolicyData.call(this);

			await renderComponent();

			await epForm.submit.click();

			assert.equal(epForm.name.error, "This field can't be blank");
			assert.equal(epForm.shifts.error, "This field can't be blank");
			assert.equal(
				epForm.conditionContainer.ruleContainer.error.text,
				t('fs.oncall_schedule.ep.show.condition.errors.incomplete')
			);
			assert.equal(
				EP_PATH_DEFAULT_CONTAINER.error.objectAt(0).text,
				"This field can't be blank"
			);
			assert.equal(
				EP_PATH_DEFAULT_CONTAINER.error.objectAt(1).text,
				"This field can't be blank"
			);

			await epForm.name.input.fillIn('New EP');
			assert.notEqual(epForm.name.error, "This field can't be blank");
			await selectChoose(
				epForm.shifts.dropdownTrigger,
				t('fs.oncall_schedule.ep.all_shifts')
			);
			assert.notEqual(epForm.shifts.error, "This field can't be blank");

			await selectChoose(CONDITION_FIELD_CONTAINER.propertyField, 'Priority');
			assert.equal(
				epForm.conditionContainer.ruleContainer.error.text,
				t('fs.oncall_schedule.ep.show.condition.errors.incomplete')
			);
			await selectChoose(
				CONDITION_FIELD_CONTAINER.operatorField,
				t('fs.oncall_schedule.ep.show.condition.operators.is')
			);
			assert.equal(
				epForm.conditionContainer.ruleContainer.error.text,
				t('fs.oncall_schedule.ep.show.condition.errors.incomplete')
			);
			await selectChoose(CONDITION_FIELD_CONTAINER.valueField, 'High');
			assert.false(
				epForm.conditionContainer.ruleContainer.error.isVisible,
				'Condition validation is not shown'
			);
			await selectChoose(
				EP_PATH_DEFAULT_CONTAINER.notifiersField.dropdownTrigger,
				t('fs.oncall_schedule.ep.member_group.primary')
			);
			assert.notEqual(
				EP_PATH_DEFAULT_CONTAINER.error.objectAt(0).text,
				"This field can't be blank"
			);
			await selectChoose(
				EP_PATH_DEFAULT_CONTAINER.channelsField.dropdownTrigger,
				'Call'
			);
			assert.notEqual(
				EP_PATH_DEFAULT_CONTAINER.error.objectAt(1).text,
				"This field can't be blank"
			);
		});

		test('Cancel EP should redirect to list page', async function (assert) {
			this.router = this.owner.lookup('service:router');
			this.sinon.stub(this.router, 'transitionTo');

			await createNewEscalationPolicyData.call(this);

			await renderComponent();

			await epForm.name.input.fillIn('New EP');
			this.router.trigger('routeWillChange', {
				from: {
					name: 'admin.itom.oncall-schedules.show.escalation-policies.new',
				},
				to: { name: 'admin.itom.oncall-schedules.show.index' },
				abort: this.sinon.stub(),
			});
			await settled();

			await epForm.cancel.click();

			assert.true(
				epForm.closeConfirmationModal.isVisible,
				'Close EP confirmation modal is visible'
			);
			assert.equal(
				epForm.closeConfirmationModal.modalBody.text,
				t('fs.oncall_schedule.ep.show.unsaved_changes_warning')
			);
			//TODO: Check route issue

			// await epForm.closeConfirmationModal.modalSubmit.click();

			// assert.ok(
			// 	this.router.transitionTo.calledWithMatch(
			// 		'admin.itom.oncall-schedules.show'
			// 	),
			// 	'Redirected to schedule details page after saving the EP'
			// );
		});

		test('Close cancel EP dialog works', async function (assert) {
			await createNewEscalationPolicyData.call(this);

			await renderComponent();

			await epForm.cancel.click();

			assert.true(
				epForm.closeConfirmationModal.isVisible,
				'Cancel EP confirmation modal is visible'
			);

			await epForm.closeConfirmationModal.modalCancel.click();

			assert.false(
				epForm.closeConfirmationModal.isVisible,
				'Cancel EP confirmation modal is closed'
			);
		});

		test('it should add and delete new condition for EP', async function (assert) {
			await createNewEscalationPolicyData.call(this);

			await renderComponent();

			assert.equal(
				epForm.conditionContainer.ruleContainer.ruleRows
					.conditionFieldsContainer.length,
				1,
				'1 EP condition row is rendered'
			);

			await selectChoose(CONDITION_FIELD_CONTAINER.propertyField, 'Category');
			await selectChoose(
				CONDITION_FIELD_CONTAINER.operatorField,
				t('fs.oncall_schedule.ep.show.condition.operators.is')
			);
			await selectChoose(
				CONDITION_FIELD_CONTAINER.dependentField.dropdownTrigger,
				'Legal Review - Customer Documents'
			);

			await selectChoose(
				CONDITION_FIELD_CONTAINER.dependentField.subCategory.dropdownTrigger,
				'NDA'
			);

			await epForm.conditionContainer.ruleContainer.addConditionBtn.click();

			assert.equal(
				epForm.conditionContainer.ruleContainer.ruleRows
					.conditionFieldsContainer.length,
				2,
				'EP condition row is added'
			);

			await epForm.conditionContainer.ruleContainer.ruleRows.conditionFieldsContainer
				.objectAt(0)
				.deleteConditionBtn.click();

			assert.equal(
				epForm.conditionContainer.ruleContainer.ruleRows
					.conditionFieldsContainer.length,
				1,
				'EP condition row is deleted'
			);
		});

		test('add and delete escalation levels works', async function (assert) {
			await createNewEscalationPolicyData.call(this);

			await renderComponent();

			assert.equal(epForm.epPathAccordian.length, 1, '1 EP level is visible');
			assert.equal(
				this.model.escalationPolicyPaths.length,
				1,
				'1 EP level is present in the model'
			);

			for (let i = 0; i < 4; i++) {
				await epForm.addEpLvlBtn.click();
			}

			assert.false(
				epForm.addEpLvlBtn.isVisible,
				'Add EP level button is not visible'
			);
			assert.equal(epForm.epPathAccordian.length, 5, '5 EP levels are visible');
			assert.equal(
				this.model.escalationPolicyPaths.length,
				5,
				'5 EP levels are present in the model'
			);

			await epForm.epPathAccordian.objectAt(0).deleteEpLvlBtn.click();
			assert.equal(epForm.epPathAccordian.length, 4, '4 EP levels are visible');
			assert.equal(
				this.model.escalationPolicyPaths.length,
				4,
				'4 EP levels are present in the model'
			);
			assert.true(
				epForm.addEpLvlBtn.isVisible,
				'Add EP level button is visible'
			);
		});

		test('add and delete notification path works', async function (assert) {
			await createNewEscalationPolicyData.call(this);

			await renderComponent();

			assert.equal(
				epForm.epPathAccordian.objectAt(0).epRuleContainer.ruleRows.ruleRow
					.length,
				0,
				'No EP path is added'
			);
			assert.equal(
				this.model.escalationPolicyPaths.length,
				1,
				'1 EP path is present in the model'
			);

			await epForm.epPathAccordian.objectAt(0).epRuleContainer.addBtn.click();

			assert.equal(
				epForm.epPathAccordian.objectAt(0).epRuleContainer.ruleRows.ruleRow
					.length,
				1,
				'1 notification path is added'
			);
			assert.equal(
				this.model.escalationPolicyPaths.length,
				2,
				'2 EP paths are present in the model'
			);
			assert.equal(
				this.model.escalationPolicyPaths.objectAt(0).level,
				1,
				'EP level is 1 for the first notification path'
			);
			assert.equal(
				this.model.escalationPolicyPaths.objectAt(1).level,
				1,
				'EP level is 1 for the second notification path'
			);

			await epForm.epPathAccordian
				.objectAt(0)
				.epRuleContainer.ruleRows.ruleRow.objectAt(0)
				.deleteBtn.click();
			assert.equal(
				epForm.epPathAccordian.objectAt(0).epRuleContainer.ruleRows.ruleRow
					.length,
				0,
				'EP path is deleted'
			);
			assert.equal(
				this.model.escalationPolicyPaths.length,
				1,
				'1 EP path is in the model'
			);
		});

		test('update agent phone number works', async function (assert) {
			const INVALID_PH_AGENT =
				INVALID_AGENT_CONTACT_MODAL.agentList.objectAt(0);
			const INVALID_PH_REQUESTER =
				INVALID_AGENT_CONTACT_MODAL.agentList.objectAt(1);

			await createNewEscalationPolicyData.call(this);

			await renderComponent();

			await clickTrigger(
				EP_PATH_DEFAULT_CONTAINER.notifiersField.dropdownTrigger
			);
			await EP_PATH_DEFAULT_CONTAINER.notifiersField.agentTab.click();
			await EP_PATH_DEFAULT_CONTAINER.notifiersField.tabList
				.objectAt(1)
				.agentValue.objectAt(0)
				.click();

			await clickTrigger(
				epForm.stakeholderSection.notifiersField.dropdownTrigger
			);
			await epForm.stakeholderSection.requesterTab.click();
			await epForm.stakeholderSection.notifiersField.value.objectAt(0).click();
			await epForm.invalidPhoneBanner.link.click();

			assert.true(INVALID_AGENT_CONTACT_MODAL.exists);

			await INVALID_PH_AGENT.phoneNumberContainer
				.objectAt(0)
				.openCountryCodeDropdown();

			await INVALID_PH_AGENT.phoneNumberContainer
				.objectAt(0)
				.selectCountryCode();

			await INVALID_PH_AGENT.phoneNumberContainer
				.objectAt(0)
				.fillPhoneNumber('3232323232');

			await INVALID_PH_REQUESTER.phoneNumberContainer
				.objectAt(0)
				.openCountryCodeDropdown();

			await INVALID_PH_REQUESTER.phoneNumberContainer
				.objectAt(0)
				.selectCountryCode();

			await INVALID_PH_REQUESTER.phoneNumberContainer
				.objectAt(0)
				.fillPhoneNumber('3232323232');

			await INVALID_AGENT_CONTACT_MODAL.actions.save();

			assert.false(INVALID_AGENT_CONTACT_MODAL.exists);
		});

		test('show error message on phone update error', async function (assert) {
			const INVALID_PH_AGENT =
				INVALID_AGENT_CONTACT_MODAL.agentList.objectAt(0);

			await createNewEscalationPolicyData.call(this);
			this.server.internalServerError = true;
			const dangerFlash = spyFlashMessage('danger');

			await renderComponent();

			await clickTrigger(
				EP_PATH_DEFAULT_CONTAINER.notifiersField.dropdownTrigger
			);
			await EP_PATH_DEFAULT_CONTAINER.notifiersField.agentTab.click();
			await EP_PATH_DEFAULT_CONTAINER.notifiersField.tabList
				.objectAt(1)
				.agentValue.objectAt(0)
				.click();
			await epForm.invalidPhoneBanner.link.click();

			await INVALID_PH_AGENT.phoneNumberContainer
				.objectAt(0)
				.openCountryCodeDropdown();

			await INVALID_PH_AGENT.phoneNumberContainer
				.objectAt(0)
				.selectCountryCode();

			await INVALID_PH_AGENT.phoneNumberContainer
				.objectAt(0)
				.fillPhoneNumber('3232323232');

			await INVALID_AGENT_CONTACT_MODAL.actions.save();

			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong'))
			);

			this.server.internalServerError = false;
			this.server.message = true;

			await INVALID_AGENT_CONTACT_MODAL.actions.save();

			assert.ok(dangerFlash.calledWith('Update failed'));
		});

		test('search stakeholder should work', async function (assert) {
			await createNewEscalationPolicyData.call(this);

			await renderComponent();

			assert.equal(
				this.model.stakeholders.notifiers.length,
				0,
				'No notifier is present in the model'
			);

			await epForm.stakeholderSection.notifiersField.input.fillIn('Agent Five');

			assert.equal(
				epForm.stakeholderSection.notifiersField.value.length,
				1,
				'Searched agent is displayed'
			);

			await epForm.stakeholderSection.notifiersField.value.objectAt(0).click();

			assert.equal(
				this.model.stakeholders.notifiers.length,
				1,
				'1 notifier is present in the model'
			);
		});
	}
);
