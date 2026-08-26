import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { htmlSafe } from '@ember/template';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import TaskEntity from 'freshservice/tests/pages/components/module-journey/activity-details/task-entity';
import { JOURNEY_ENTITY_STATUS_MAP, JOURNEY_REQUEST_PRIVILEGES } from 'freshservice/constants/module-journeys';
import { unescapeAndSanitize } from 'freshservice/helpers/unescape-and-sanitize';
import { SANITIZE_OPTIONS } from 'freshservice/constants/portal-designer';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

module('Integration | Component | module-journeys/request-details/activity-details/task-entity', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.journeyRequestService = this.owner.lookup('service:journey-request');
		this.journeyRequestService.initializePrivileges([JOURNEY_REQUEST_PRIVILEGES.EDIT]);
	});

	hooks.afterEach(async function () {
		await this.store.unloadAll();
		this.owner.destroy('service:store');
	});

	async function renderComponent({ _this, traits, options = {}, taskStatus = 1 }) {
		const activityJson = _this.server.create('journey-request-activity', ...traits, options);
		activityJson.data.status = taskStatus;
		_this.store.pushPayload({ 'journey-request-activity': activityJson });
		_this.activity = _this.store.peekRecord('journey-request-activity', activityJson.id);

		await render(hbs`
			<ModuleJourneys::RequestDetails::ActivityDetails::TaskEntity
        @journeyRequestId = "1"
				@activity				  = {{this.activity}}
			/>`);
	}

	test('it renders the task entity with title and description', async function (assert) {
		assert.expect(7);

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
			}
		});

		assert.equal(TaskEntity.taskHeading, `#${this.activity.data.humanDisplayId}`, 'Task heading is as expected');

		assert.ok(TaskEntity.isTaskTitleLabelVisible, 'Task title label is visible');

		assert.equal(TaskEntity.taskTitleValue, this.activity.data.title, 'Task title is correct');

		assert.ok(TaskEntity.isTaskDescriptionLabelVisible, 'Task description label is present');

		assert.equal(TaskEntity.taskDescriptionValue.content, htmlSafe(unescapeAndSanitize([this.activity.data.description, SANITIZE_OPTIONS])), 'Task description is sanitized and rendered as HTML');

		assert.ok(TaskEntity.isMarkCompleteBtnVisible, 'Mark Complete button is visible if the user has edit JR privilege');

		assert.notOk(TaskEntity.isMarkCompleteBtnDisabled, 'Mark Complete button is not disabled if the task is in progress');

	});

	test("it should not display mark as complete button if user doesn't have edit journey request privilege", async function (assert) {
		this.journeyRequestService.initializePrivileges([]);
		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
			}
		});

		assert.notOk(TaskEntity.isMarkCompleteBtnVisible, 'Mark Complete button should not be visible if the user does not have edit JR privilege');
	});

	test('it should hide mark as complete button if user has edit journey request privilege but task is completed', async function (assert) {
		assert.expect(1);
		
		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.completed,
			},
			taskStatus: 3
		});

		assert.notOk(TaskEntity.isMarkCompleteBtnVisible, 'Mark Complete button is hidden if the user has edit JR privilege but task is completed');
	});

	test('it should be able to mark the task as complete', async function (assert) {
		const successFlashSpy = spyFlashMessage('success');
		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
			}
		});

		await TaskEntity.clickMarkCompleteBtn();
		assert.ok(successFlashSpy.calledOnce, 'Task completion success toaster message is displayed');
	});

	test('it should display error toaster if journey request activity update API throws 5XX error', async function (assert) {
		const errorFlashSpy = spyFlashMessage('danger');

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
			}
		});

		this.server.put('/api/_/employee_journeys/tasks/:id', {}, 500);
		await TaskEntity.clickMarkCompleteBtn();

		assert.ok(errorFlashSpy.calledOnce, 'Task completion error toaster message is displayed');
	});
});
