import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setProperties, set } from '@ember/object';
import { create } from 'ember-cli-page-object';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { selectChoose } from 'ember-power-select/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { wsAccountSetup } from 'freshservice/mirage/helpers/workspace';
import workspace from "freshservice/utils/workspace";
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { getScheduleData } from 'freshservice/tests/integration/helpers/oncall-schedule/schedule';
import SCHEDULE_FORM from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/schedule-form';

const scheduleForm = create(SCHEDULE_FORM);

async function renderComponent() {
	await render(hbs`
		<Admin::Itom::OncallSchedules::ScheduleForm
			@schedule = {{this.newSchedule}}
			@toggleModal={{this.createScheduleModalActive}}
			@onCancel ={{this.cancelModal}}
			@createMode = {{true}}
			@onSaveSuccess = {{this.onSaveSuccess}}
		/>
	`);
}

module(
	'Integration | Component | admin/itom/oncall-schedules/schedule-form',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			set(this, 'sinon', getSinonContext());
			this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/23');
			const TEST_ACCOUNT = wsAccountSetup(this.server, this.store);
			stubCurrentAccount({
				...TEST_ACCOUNT,
				getWorkspaceNameById(id) {
					const workspace = this.workspaces.find(
						(workspace) => workspace.id === id
					);
					return workspace?.name;
				},
				currentWorkspaceId: 23,
				isMultiWorkspaceMode: true,
			});

			let newSchedule = this.store.createRecord('schedule');

			setProperties(this, {
				createScheduleModalActive: true,
				cancelModal: this.sinon.spy(),
				onSaveSuccess: this.sinon.spy(),
				newSchedule,
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.sinon.restore();
		});

		test('it should render create schedule form', async function (assert) {
			await renderComponent();

			assert.true(
				scheduleForm.form.isVisible,
				'Schedule create form is visible'
			);
			assert.true(
				scheduleForm.form.input.isVisible,
				'Schedule name input is visible'
			);
			assert.true(
				scheduleForm.form.agentGroup.isVisible,
				'Agent dropdown is visible'
			);
			assert.true(
				scheduleForm.form.description.isVisible,
				'Schedule description field is visible'
			);
			assert.true(scheduleForm.saveBtn.isVisible, 'Save button is visible');
			assert.true(scheduleForm.cancelBtn.isVisible, 'Cancel button is visible');
		});

		test('editing a schedule works', async function (assert) {
			let successToastrSpy = spyFlashMessage('success');
			const schedule = await getScheduleData.call(this);

			setProperties(this, {
				newSchedule: schedule,
			});

			await renderComponent();
			
			assert.equal(scheduleForm.form.input.value, schedule.name, 'Schedule name is equal');
			assert.equal(scheduleForm.form.agentGroupValue, schedule.agentGroupName, 'Agent group name is equal');

			assert.equal(
				scheduleForm.form.agentGroup.disabled,
				'true',
				'Agent group is disabled'
			);

			await scheduleForm.form.input.fillIn('Schedule updated');
			await scheduleForm.saveBtn.click();

			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.oncall_schedule.schedule.success')
				)
			);
		});

		test('form validations works', async function (assert) {
			await renderComponent();

			await scheduleForm.saveBtn.click();

			assert.equal(scheduleForm.form.inputError, "This field can't be blank");
			assert.equal(
				scheduleForm.form.agentGroupError,
				"This field can't be blank"
			);
		});

		test('it should not select agent group which has ocs schedule id associated', async function (assert) {
			await renderComponent();

			await scheduleForm.form.input.fillIn('Schedule 1');
			await selectChoose(
				scheduleForm.form.agentGroup.scope,
				'Change Team'
			);

			await scheduleForm.saveBtn.click();

			assert.equal(
				scheduleForm.form.agentGroupError,
				"This field can't be blank"
			);
		});

		test('it should create a new schedule', async function (assert) {
			this.router = this.owner.lookup('service:router');
			this.sinon.stub(this.router, 'transitionTo');

			await renderComponent();

			await scheduleForm.form.input.fillIn('Schedule 1');
			await selectChoose(scheduleForm.form.agentGroup.scope, 'Database Team');
			await scheduleForm.form.description.fillIn('Schedule description');

			await scheduleForm.saveBtn.click();

			assert.ok(this.onSaveSuccess.called, 'Schedule is created');
		});

		test('it should call failure method on server error', async function (assert) {
			await renderComponent();
			let dangerFlashSpy = spyFlashMessage('danger');
			this.server.internalServerError = true;

			await scheduleForm.form.input.fillIn('Schedule 1');
			await selectChoose(scheduleForm.form.agentGroup.scope, 'Database Team');
			await scheduleForm.form.description.fillIn('Schedule description');

			await scheduleForm.saveBtn.click();

			assert.ok(
				await dangerFlashSpy.calledWithExactly(
					this.intl.t('fs.errors.something_went_wrong')
				)
			);
		});

		test('it should throw duplicate schedule error if schedule already exists with the name', async function (assert) {
			await renderComponent();
			let dangerFlashSpy = spyFlashMessage('danger');
			this.server.duplicateScheduleError = true;

			await scheduleForm.form.input.fillIn('Schedule 1');
			await selectChoose(scheduleForm.form.agentGroup.scope, 'Database Team');

			await scheduleForm.saveBtn.click();

			assert.ok(
				await dangerFlashSpy.calledWithExactly(
					this.intl.t('fs.oncall_schedule.schedule.name_already_taken')
				)
			);
		});

		test('Cancel button should work', async function (assert) {
			await renderComponent();

			await scheduleForm.cancelBtn.click();
			assert.ok(this.cancelModal.called, 'Cancel schedule is called');
		});
	}
);
