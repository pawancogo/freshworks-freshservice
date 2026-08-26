import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { create } from 'ember-cli-page-object';
import { setProperties, set } from '@ember/object';
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import { t } from 'ember-intl/test-support';
import { setupMirage } from 'ember-cli-mirage/test-support';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import workspace from "freshservice/utils/workspace";
import { setupLibPhoneNumber } from 'freshservice/tests/lib/test-helpers/setup-libphonenumber';

import SHIFT_LIST from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/shift-list';
import INVALID_AGENT_CONTACT_MODAL from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/update-agent-phone';
import { getScheduleData } from 'freshservice/tests/integration/helpers/oncall-schedule/schedule';

const shiftList = create(SHIFT_LIST);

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
			override_shifts: [1]
		}
	}
};
const TEST_ACCOUNT = {
	features: ['oncall_scheduling'],
	isMultiWorkspaceMode: true,
};

async function renderComponent() {
	await render(
		hbs`<Admin::Itom::OncallSchedules::ShiftList @getSchedule = {{this.getSchedule}} @schedule = {{this.schedule}} @isTabActive={{true}} />`
	);
}

module(
	'Integration | Component | admin/itom/oncall-schedules/shift-list',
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
					},
					ep: {
						shift_banner:
							'Explore <a {attrs}>Escalation policies</a> to edit the default escalation rules and policies.',
					},
				},
			},
		});
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupLibPhoneNumber(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			await this.store.findAll('workspace');
			set(this, 'sinon', getSinonContext());
			this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/30');
			stubCurrentUser(TEST_USER);
			this.oncallScheduleService = this.owner.lookup('service:oncall-schedule');
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.sinon.restore();
		});

		test('it should render shift lists', async function (assert) {
			stubCurrentAccount(TEST_ACCOUNT);
			const schedule = await getScheduleData.call(this, true);
			setProperties(this, {
				getSchedule: this.sinon.spy(),
				schedule,
			});

			await renderComponent();

			assert.true(
				shiftList.createShiftLink.isVisible,
				'Create shift link is visible'
			);
			assert.true(
				shiftList.createShiftLink.disabled,
				'Create shift link is disabled'
			);
			assert.equal(
				shiftList.shiftSection.objectAt(0).header.name,
				schedule.shifts.objectAt(0).name,
				'Shift name is rendered'
			);
			assert.equal(
				shiftList.shiftSection.objectAt(0).invalidPhoneBanner.msg,
				'Some agents have an invalid phone number configured in their profiles. Click here to review and update them.',
				'Invalid phone banner is rendered'
			);
			assert.true(
				shiftList.shiftSection.objectAt(0).timeline.prevBtn.isVisible,
				'Shift timeline previous button is visible'
			);
			assert.true(
				shiftList.shiftSection.objectAt(0).timeline.nextBtn.isVisible,
				'Shift timeline next button is visible'
			);
			assert.true(
				shiftList.shiftSection.objectAt(0).actions.isVisible,
				'Shift actions dropdown is visible'
			);

			await clickTrigger(
				shiftList.shiftSection.objectAt(0).actions.dropdown.scope
			);

			assert.true(
				shiftList.shiftSection.objectAt(0).actions.editBtn.isVisible,
				'Edit button is visible'
			);
			assert.true(
				shiftList.shiftSection.objectAt(0).actions.cloneBtn.isVisible,
				'Clone button is visible'
			);
			assert.true(
				shiftList.shiftSection.objectAt(0).actions.deleteBtn.isVisible,
				'Delete button is visible'
			);
		});

		test('it should show empty state when no shift is present', async function (assert) {
			stubCurrentAccount(TEST_ACCOUNT);
			const schedule = await getScheduleData.call(this);
			setProperties(this, {
				getSchedule: this.sinon.spy(),
				schedule,
			});

			await renderComponent();

			assert.true(shiftList.emptyState.isVisible, 'No shifts are present');
			assert.true(
				shiftList.emptyState.createShiftLink.isVisible,
				'Create shift link is visible'
			);
			assert.equal(
				shiftList.emptyState.msg.text,
				t('fs.oncall_schedule.shift.create_shift_info'),
				'Empty message rendered'
			);
		});

		test('Next week shift events button works', async function (assert) {
			stubCurrentAccount(TEST_ACCOUNT);
			const getInvalidShiftAgentsSpy = this.sinon.spy(
				this.oncallScheduleService,
				'getInvalidShiftAgents'
			);

			const schedule = await getScheduleData.call(this, true);
			setProperties(this, {
				getSchedule: this.sinon.spy(),
				schedule,
			});

			await renderComponent();

			await shiftList.shiftSection.objectAt(0).timeline.nextBtn.click();

			assert.true(
				getInvalidShiftAgentsSpy.called,
				'Agents with invalid phone numbers in the shift events called'
			);
		});

		test('it should delete shift successfully', async function (assert) {
			stubCurrentAccount(TEST_ACCOUNT);
			let successToastrSpy = spyFlashMessage('success');
			const schedule = await getScheduleData.call(this, true);
			setProperties(this, {
				getSchedule: { perform: this.sinon.spy() },
				schedule,
			});

			await renderComponent();

			await clickTrigger(
				shiftList.shiftSection.objectAt(0).actions.dropdown.scope
			);

			await shiftList.shiftSection.objectAt(0).actions.deleteBtn.click();

			assert.true(
				shiftList.deleteConfirmation.isVisible,
				'Delete shift modal is present'
			);

			await shiftList.deleteConfirmation.submit.click();

			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.oncall_schedule.shift.success_shift_delete')
				),
				'Shift is deleted successfully'
			);
			assert.true(this.getSchedule.perform.called, 'Get schedule is called');
		});

		test('it should override shift event', async function (assert) {
			stubCurrentAccount(TEST_ACCOUNT);
			let successToastrSpy = spyFlashMessage('success');
			const schedule = await getScheduleData.call(this, true);
			setProperties(this, {
				getSchedule: this.sinon.spy(),
				schedule,
			});

			await renderComponent();

			await shiftList.shiftSection
				.objectAt(0)
				.timeline.shiftEvent.objectAt(0)
				.btn.click();

			await shiftList.shiftSection
				.objectAt(0)
				.timeline.provideCoverageBtn.click();

			await shiftList.shiftSection.objectAt(0).timeline.saveOverrideBtn.click();

			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.oncall_schedule.shift.success_shift_update')
				)
			);

			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.oncall_schedule.shift.success_shift_update')
				)
			);
		});

		test('it should show error message on override failure', async function (assert) {
			this.server.internalServerError = true;
			stubCurrentAccount(TEST_ACCOUNT);
			const dangerFlash = spyFlashMessage('danger');
			const schedule = await getScheduleData.call(this, true);
			setProperties(this, {
				getSchedule: this.sinon.spy(),
				schedule,
			});

			await renderComponent();

			await shiftList.shiftSection
				.objectAt(0)
				.timeline.shiftEvent.objectAt(0)
				.btn.click();

			await shiftList.shiftSection
				.objectAt(0)
				.timeline.provideCoverageBtn.click();

			await shiftList.shiftSection.objectAt(0).timeline.saveOverrideBtn.click();

			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong'))
			);
		});

		test('it should show EP banner', async function (assert) {
			stubCurrentAccount(TEST_ACCOUNT);
			this.oncallScheduleService.showEPBanner = true;
			const schedule = await getScheduleData.call(this, true);
			setProperties(this, {
				getSchedule: this.sinon.spy(),
				schedule,
			});

			await renderComponent();

			assert.true(shiftList.epBanner.isVisible, 'EP banner is present');
		});

		module(
			'Update Agent phone number',
			function (hooks) {
				hooks.beforeEach(async function () {
					stubCurrentAccount(TEST_ACCOUNT);
					const schedule = await getScheduleData.call(this, true);
					setProperties(this, {
						getSchedule: this.sinon.spy(),
						schedule,
					});
				});

				hooks.after(function () {
					this.sinon.restore();
				})

				test('it should open invalid phone number side modal', async function (assert) {
					await renderComponent();

					await shiftList.shiftSection
						.objectAt(0)
						.invalidPhoneBanner.link.click();

					assert.true(
						INVALID_AGENT_CONTACT_MODAL.exists,
						'Invalid phone number modal is visible'
					);
				});

				test('it should save agent phone number', async function (assert) {
					const updateContactInfo = this.sinon.spy(
						this.oncallScheduleService,
						'updateContactInfo'
					);
					await renderComponent();

					await shiftList.shiftSection
						.objectAt(0)
						.invalidPhoneBanner.link.click();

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

					assert.false(
						INVALID_AGENT_CONTACT_MODAL.exists,
						'Invalid phone number modal is closed'
					);
					assert.true(
						updateContactInfo.called,
						'Update contact info was called'
					);
				});

				test('it should throw server error for phone number save', async function (assert) {
					this.server.internalServerError = true;
					const dangerFlash = spyFlashMessage('danger');

					await renderComponent();

					await shiftList.shiftSection
						.objectAt(0)
						.invalidPhoneBanner.link.click();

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
						dangerFlash.calledWith(
							this.intl.t('fs.errors.something_went_wrong')
						)
					);
				});

				test('it should fail to update on phone number save', async function (assert) {
					this.server.message = true;
					const dangerFlash = spyFlashMessage('danger');
					await renderComponent();

					await shiftList.shiftSection
						.objectAt(0)
						.invalidPhoneBanner.link.click();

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

					assert.ok(dangerFlash.calledWith('Update failed'));
				});
			}
		);
	}
);
