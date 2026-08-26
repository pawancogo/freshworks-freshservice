import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import JOURNEY_TASK_FORMS from "freshservice/mirage/fixtures/journey-task-forms";
import FormEntity from 'freshservice/tests/pages/components/module-journey/activity-details/form-entity';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { JOURNEY_ENTITY_STATUS_MAP, JOURNEY_REQUEST_ACTIVITY_PERMISSION_MAP, JOURNEY_REQUEST_PRIVILEGES } from 'freshservice/constants/module-journeys';

const customFieldPrefix = 'data.formData.customFields.';
const toArray = function () {
	return this;
}

module('Integration | Component | module-journeys/request-details/activity-details/form-entity', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('journey-task-forms');
		this.journeyRequestService = this.owner.lookup('service:journey-request');
		this.journeyRequestService.initializePrivileges([JOURNEY_REQUEST_PRIVILEGES.EDIT]);

		this.meta = {
			"permissions": [JOURNEY_REQUEST_ACTIVITY_PERMISSION_MAP.can_update]
		};
		this.taskFormConfig = JOURNEY_TASK_FORMS[0].fields[0];
		Array.prototype.toArray = toArray;
	});

	hooks.afterEach(async function () {
		await this.store.unloadAll();
		this.owner.destroy('service:store');
	});

	async function renderComponent({ _this, journeyRequestOptions, activityOptions }) {
		const journeyRequest = _this.server.create('journey-request', journeyRequestOptions);
		_this.journeyRequest = await _this.store.findRecord('journey-request', journeyRequest.id);

		const activityJson = _this.server.create('journey-request-activity', 'withFormTaskData', activityOptions);
		_this.store.pushPayload({ 'journey-request-activity': activityJson });
		_this.activity = _this.store.peekRecord('journey-request-activity', activityJson.id);

		await render(hbs`
			<ModuleJourneys::RequestDetails::ActivityDetails::FormEntity
				@journeyRequest   = {{this.journeyRequest}}
        @activity         = {{this.activity}}
        @meta             = {{this.meta}}
				@taskFormConfig   = {{this.taskFormConfig}}
      />
    `);
	}

	test("It should not show update form button if user doesn't have access", async function (assert) {
		this.meta = {
			can_update: false
		};
		await renderComponent({
			_this: this,
			journeyRequestOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			activityOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress }
		});

		assert.notOk(FormEntity.isUpdateFormBtnVisible, "Update form button is not present if user doesn't have access");
	});

	test("It should show update form button if user has access", async function (assert) {
		await renderComponent({
			_this: this,
			journeyRequestOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			activityOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress }
		});

		assert.ok(FormEntity.isUpdateFormBtnVisible, "Update form button is present if user has access");
	});

	test("It should not show update form button if journey request has failed", async function (assert) {
		await renderComponent({
			_this: this,
			journeyRequestOptions: { status: JOURNEY_ENTITY_STATUS_MAP.failed },
			activityOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress, is_mandatory: false }
		});

		assert.notOk(FormEntity.isUpdateFormBtnVisible, "Update form button is not present if journey request has failed");
	});

	test("It should show update form button if journey request has completed but optional form task is pending", async function (assert) {
		await renderComponent({
			_this: this,
			journeyRequestOptions: { status: JOURNEY_ENTITY_STATUS_MAP.completed },
			activityOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress, is_mandatory: false }
		});

		assert.ok(FormEntity.isUpdateFormBtnVisible, "Update form button is present if journey request has completed but optional form task is pending");
	});

	test("It should not show update form button if journey request has completed and optional form task is completed", async function (assert) {
		await renderComponent({
			_this: this,
			journeyRequestOptions: { status: JOURNEY_ENTITY_STATUS_MAP.completed },
			activityOptions: { status: JOURNEY_ENTITY_STATUS_MAP.completed, is_mandatory: false }
		});

		assert.notOk(FormEntity.isUpdateFormBtnVisible, "Update form button is not present if journey request has completed and optional form task is completed");
	});

	test('it should render all the basic custom fields', async function (assert) {
		assert.expect(16);

		await renderComponent({
			_this: this,
			journeyRequestOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			activityOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress }
		});

		assert.equal(FormEntity.formHeading, `#${this.activity.data.humanDisplayId}`, 'Form heading is as expected');
		assert.ok(FormEntity.isSectionFieldVisible, 'Section field is visible');
		assert.ok(FormEntity.isTextFieldVisible, 'Text field is visible');
		assert.ok(FormEntity.isParagraphFieldVisible, 'Paragraph field is visible');
		assert.ok(FormEntity.isCheckboxFieldVisible, 'Checkbox field is visible');
		assert.ok(FormEntity.isNumberFieldVisible, 'Number field is visible');
		assert.ok(FormEntity.isDecimalFieldVisible, 'Decimal field is visible');
		assert.ok(FormEntity.isDropdownFieldVisible, 'Dropdown field is visible');
		assert.ok(FormEntity.isDateFieldVisible, 'Date field is visible');
		assert.ok(FormEntity.isDependentFieldVisible, 'Dependent field is visible');
		assert.ok(FormEntity.isUrlFieldVisible, 'URL field is visible');
		assert.ok(FormEntity.isAttachmentFieldVisible, 'Attachment field is visible');
		assert.ok(FormEntity.isDynamicSectionFieldVisible, 'Dynamic Section field is visible');
		assert.ok(FormEntity.isEmailFieldVisible, 'Email field is visible');
		assert.ok(FormEntity.isLocationLookupFieldVisible, 'Location lookup field is visible');
		assert.ok(FormEntity.isCustomObjectLookupFieldVisible, 'Custom object lookup field is visible');
	});

	test('it should validate mandatory fields', async function (assert) {
		assert.expect(3);

		await renderComponent({
			_this: this,
			journeyRequestOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			activityOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress }
		});
		await FormEntity.fillNumberField('');
		await FormEntity.clearDropdownField();
		await FormEntity.clickUpdateBtn();

		const textField = FormEntity.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_single_line_text`);
		assert.equal(textField.errorMessage, "This field can't be blank", 'Mandatory error is present for text field');

		const numberField = FormEntity.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_number`);
		assert.equal(numberField.errorMessage, "This field can't be blank", 'Mandatory error is present for number field');

		const dropdownField = FormEntity.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_dropdown_with_custom_choices`);
		assert.equal(dropdownField.errorMessage, "This field can't be blank", 'Mandatory error is present for dropdown field');

	});

	test('it should throw field format errors', async function (assert) {
		assert.expect(6);

		await renderComponent({
			_this: this,
			journeyRequestOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			activityOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress }
		});
		await FormEntity.fillNumberField('123test');
		await FormEntity.clickUpdateBtn();

		const numberField = FormEntity.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_number`);
		assert.equal(numberField.errorMessage, "This field is invalid", 'Number format error is present for text field');

		await FormEntity.fillUrlField('123test');
		const urlField = FormEntity.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_url`);
		assert.equal(urlField.errorMessage, "This field must be a valid url", 'URL format error is present for URL field');

		await FormEntity.fillDecimalField('123test');
		const decimalField = FormEntity.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_decimal`);
		assert.equal(decimalField.errorMessage, "This field is invalid", 'Decimal format error is present for decimal field');

		await FormEntity.fillEmailField('123test');
		const emailField = FormEntity.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_email`);
		assert.equal(emailField.errorMessage, `${this.intl.t('fs.validation.invalid_email')}`, 'Email format error is present for email field');
		const file = [Array(1024)];
		await FormEntity.addAttachment({
		  files: [new File(file, 'file1.jpg', {
		    type: 'image/png'
		  })]
		});
		await settled();
		// check file count error
		assert.ok(FormEntity.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_attachment`).errorMessage.includes(this.intl.t('fs.validation.attachment_validation.count', { max_file_count: '2' })), 'File count error is present for attachment field');

		await FormEntity.attachments.objectAt(2).deleteAttachment();
		await settled();
		await FormEntity.attachments.objectAt(1).deleteAttachment();
		await settled();
		const fileContent = [Array(1024 * 1024)];
		await FormEntity.addAttachment({
			files: [new File(fileContent, 'file1.jpg', {
				type: 'image/png'
			})]
		});
		await settled();

		// check file format error
		assert.ok(FormEntity.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_attachment`).errorMessage.includes(this.intl.t('fs.validation.attachment_validation.invalid_format_error', { supported_formats: 'PDF, PNG' })), 'File format error is present for attachment field');


	});

	test('it should render the dynamic childs fields based on selected choice (dynamic section)', async function (assert) {
		assert.expect(5);

		await renderComponent({
			_this: this,
			journeyRequestOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			activityOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress }
		});

		assert.ok(FormEntity.isDynamicSectionFieldVisible, 'Dynamic section parent dropdown is visible');
		assert.ok(FormEntity.isNestedDynamicCheckboxFieldVisible, 'Nested child checkbox field is visible');
		assert.ok(FormEntity.isNestedDynamicTextFieldVisible, 'Nested child text field is visible');

		await FormFields.selectSingle(`${customFieldPrefix}cf_dd_with_dynamic_section`, 1);
		assert.notOk(FormEntity.isNestedDynamicCheckboxFieldVisible, 'Nested child checkbox field is hidden');
		assert.notOk(FormEntity.isNestedDynamicTextFieldVisible, 'Nested child text field is hidden');

	});

	test('it should update all basic field values', async function (assert) {
		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment('2025-01-29T00:00:00+05:30').format('YYYY-MM-DD');

		const successFlashSpy = spyFlashMessage('success');
		await renderComponent({
			_this: this,
			journeyRequestOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			activityOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress }
		});

		await FormEntity.fillTextField('Updated single line text field');
		await FormEntity.fillSecondColTextField('Updated single line text field in second column');
		await FormEntity.fillNumberField('123456');
		await FormEntity.fillDecimalField('123456.11');
		await FormEntity.fillUrlField('https://confluence.freshworks.com/');
		await FormFields.calendarSelectSingleDate(`${customFieldPrefix}cf_date_with_time`, nextDay);
		await FormFields.selectSingle(`${customFieldPrefix}cf_dropdown_with_custom_choices`, 1);
		await FormFields.autocompleteSelectMultipleWithoutSearch(`${customFieldPrefix}data_source_dropdown_location`, 0);

		await FormEntity.clickUpdateBtn();
		assert.ok(successFlashSpy.calledOnce, 'Activity form update success toaster message is displayed');
	});

	test('it should display error toaster if activity update API throws 5XX error', async function (assert) {
		const errorFlashSpy = spyFlashMessage('danger');
		await renderComponent({
			_this: this,
			journeyRequestOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			activityOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress }
		});

		await FormEntity.fillTextField('Updated single line text field');
		await FormEntity.fillSecondColTextField('Updated single line text field in second column');

		this.server.put('/api/_/employee_journeys/tasks/:id', {}, 500);

		await FormEntity.clickUpdateBtn();
		assert.ok(errorFlashSpy.calledOnce, 'Activity update error toaster message is displayed');
	});

	test('it should scroll and focus on first errored out field on form update', async function (assert) {
		await renderComponent({
			_this: this,
			journeyRequestOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			activityOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress }
		});
		await FormEntity.fillSecondColTextField('Updated single line text field in second column');
		await FormEntity.clickUpdateBtn();

		assert.equal(document.activeElement.getAttribute('name'), `journey-request-activity[${customFieldPrefix}cf_single_line_text]`, 'Focus should move to the first invalid field');
	});

	test('it should display error toaster if fetch form data API throws 5XX error', async function (assert) {
		const errorFlashSpy = spyFlashMessage('danger');
		this.server.get('/api/_/employee_journeys/tasks/:id', {}, 500);

		await renderComponent({
			_this: this,
			journeyRequestOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			activityOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress }
		});
		assert.ok(errorFlashSpy.calledOnce, 'Activity update error toaster message is displayed');
	});

	test('it should render the task form with no values', async function (assert) {
		this.server.get('/api/_/employee_journeys/tasks/:id', (_, request) => {
			const task = this.server.create('journey-task');
			task.custom_fields = null;
			return new Response(200, {}, {
				it_task: {
					id: request.params.id,
					...task,
				}
			});
		});

		await renderComponent({
			_this: this,
			journeyRequestOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			activityOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress }
		});
		assert.ok(FormEntity.isTextFieldVisible, 'Text field is visible');
	});

	test('it should disable update button when attachment upload is in progress', async function (assert) {
		assert.expect(3);

		await renderComponent({
			_this: this,
			journeyRequestOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			activityOptions: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress }
		});

		await FormEntity.fillTextField('Some text to enable button logic');
		assert.notOk(FormEntity.isUpdateFormBtnDisabled, 'Update form button is initially enabled when form data is changed');

		this.activity.inProgressAttachmentCount = 1;
		await settled();
		assert.ok(FormEntity.isUpdateFormBtnDisabled, 'Update form button is disabled when file upload is in progress');

		this.activity.inProgressAttachmentCount = 0;
		await settled();
		assert.notOk(FormEntity.isUpdateFormBtnDisabled, 'Update form button is enabled when file upload is completed');
	});
});
