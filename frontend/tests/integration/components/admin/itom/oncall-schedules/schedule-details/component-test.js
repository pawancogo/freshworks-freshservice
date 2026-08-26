import { module, test, skip } from 'qunit';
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
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { wsAccountSetup } from 'freshservice/mirage/helpers/workspace';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import workspace from "freshservice/utils/workspace";

import { getScheduleData } from 'freshservice/tests/integration/helpers/oncall-schedule/schedule';
import SCHEDULE_DETAILS from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/schedule-details';

const scheduleDetails = create(SCHEDULE_DETAILS);

const TEST_USER = {
	privileges: ['manage_schedules'],
	userData: {
		privileged_workspaces: {
			manage_schedules: [1],
		}
	}
};
const TEST_ACCOUNT = {
	features: ['oncall_scheduling'],
	currentWorkspaceId: 30,
	isMultiWorkspaceMode: true,
	isCurrentWsIncidentEnabled() {
		return false;
	},
};

async function renderComponent() {
	await render(
		hbs`<Admin::Itom::OncallSchedules::ScheduleDetails @model={{this.model}} />`
	);
}

module(
	'Integration | Component | admin/itom/oncall-schedules/schedule-details',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		function stubAccount() {
			const TEST_ACCOUNT = wsAccountSetup(this.server, this.store);
			stubCurrentAccount({
				...TEST_ACCOUNT,
				getWorkspaceNameById(id) {
					const workspace = this.workspaces.find(
						(workspace) => workspace.id === id
					);
					return workspace?.name;
				},
				isCurrentWsIncidentEnabled() {
					return false;
				},
				currentWorkspaceId: 30,
				isMultiWorkspaceMode: true,
			});
		}

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			await this.store.findAll('workspace');
			this.router = this.owner.lookup('service:router');
			// eslint-disable-next-line ember/no-private-routing-service
			let router = this.owner.lookup('router:main');
			router.currentRoute = {
				metadata: {
					activeTab: 'shifts-list',
				},
			};
			router.setupRouter();

			set(this, 'sinon', getSinonContext());
			this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/30');
			stubCurrentAccount(TEST_ACCOUNT);
			stubCurrentUser(TEST_USER);

			const schedule = await getScheduleData.call(this, true);

			setProperties(this, {
				model: schedule,
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.owner.destroy('service:router');
			this.sinon.restore();
		});

		test('it should render schedule details', async function (assert) {
			stubAccount.call(this);

			await renderComponent();

			assert.equal(
				scheduleDetails.header.name,
				this.model.name,
				'Schedule name is present'
			);

			assert.equal(
				scheduleDetails.header.group,
				this.model.agentGroupName,
				'Group name is present'
			);

			assert.equal(
				scheduleDetails.incidentAlert,
				t('fs.oncall_schedule.incident_alert_banner', {
					attrs: `class="channel-link" target="_blank" rel="noopener noreferrer" href=/ws/30admin/templates/form_fields`,
				}),
				'Incident alert banner is visible'
			);

			assert.equal(
				scheduleDetails.description,
				this.model.description,
				'Schedule description is present'
			);

			assert.true(
				scheduleDetails.header.calendarLink.isVisible,
				'Oncall calendar link is visible'
			);
			assert.true(
				scheduleDetails.header.actions.isVisible,
				'Schedule actions dropdown is visible'
			);
			assert.true(
				scheduleDetails.tabs.escalationPolicy.isVisible,
				'EP tab is visible'
			);
		});

		test('it should show the schedule actions on opening dropdown', async function (assert) {
			await renderComponent();

			await clickTrigger(scheduleDetails.header.actions.dropdown.scope);

			assert.true(
				scheduleDetails.header.actions.editBtn.isVisible,
				'Schedule edit button is present'
			);

			assert.true(
				scheduleDetails.header.actions.deleteBtn.isVisible,
				'Schedule delete button is present'
			);
		});

		test('it should show delete schedule modal', async function (assert) {
			await renderComponent();
			await clickTrigger(scheduleDetails.header.actions.dropdown.scope);
			await scheduleDetails.header.actions.deleteBtn.click();

			assert.true(
				scheduleDetails.shiftList.deleteConfirmation.isVisible,
				'Schedule delete modal is visible'
			);

			assert.equal(
				scheduleDetails.deleteScheduleText1,
				t('fs.oncall_schedule.schedule.delete_schedule'),
				'Delete schedule text 1 is visible'
			);
			assert.equal(
				scheduleDetails.deleteScheduleText2,
				t('fs.oncall_schedule.schedule.confirm_delete_schedule'),
				'Delete schedule text 2 is visible'
			);
			assert.equal(
				scheduleDetails.deleteScheduleText3,
				t('fs.oncall_schedule.schedule.notify_delete_schedule'),
				'Delete schedule text 3 is visible'
			);
		});

		test('edit schedule should work', async function (assert) {
			stubAccount.call(this);

			await renderComponent();

			await clickTrigger(scheduleDetails.header.actions.dropdown.scope);
			await scheduleDetails.header.actions.editBtn.click();

			assert.equal(scheduleDetails.scheduleForm.form.input.value, this.model.name, 'Schedule name is rendered');

			await scheduleDetails.scheduleForm.form.input.fillIn('Schedule updated');
			await scheduleDetails.scheduleForm.saveBtn.click();

			assert.equal(
				scheduleDetails.header.name,
				'Schedule updated',
				'Schedule name is updated'
			);
			assert.equal(
				this.model.name,
				'Schedule updated',
				'Schedule model is updated'
			);
		});

		test('it should delete the schedule', async function (assert) {
			this.sinon.stub(this.router, 'transitionTo');
			await renderComponent();

			await clickTrigger(scheduleDetails.header.actions.dropdown.scope);
			await scheduleDetails.header.actions.deleteBtn.click();
			await scheduleDetails.shiftList.deleteConfirmation.submit.click();

			assert.ok(
				this.router.transitionTo.calledWithMatch(
					'admin.itom.oncall-schedules.index'
				),
				'Redirected to schedule list page'
			);
		});

		test('it should throw error on delete schedule', async function (assert) {
			this.server.internalServerError = true;
			let dangerToastrSpy = spyFlashMessage('danger');
			await renderComponent();

			await clickTrigger(scheduleDetails.header.actions.dropdown.scope);
			await scheduleDetails.header.actions.deleteBtn.click();
			await scheduleDetails.shiftList.deleteConfirmation.submit.click();

			assert.ok(
				dangerToastrSpy.calledWith(
					this.intl.t('fs.oncall_schedule.schedule.schedule_delete_failure')
				)
			);
		});

		test('it should close schedule delete modal on click of cancel', async function (assert) {
			await renderComponent();

			await clickTrigger(scheduleDetails.header.actions.dropdown.scope);
			await scheduleDetails.header.actions.deleteBtn.click();
			await scheduleDetails.shiftList.deleteConfirmation.cancel.click();

			assert.false(
				scheduleDetails.shiftList.deleteConfirmation.isVisible,
				'Schedule delete modal is not visible'
			);
		});

		test('it should close edit schedule modal on click of cancel', async function (assert) {
			await renderComponent();

			await clickTrigger(scheduleDetails.header.actions.dropdown.scope);
			await scheduleDetails.header.actions.editBtn.click();

			assert.true(
				scheduleDetails.scheduleForm.form.isVisible,
				'Schedule edit modal is visible'
			);

			await scheduleDetails.scheduleForm.cancelBtn.click();

			assert.false(
				scheduleDetails.scheduleForm.form.isVisible,
				'Schedule edit modal is not visible'
			);
		});

		skip('it should change tab', async function (assert) {
			await renderComponent();

			assert.true(scheduleDetails.tabs.isShiftTabActive, 'Shift tab is active');
			assert.false(scheduleDetails.tabs.isEpTabActive, 'EP tab is not active');

			await scheduleDetails.tabs.escalationPolicy.click();

			assert.false(
				scheduleDetails.tabs.isShiftTabActive,
				'Shift tab is not active'
			);
			assert.true(scheduleDetails.tabs.isEpTabActive, 'EP tab is active');
		});
	}
);
