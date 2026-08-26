import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { create } from 'ember-cli-page-object';
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties, set } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import workspace from 'freshservice/utils/workspace';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupLibPhoneNumber } from 'freshservice/tests/lib/test-helpers/setup-libphonenumber';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import {
	getScheduleData,
	getNewShiftData,
} from 'freshservice/tests/integration/helpers/oncall-schedule/schedule';
import SHIFT from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/shift';
import INVALID_AGENT_CONTACT_MODAL from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/update-agent-phone';

const shift = create(SHIFT);

const TEST_USER = {
	privileges: [
		'manage_schedules',
		'manage_agents',
		'manage_contacts',
		'override_shifts',
	],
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
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 30,
};

async function renderRosterDetailsTab() {
	await render(hbs`
		<FormFor
			@object={{this.model}}
			@class="ember-form"
			@onChange={{this.saveAction}} as |f|>
			<Admin::Itom::OncallSchedules::Shift::RosterDetailsTab 
				@f={{f}}
				@shiftModel={{this.model}} 
				@editAction={{this.editAction}}
				@cloneAction={{this.cloneAction}}
				@scheduleId={{this.scheduleId}}
				@onRegister={{this.onRegister}} />
		</FormFor>
	`);
}

module(
	'Integration | Component | admin/itom/oncall-schedules/shift/roster-details-tab',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks, {
			fs: {
				oncall_schedule: {
					shift: {
						update_invalid_ph: {
							invalid_ph_notification:
								'Some agents have an invalid phone number configured in their profiles. <a {attrs}>Click here</a> to review and update them.',
						},
						success_shift_with_phone_error:
							'Shift updated successfully with phone number validation warnings',
						roster_details: 'Roster Details',
						name_already_taken:
							'Shift with the given name already exists in the same schedule',
					},
				},
				errors: {
					something_went_wrong: 'Something went wrong',
				},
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

			setProperties(this, {
				saveAction: this.sinon.spy(),
				editAction: false,
				cloneAction: false,
				scheduleId: 1,
				onRegister: this.sinon.spy(),
			});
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
				model: shift,
				scheduleId: schedule.id,
			});
		}

		test('it renders roster details tab', async function (assert) {
			await createNewShift.call(this);
			await renderRosterDetailsTab();

			assert
				.dom('.roster-tab-container')
				.exists('Roster tab container is rendered');
			assert
				.dom('[data-test-id="primary-roster"]')
				.exists('Primary roster tab exists');
			assert
				.dom('[data-test-id="secondary-roster"]')
				.exists('Secondary roster tab exists');
			assert
				.dom('[data-test-id="tertiary-roster"]')
				.exists('Tertiary roster tab exists');
			assert.true(
				shift.timezoneContainer.startDate.isVisible,
				'Shift start date is visible'
			);
			assert.true(
				shift.timezoneContainer.endDateToggle.isVisible,
				'End date toggle is visible'
			);
			assert.true(
				shift.timezoneContainer.timezone.isVisible,
				'Shift timezone is visible'
			);
		});

		test('it registers component with parent on initialization', async function (assert) {
			await createNewShift.call(this);
			await renderRosterDetailsTab();

			assert.ok(
				this.onRegister.calledOnce,
				'onRegister callback was called once during component initialization'
			);
		});

		test('it should show and hide end date on toggling switch', async function (assert) {
			createNewShift.call(this);
			await renderRosterDetailsTab();

			await shift.timezoneContainer.endDateToggle.click();
			assert.true(
				shift.timezoneContainer.endDate.isVisible,
				'End date is visible'
			);
			await shift.timezoneContainer.endDateToggle.click();
			assert.false(
				shift.timezoneContainer.endDate.isVisible,
				'End date is not visible'
			);
		});

		test('it should handle replicate primary oncall functionality', async function (assert) {
			const primaryRosterTypeContainer =
				shift.rosterTabContainer.tabContentPane.objectAt(0).rosterRightPane
					.rotationType.rotationTypeField;
			await createNewShift.call(this);
			await renderRosterDetailsTab();

			await clickTrigger(primaryRosterTypeContainer.dropdown.scope);
			await primaryRosterTypeContainer.types.objectAt(1).click();

			assert.true(
				shift.rosterTabContainer.tabContentPane.objectAt(0).rosterRightPane
					.rotationType.subRotationTypeField.week.isVisible,
				'Weekly subrotation field is visible in primary roster'
			);

			await shift.rosterTabContainer.tabItems.objectAt(1).click();
			assert.false(
				shift.rosterTabContainer.tabContentPane.objectAt(1).rosterRightPane
					.rotationType.subRotationTypeField.week.isVisible,
				'Weekly subrotation field is not visible in secondary roster'
			);

			await shift.rosterTabContainer.tabContentPane
				.objectAt(1)
				.rosterRightPane.replicatePrimaryOncallBtn.click();

			assert.true(
				shift.rosterTabContainer.tabContentPane.objectAt(1).rosterRightPane
					.rotationType.subRotationTypeField.week.isVisible,
				'Weekly subrotation field is visible in secondary roster'
			);
		});

		test('it should disable start date and timezone fields in edit mode', async function (assert) {
			await createNewShift.call(this);
			this.editAction = true;
			await renderRosterDetailsTab();

			assert.ok(
				shift.timezoneContainer.startDate.disabled,
				'Start date time field is disabled'
			);
			assert.ok(
				shift.timezoneContainer.timezone.disabled,
				'Timezone field is disabled'
			);
		});
		
		module(
			'Update Agent phone number',
			function (hooks) {
				hooks.beforeEach(async function () {
					this.store = this.owner.lookup('service:store');
					this.oncallScheduleService = this.owner.lookup('service:oncall-schedule');
					this.dateTimeFormats = this.owner.lookup('service:dateTimeFormats');

					set(this, 'sinon', getSinonContext());

					stubCurrentUser(TEST_USER);
					stubCurrentAccount(TEST_ACCOUNT);
					createNewShift.call(this);
				});

				hooks.after(function () {
					this.sinon.restore();
				});

				test('it should save invalid phone number', async function (assert) {
					const primaryRosterMemberContainer = shift.rosterTabContainer.tabContentPane.objectAt(0).rosterLeftPane.rosterMembers.container;
					await renderRosterDetailsTab();

					await clickTrigger(
						primaryRosterMemberContainer.agentDropdown.scope
					);
					await primaryRosterMemberContainer.agentList.objectAt(0)
						.click();
					await primaryRosterMemberContainer.addBtn.click();
					await shift.invalidPhoneBanner.link.click();

					assert.true(INVALID_AGENT_CONTACT_MODAL.exists);

					await INVALID_AGENT_CONTACT_MODAL.agentList
						.objectAt(0)
						.phoneNumberContainer.objectAt(0)
						.openCountryCodeDropdown();

					await INVALID_AGENT_CONTACT_MODAL.agentList
						.objectAt(0)
						.phoneNumberContainer.objectAt(0)
						.selectCountryCode();

					await INVALID_AGENT_CONTACT_MODAL.agentList
						.objectAt(0)
						.phoneNumberContainer.objectAt(0)
						.fillPhoneNumber('3232323232');

					await INVALID_AGENT_CONTACT_MODAL.actions.save();

					assert.false(INVALID_AGENT_CONTACT_MODAL.exists);
				});

				test('it should show error message on server error for invalid phone number save', async function (assert) {
					const primaryRosterMemberContainer = shift.rosterTabContainer.tabContentPane.objectAt(0).rosterLeftPane.rosterMembers.container;
					this.server.internalServerError = true;
					const dangerFlash = spyFlashMessage('danger');
					await renderRosterDetailsTab();

					await clickTrigger(
						primaryRosterMemberContainer.agentDropdown.scope
					);
					await primaryRosterMemberContainer.agentList.objectAt(0)
						.click();
					await primaryRosterMemberContainer.addBtn.click();
					await shift.invalidPhoneBanner.link.click();

					await INVALID_AGENT_CONTACT_MODAL.agentList
						.objectAt(0)
						.phoneNumberContainer.objectAt(0)
						.openCountryCodeDropdown();

					await INVALID_AGENT_CONTACT_MODAL.agentList
						.objectAt(0)
						.phoneNumberContainer.objectAt(0)
						.selectCountryCode();

					await INVALID_AGENT_CONTACT_MODAL.agentList
						.objectAt(0)
						.phoneNumberContainer.objectAt(0)
						.fillPhoneNumber('3232323232');

					await INVALID_AGENT_CONTACT_MODAL.actions.save();

					assert.ok(
						dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong'))
					);
				});
			}
		);
	}
);
