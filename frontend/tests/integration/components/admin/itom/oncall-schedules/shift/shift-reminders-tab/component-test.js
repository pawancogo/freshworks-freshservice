import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties, set } from '@ember/object';
import { t } from 'ember-intl/test-support';
import { create } from 'ember-cli-page-object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import workspace from "freshservice/utils/workspace";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

import SHIFT_REMINDERS_TAB from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/shift-reminders-tab';
import {
	getScheduleData,
	getNewShiftData,
	constructShiftData,
	createCloneShiftData,
} from 'freshservice/tests/integration/helpers/oncall-schedule/schedule';
import {
	SHIFT_REMINDER_INTERVAL_IN_MINS,
	CHANNEL_ID_MAP,
} from 'freshservice/constants/admin/itom/shift';

const shiftRemindersTab = create(SHIFT_REMINDERS_TAB);

const TEST_USER = {
	privileges: ['manage_schedules', 'manage_agents', 'manage_contacts'],
	userData: {
		privileged_workspaces: {
			manage_schedules: [1],
			manage_agents: [1],
			manage_contacts: [1]
		}
	}
};

const TEST_ACCOUNT = {
	features: ['oncall_scheduling'],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 30,
};

async function renderComponent() {
	await render(
		hbs`<Admin::Itom::OncallSchedules::Shift::ShiftRemindersTab 
			@shiftModel={{this.model}} 
			@editAction={{this.editAction}}
			@onRegister={{this.onRegister}} />`
	);
}

module(
	'Integration | Component | admin/itom/oncall-schedules/shift/shift-reminders-tab',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks, {
			fs: {
				oncall_schedule: {
					shift: {
						shift_reminders: {
							title: 'Shift Reminders',
							description: 'Configure when agents should be reminded about their upcoming shifts',
							tab_label: 'Shift Reminders',
							hours_before_shift_starts: 'hours before shift starts',
							headers: {
								reminder_time: 'Reminder Time',
								override_setting: 'Override Agent Preference'
							},
							disabled_tooltip: 'This setting is disabled because reminders are turned off',
							override_agent_tooltip: 'Override individual agent preferences for this shift',
							shift_email_admin_override: 'Email reminders are disabled for this workspace. <a {attrs}>Enable them</a> to configure shift reminders.'
						}
					}
				},
				errors: {
					something_went_wrong: 'Something went wrong'
				}
			}
		});
		setupMirage(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			set(this, 'sinon', getSinonContext());
			this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/30');
			this.store = this.owner.lookup('service:store');
			await this.store.findAll('workspace');
			this.oncallScheduleService = this.owner.lookup('service:oncall-schedule');
			this.dateTimeFormats = this.owner.lookup('service:dateTimeFormats');

			stubCurrentUser(TEST_USER);
			stubCurrentAccount(TEST_ACCOUNT);
			
			// Mock onRegister callback
			this.onRegister = this.sinon.spy();
			this.editAction = false;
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

		async function createShiftForEdit() {
			const schedule = await getScheduleData.call(this, true);
			const shift = constructShiftData(schedule, this.oncallScheduleService);

			setProperties(this, {
				model: shift,
				editAction: true
			});
		}

		test('it renders the shift reminders tab with all elements', async function (assert) {
			await createNewShift.call(this);
			await renderComponent();

			assert.equal(
				shiftRemindersTab.title,
				t('fs.oncall_schedule.shift.shift_reminders.title'),
				'Shift reminders title is visible'
			);
			assert.equal(
				shiftRemindersTab.description,
				t('fs.oncall_schedule.shift.shift_reminders.description'),
				'Shift reminders description is visible'
			);
			assert.true(
				shiftRemindersTab.reminderContainer.isPresent,
				'Reminder container is visible'
			);
			assert.equal(
				shiftRemindersTab.reminderContainer.headers.reminderTime,
				t('fs.oncall_schedule.shift.shift_reminders.headers.reminder_time'),
				'Reminder time header is visible'
			);
			assert.dom(shiftRemindersTab.reminderContainer.timeInterval.dropdown.scope).exists(
				'Time interval dropdown is visible'
			);
			assert.dom(shiftRemindersTab.reminderContainer.overrideCheckbox.scope).exists(
				'Override checkbox is visible'
			);
		});

		test('it registers component with parent on initialization', async function (assert) {
			await createNewShift.call(this);
			await renderComponent();

			assert.ok(
				this.onRegister.calledOnce,
				'onRegister callback was called once during component initialization'
			);
		});

		test('it loads default reminder preferences for new shift', async function (assert) {
			await createNewShift.call(this);
			await renderComponent();

			assert.false(
				shiftRemindersTab.reminderContainer.overrideCheckbox.isChecked,
				'Override checkbox should be unchecked for default preferences'
			);
		});

		test('it enables/disables time interval based on override checkbox', async function (assert) {
			await createNewShift.call(this);
			await renderComponent();

			await shiftRemindersTab.reminderContainer.overrideCheckbox.click();

			assert.true(
				shiftRemindersTab.reminderContainer.overrideCheckbox.isChecked,
				'Override checkbox should be checked after click'
			);

			await shiftRemindersTab.reminderContainer.overrideCheckbox.click();

			assert.false(
				shiftRemindersTab.reminderContainer.overrideCheckbox.isChecked,
				'Override checkbox should be unchecked after second click'
			);
		});

		test('it shows alert banner when reminders are disabled', async function (assert) {
			await createShiftForEditAndClone.call(this);
			await renderComponent();

			assert.true(
				shiftRemindersTab.alertBanner.isPresent,
				'Alert banner should be visible when reminders are disabled'
			);
		});

		test('it loads existing reminder preferences for edit mode', async function (assert) {
			await createShiftForEdit.call(this);
			await renderComponent();

			assert.true(
				shiftRemindersTab.reminderContainer.overrideCheckbox.isChecked,
				'Override checkbox should be checked for existing shift'
			);
		});

		test('it handles API errors during initialization', async function (assert) {
			await createNewShift.call(this);
			this.server.internalServerError = true;
			const dangerFlash = spyFlashMessage('danger');

			await renderComponent();

			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')),
				'Error message should be shown when API fails'
			);
			
			this.server.internalServerError = false;
		});

		test('it disables form elements when reminders are globally disabled', async function (assert) {
			await createShiftForEditAndClone.call(this);
			
			// Mock disabled state
			this.server.get('/api/_/oncall/ws/:id/schedules/:schedule_id/reminder-preferences/default', () => {
				return {
					channels: [CHANNEL_ID_MAP.EMAIL],
					reminder_time_in_minutes: SHIFT_REMINDER_INTERVAL_IN_MINS,
					is_admin_overridden: false,
					enabled: false
				};
			});

			await renderComponent();

			// Wait for initTask to complete
			//await new Promise(resolve => setTimeout(resolve, 100));

			assert.true(
				shiftRemindersTab.reminderContainer.overrideCheckbox.isDisabled,
				'Override checkbox should be disabled when reminders are globally disabled'
			);
		});
	}
);