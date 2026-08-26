import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties, set } from '@ember/object';
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import { t } from 'ember-intl/test-support';
import { create } from 'ember-cli-page-object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import workspace from "freshservice/utils/workspace";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupLibPhoneNumber } from 'freshservice/tests/lib/test-helpers/setup-libphonenumber';

import SHIFT from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/shift';
import {
	getScheduleData,
	getNewShiftData,
	constructShiftData,
	createCloneShiftData,
} from 'freshservice/tests/integration/helpers/oncall-schedule/schedule';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import breadCrumb from 'freshservice/tests/pages/components/ui-components/workspace/breadcrumb';

const shift = create(SHIFT);

const TEST_USER = {
	privileges: ['manage_schedules', 'manage_agents', 'manage_contacts', 'override_shifts'],
	userData: {
		privileged_workspaces: {
			manage_schedules: [1],
			manage_agents: [1],
			manage_contacts: [1],
			override_shifts: [1],
		},
	},
};
const TEST_ACCOUNT = {

	features: ['oncall_scheduling'],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 30,
};

async function renderComponent() {
	await render(
		hbs`<Admin::Itom::OncallSchedules::Shift @model={{this.model}} />`
	);
}

module(
	'Integration | Component | admin/itom/oncall-schedules/shift',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks, {
			fs: {
				oncall_schedule: {
					shift: {
						create_a_shift: 'Create a Shift',
						update_invalid_ph: {
							invalid_ph_notification:
								'Some agents have an invalid phone number configured in their profiles. <a {attrs}>Click here</a> to review and update them.',
						},
						success_shift_create: 'Shift created successfully',
						success_shift_delete: 'Shift deleted successfully',
						success_shift_with_phone_error: 'Shift updated successfully with phone number validation warnings',
						shift_delete_failure: 'Failed to delete shift',
						name_already_taken: 'Shift with the given name already exists in the same schedule'
					},
				},
				errors: {
					something_went_wrong: 'Something went wrong'
				}
			},
		});
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupLibPhoneNumber(hooks);

		hooks.beforeEach(async function () {
			set(this, 'sinon', getSinonContext());
			this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/30');
			this.store = this.owner.lookup('service:store');
			await this.store.findAll('workspace');
			this.oncallScheduleService = this.owner.lookup('service:oncall-schedule');
			this.dateTimeFormats = this.owner.lookup('service:dateTimeFormats');

			stubCurrentUser(TEST_USER);
			stubCurrentAccount(TEST_ACCOUNT);
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.owner.destroy('service:dateTimeFormats');
			this.owner.destroy('service:router');
			this.owner.destroy('service:oncall-schedule');
			this.sinon.restore();
		});

		async function createNewShift() {
			const schedule = await getScheduleData.call(this);
			const shift = getNewShiftData.call(this, schedule);

			setProperties(this.dateTimeFormats, {
				currentUser: {
					timeZone: 'Chennai',
				},
			});
		set(shift, 'timezone', this.dateTimeFormats.currentUser.timeZone);

		setProperties(this, {
			model: shift
		});
		}

		async function createShiftForEditAndClone(isCloneAction) {
			const schedule = await getScheduleData.call(this, true);
			const shift = constructShiftData(schedule, this.oncallScheduleService);

			let modelCopy;
			if (isCloneAction) {
				modelCopy = await createCloneShiftData.call(this, shift, schedule);
			}

			setProperties(this, {
				model: isCloneAction ? modelCopy : shift,
			});
		}

		test('it should render the shift', async function (assert) {
			await createNewShift.call(this);

			await renderComponent();

			assert.equal(
				shift.header.title,
				t('fs.oncall_schedule.shift.create_a_shift'),
				'Shift title is visible'
			);
			assert.true(
				shift.header.setupLink.isVisible,
				'Shift setup link is visible'
			);
			assert.true(shift.nameField.isVisible, 'Shift name field is visible');
			assert.true(
				shift.shiftTabContainer.rosterDetailsTab.isPresent,
				'Roster details tab is visible'
			);
			assert.true(
				shift.shiftTabContainer.shiftRemindersTab.isPresent,
				'Shift reminders tab is visible'
			);
			assert.true(
				shift.footer.saveBtn.isVisible,
				'Shift save button is visible'
			);
			assert.true(
				shift.footer.cancelBtn.isVisible,
				'Shift cancel button is visible'
			);
			assert.true(
				shift.shiftPreview.timeline.isVisible,
				'Shift preview container is visible'
			);
		});

		test('it should save shift successfully', async function (assert) {
			const primaryRosterMemberContainer = shift.rosterTabContainer.tabContentPane.objectAt(0).rosterLeftPane.rosterMembers.container;
			await createNewShift.call(this);
			this.router = this.owner.lookup('service:router');
			this.sinon.stub(this.router, 'transitionTo');

			await renderComponent();

			await shift.nameField.input.fillIn('New shift');
			await clickTrigger(
				primaryRosterMemberContainer.agentDropdown.scope
			);
			await primaryRosterMemberContainer.agentList.objectAt(0)
				.click();
			await primaryRosterMemberContainer.addBtn.click();

			await shift.rosterTabContainer.tabItems.objectAt(1).click();
			await clickTrigger(
				shift.rosterTabContainer.tabContentPane.objectAt(1).rosterLeftPane
					.rosterMembers.container.secondaryAgentDropdown.scope
			);
			await shift.rosterTabContainer.tabContentPane
				.objectAt(1)
				.rosterLeftPane.rosterMembers.container.agentList.objectAt(0)
				.click();
			await shift.rosterTabContainer.tabContentPane
				.objectAt(1)
				.rosterLeftPane.rosterMembers.container.addBtn.click();

			await shift.rosterTabContainer.tabItems.objectAt(2).click();
			await clickTrigger(
				shift.rosterTabContainer.tabContentPane.objectAt(2).rosterLeftPane
					.rosterMembers.container.tertiaryAgentDropdown.scope
			);
			await shift.rosterTabContainer.tabContentPane
				.objectAt(2)
				.rosterLeftPane.rosterMembers.container.agentList.objectAt(0)
				.click();
			await shift.rosterTabContainer.tabContentPane
				.objectAt(2)
				.rosterLeftPane.rosterMembers.container.addBtn.click();
				
			await shift.shiftTabContainer.tabItems.objectAt(1).click();
			await shift.shiftRemindersTabContent.reminderContainer.overrideCheckbox.click();
			await clickTrigger(shift.shiftRemindersTabContent.reminderContainer.timeInterval.dropdown.scope);
			await shift.shiftRemindersTabContent.reminderContainer.timeInterval.options.list.objectAt(2).click(); // Select 3rd option (1 hour)
			
			await shift.footer.saveBtn.click();

			assert.true(shift.popupModal.isVisible, 'Save shift popup is visible');

			await shift.popupModal.saveBtn.click();

			assert.ok(
				this.router.transitionTo.calledWithMatch(
					'admin.itom.oncall-schedules.show'
				),
				'Redirected to schedule details page after saving the shift'
			);
		});

		test('it should show error messages on shift save error', async function (assert) {
			const primaryRosterMemberContainer = shift.rosterTabContainer.tabContentPane.objectAt(0).rosterLeftPane.rosterMembers.container;
			await createNewShift.call(this);
			this.server.internalServerError = true;
			const dangerFlash = spyFlashMessage('danger');

			await renderComponent();

			await shift.nameField.input.fillIn('New shift');
			await clickTrigger(
				primaryRosterMemberContainer.agentDropdown.scope
			);
			await primaryRosterMemberContainer.agentList.objectAt(0)
				.click();
			await primaryRosterMemberContainer.addBtn.click();
			await shift.timezoneContainer.endDateToggle.click();
			await shift.footer.saveBtn.click();
			await shift.popupModal.saveBtn.click();

			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong'))
			);
			this.server.internalServerError = false;
			this.server.duplicateShiftNameError = true;

			await shift.footer.saveBtn.click();
			await shift.popupModal.saveBtn.click();

			assert.ok(
				dangerFlash.calledWith(
					this.intl.t('fs.oncall_schedule.shift.name_already_taken')
				)
			);
		});

		test('it should cancel shift and redirect to schedule detail page', async function (assert) {
			const primaryRosterMemberContainer = shift.rosterTabContainer.tabContentPane.objectAt(0).rosterLeftPane.rosterMembers.container;
			await createNewShift.call(this);
			this.router = this.owner.lookup('service:router');
			this.sinon.stub(this.router, 'transitionTo');

			await renderComponent();

			await clickTrigger(
				primaryRosterMemberContainer.agentDropdown.scope
			);
			await primaryRosterMemberContainer.agentList.objectAt(0)
				.click();
			await primaryRosterMemberContainer.addBtn.click();
			await shift.footer.cancelBtn.click();

			assert.true(shift.popupModal.isVisible, 'Cancel pop up is visible');
			await shift.popupModal.saveBtn.click();

			assert.ok(
				this.router.transitionTo.calledWithMatch(
					'admin.itom.oncall-schedules.show'
				),
				'Redirected to schedule details page'
			);
		});

		test('it should update shift successfully in edit mode', async function (assert) {
			await createShiftForEditAndClone.call(this);
			const warningFlash = spyFlashMessage('warning');

			this.router = this.owner.lookup('service:router');
			this.sinon.stub(this.router, 'transitionTo');

			await render(
				hbs`<Admin::Itom::OncallSchedules::Shift @editAction={{true}} @model={{this.model}} />`
			);

			assert.equal(shift.nameField.input.value, this.model.name, 'Shift name is rendered');

			await shift.nameField.input.fillIn('Shift updated');

			await shift.footer.saveBtn.click();
			await shift.popupModal.saveBtn.click();

			assert.ok(
				warningFlash.calledWith(
					this.intl.t('fs.oncall_schedule.shift.success_shift_with_phone_error')
				)
			);

			assert.ok(
				this.router.transitionTo.calledWithMatch(
					'admin.itom.oncall-schedules.show'
				),
				'Redirected to schedule details page after saving the shift'
			);
		});

		test('it should be able to override and delete override successfully', async function (assert) {
			await createShiftForEditAndClone.call(this);
			await render(
				hbs`<Admin::Itom::OncallSchedules::Shift @editAction={{true}} @model={{this.model}} />`
			);

			await shift.shiftPreview.timeline.shiftEvent.objectAt(0).btn.click();
			await shift.shiftPreview.timeline.provideCoverageBtn.click();
			await shift.shiftPreview.timeline.saveOverrideBtn.click();
			await settled();

			assert.equal(
				this.model.rosters.objectAt(0).shiftEventOverrides.length,
				1,
				'Shift event override is created'
			);

			await shift.shiftPreview.timeline.shiftEvent.objectAt(0).btn.click();
			await shift.shiftPreview.timeline.deleteOverrideBtn.click();
			await shift.shiftPreview.deleteOverrideConfirmationBtn.click();
			await settled();

			assert.equal(
				this.model.rosters.objectAt(0).shiftEventOverrides.length,
				2,
				'Shift event override is deleted'
			);
		});

		test('it should delete the shift successfully', async function (assert) {
			await createShiftForEditAndClone.call(this);
			const successFlash = spyFlashMessage('success');

			this.router = this.owner.lookup('service:router');
			this.sinon.stub(this.router, 'transitionTo');

			await render(
				hbs`<Admin::Itom::OncallSchedules::Shift @editAction={{true}} @model={{this.model}} />`
			);
			await shift.deleteBtn.click();
			await shift.popupModal.saveBtn.click();

			assert.ok(
				this.router.transitionTo.calledWithMatch(
					'admin.itom.oncall-schedules.show'
				),
				'Redirected to schedule details page after saving the shift'
			);

			assert.ok(
				successFlash.calledWith(
					this.intl.t('fs.oncall_schedule.shift.success_shift_delete')
				)
			);
		});

		test('it should show error message on delete shift', async function (assert) {
			await createShiftForEditAndClone.call(this);
			this.server.internalServerError = true;
			const dangerFlash = spyFlashMessage('danger');

			await render(
				hbs`<Admin::Itom::OncallSchedules::Shift @editAction={{true}} @model={{this.model}} />`
			);
			await shift.deleteBtn.click();
			await shift.popupModal.saveBtn.click();

			assert.ok(
				dangerFlash.calledWith(
					this.intl.t('fs.oncall_schedule.shift.shift_delete_failure')
				)
			);
		});

		test('it should clone the shift and save successfully', async function (assert) {
			await createShiftForEditAndClone.call(this, true);
			const successFlash = spyFlashMessage('success');

			this.router = this.owner.lookup('service:router');
			this.sinon.stub(this.router, 'transitionTo');

			await render(
				hbs`<Admin::Itom::OncallSchedules::Shift @cloneAction={{true}} @model={{this.model}} />`
			);

			assert.false(
				shift.timezoneContainer.startDate.disabled,
				'Start date time field is enabled'
			);
			assert.notOk(
				shift.timezoneContainer.timezone.disabled,
				'Timezone field is enabled'
			);
			assert.ok(shift.nameField.input.value, `Copy of ${this.model.name}`);

			await shift.footer.saveBtn.click();
			await shift.popupModal.saveBtn.click();

			assert.ok(
				successFlash.calledWith(
					this.intl.t('fs.oncall_schedule.shift.success_shift_create')
				)
			);

			assert.ok(
				this.router.transitionTo.calledWithMatch(
					'admin.itom.oncall-schedules.show'
				),
				'Redirected to schedule details page after saving the shift'
			);
		});

        test('should render proper breadcrumb for edit action', async function(assert) {
            await createShiftForEditAndClone.call(this);

            this.store.pushPayload(workspaceListData);
            stubCurrentAccount({ currentWorkspaceId: 1, isSingleWsMode: false });

			await render(
                hbs`<Admin::Itom::OncallSchedules::Shift @editAction={{true}} @model={{this.model}} />`
            );

            assert.ok(breadCrumb.globalWorkspace);
            assert.dom('.long-breadcrumbs').exists('Breadcrumb rendered properly');
            assert.dom('[data-test-id="on-call-schedule-title"]').exists('First level rendered properly');
            assert.dom('[data-test-id="ocs-shift-list-page"]').exists('Second level rendered properly');
            assert.dom('[data-test-id="edit-shift"]').exists('Third level rendered properly');
        });
	}
);
