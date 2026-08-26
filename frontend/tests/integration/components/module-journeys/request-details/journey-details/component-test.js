import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import JourneyDetails from 'freshservice/tests/pages/components/module-journey/journey-details';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { JOURNEY_ENTITY_STATUS_MAP, JOURNEY_REQUEST_PRIVILEGES } from 'freshservice/constants/module-journeys';

const defaultFieldPrefix = 'initiatorData.';
const customFieldPrefix = `${defaultFieldPrefix}customFields.`;

const toArray = function () {
  return this;
}

module('Integration | Component | module-journeys-details-show/journey-details/component', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);
  setupMirage(hooks);

  hooks.beforeEach(async function () {
    this.store = this.owner.lookup('service:store');
    this.journeyRequestService = this.owner.lookup('service:journey-request');
    this.journeyRequestService.initializePrivileges([JOURNEY_REQUEST_PRIVILEGES.EDIT]);

    this.server.loadFixtures('journeys');

    const journeyRequest = this.server.create('journey-request', {
      status: JOURNEY_ENTITY_STATUS_MAP.in_progress
    });
    this.journeyRequest = await this.store.findRecord('journey-request', journeyRequest.id);
    this.journeyRequestData = journeyRequest;
    this.meta = {
      can_update_initiator_form: true
    };
    Array.prototype.toArray = toArray;
  });

  hooks.afterEach(async function() {
		await this.store.unloadAll();

		this.owner.destroy('service:store');
	});

  async function renderComponent() {
    await render(hbs`
			  <ModuleJourneys::RequestDetails::JourneyDetails
        @isSidebarOpen          = {{this.showSidebar}}
        @journeyRequest         = {{this.journeyRequest}}
        @journeyRequestId       = {{this.journeyRequest.id}}
        @addInteractivityBeacon = {{true}}
        @isRequestLoading       = {{this.loadJourneyRequestDetails.isRunning}}
        @journeyRequestData     = {{this.journeyRequestData}}
        @meta                   = {{this.meta}}
		/>`);
  }

  test("It should not show update initiator form button if user doesn't have access", async function (assert) {
    this.meta = {
      can_update_initiator_form: false
    };
    await renderComponent();

    assert.notOk(JourneyDetails.isUpdateFormBtnVisible, "Update form button is not present if user doesn't have access");
  });

  test("It should show update initiator form button if user has access", async function (assert) {
    await renderComponent();

    assert.ok(JourneyDetails.isUpdateFormBtnVisible, "Update form button is present if user has access");
  });

  test('it should render all the basic custom fields', async function (assert) {
    await renderComponent();

    assert.ok(JourneyDetails.isSectionFieldVisible, 'Section field is visible');
    assert.ok(JourneyDetails.isTextFieldVisible, 'Text field is visible');
    assert.ok(JourneyDetails.isParagraphFieldVisible, 'Paragraph field is visible');
    assert.ok(JourneyDetails.isCheckboxFieldVisible, 'Checkbox field is visible');
    assert.ok(JourneyDetails.isNumberFieldVisible, 'Number field is visible');
    assert.ok(JourneyDetails.isDecimalFieldVisible, 'Decimal field is visible');
    assert.ok(JourneyDetails.isDropdownFieldVisible, 'Dropdown field is visible');
    assert.ok(JourneyDetails.isDateFieldVisible, 'Date field is visible');
    assert.ok(JourneyDetails.isDependentFieldVisible, 'Dependent field is visible');
    assert.ok(JourneyDetails.isUrlFieldVisible, 'URL field is visible');
    assert.ok(JourneyDetails.isAttachmentFieldVisible, 'Attachment field is visible');
    assert.ok(JourneyDetails.isDynamicSectionFieldVisible, 'Dynamic Section field is visible');
    assert.ok(JourneyDetails.isEmailFieldVisible, 'Email field is visible');
    assert.ok(JourneyDetails.isLocationLookupFieldVisible, 'Location lookup field is visible');
    assert.ok(JourneyDetails.isCustomObjectLookupFieldVisible, 'Custom object lookup field is visible');
  });

  test('it should render all the default fields', async function (assert) {
    await renderComponent();
    assert.ok(JourneyDetails.isRequestedForFieldVisible, 'Requested For default field is visible');
  });

  test('it should validate mandatory fields', async function (assert) {
    await renderComponent();
    await JourneyDetails.fillNumberField('');
    await JourneyDetails.clearDropdownField();
    await JourneyDetails.clickUpdateBtn();

    const textField = JourneyDetails.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_single_line_text`);
    assert.equal(textField.errorMessage, "This field can't be blank", 'Mandatory error is present for text field');

    const numberField = JourneyDetails.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_number`);
    assert.equal(numberField.errorMessage, "This field can't be blank", 'Mandatory error is present for number field');

    const dropdownField = JourneyDetails.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_dropdown_with_custom_choices`);
    assert.equal(dropdownField.errorMessage, "This field can't be blank", 'Mandatory error is present for dropdown field');

  });

  test('it should throw field format errors', async function (assert) {
    await renderComponent();
    await JourneyDetails.fillNumberField('123test');
    await JourneyDetails.clickUpdateBtn();

    const numberField = JourneyDetails.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_number`);
    assert.equal(numberField.errorMessage, "This field is invalid", 'Number format error is present for text field');

    await JourneyDetails.fillUrlField('123test');
    const urlField = JourneyDetails.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_url`);
    assert.equal(urlField.errorMessage, "This field must be a valid url", 'URL format error is present for URL field');

    await JourneyDetails.fillDecimalField('123test');
    const decimalField = JourneyDetails.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_decimal`);
    assert.equal(decimalField.errorMessage, "This field is invalid", 'Decimal format error is present for decimal field');

    await JourneyDetails.fillEmailField('123test');
    const emailField = JourneyDetails.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_email`);
    assert.equal(emailField.errorMessage, `${this.intl.t('fs.validation.invalid_email')}`, 'Email format error is present for email field');

    const file = [Array(1024)];
    await JourneyDetails.addAttachment({
      files: [new File(file, 'file1.jpg', {
        type: 'image/png'
      })]
    });
		await settled();

    // check file count error
    assert.ok(JourneyDetails.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_attachment`).errorMessage.includes(this.intl.t('fs.validation.attachment_validation.count', { max_file_count: '2' })), 'File count error is present for attachment field');

    await JourneyDetails.attachments.objectAt(2).deleteAttachment();
    await settled();
    await JourneyDetails.attachments.objectAt(1).deleteAttachment();
    await settled();

    const fileContent = [Array(1024 * 1024)];
    await JourneyDetails.addAttachment({
      files: [new File(fileContent, 'file1.jpg', {
        type: 'image/png'
      })]
    });
		await settled();

    
    // check file format error
    assert.ok(JourneyDetails.errorFields.toArray().find(field => field.errorFieldName === `${customFieldPrefix}cf_attachment`).errorMessage.includes(this.intl.t('fs.validation.attachment_validation.invalid_format_error', { supported_formats: 'PDF, PNG' })), 'File format error is present for attachment field');

    

  });

  test('it should render the dynamic childs fields based on selected choice (dynamic section)', async function (assert) {
    await renderComponent();

    assert.ok(JourneyDetails.isDynamicSectionFieldVisible, 'Dynamic section parent dropdown is visible');
    assert.ok(JourneyDetails.isNestedDynamicCheckboxFieldVisible, 'Nested child checkbox field is visible');
    assert.ok(JourneyDetails.isNestedDynamicTextFieldVisible, 'Nested child text field is visible');

    await FormFields.selectSingle(`${customFieldPrefix}cf_dd_with_dynamic_section`, 1);
    assert.notOk(JourneyDetails.isNestedDynamicCheckboxFieldVisible, 'Nested child checkbox field is hidden');
    assert.notOk(JourneyDetails.isNestedDynamicTextFieldVisible, 'Nested child text field is hidden');

  });

  test('it should update all basic field values', async function (assert) {
    const moment = this.owner.lookup('service:moment');
    const nextDay = moment.moment('2025-01-29T00:00:00+05:30').format('YYYY-MM-DD');

    const successFlashSpy = spyFlashMessage('success');
    await renderComponent();

    await JourneyDetails.fillTextField('Updated single line text field');
    await JourneyDetails.fillSecondColTextField('Updated single line text field in second column');
    await JourneyDetails.fillNumberField('123456');
    await JourneyDetails.fillDecimalField('123456.11');
    await JourneyDetails.fillUrlField('https://confluence.freshworks.com/');
    await FormFields.calendarSelectSingleDate(`${customFieldPrefix}cf_date_with_time`, nextDay);
    await FormFields.selectSingle(`${customFieldPrefix}cf_dropdown_with_custom_choices`, 1);
    await FormFields.autocompleteSelectMultipleWithoutSearch(`${customFieldPrefix}data_source_dropdown_location`, 0);
    await FormFields.autocompleteSelectMultiple(`${defaultFieldPrefix}requestFor`, 'support', 0);

    await JourneyDetails.clickUpdateBtn();
    assert.ok(successFlashSpy.calledOnce, 'Journey request update success toaster message is displayed');
  });

  test('it should display error toaster if journey request update API throws 5XX error', async function (assert) {
    const errorFlashSpy = spyFlashMessage('danger');
    await renderComponent();

    await JourneyDetails.fillTextField('Updated single line text field');
    await JourneyDetails.fillSecondColTextField('Updated single line text field in second column');

    this.server.patch('/api/_/journeys/requests/:id', {}, 500);

    await JourneyDetails.clickUpdateBtn();
    assert.ok(errorFlashSpy.calledOnce, 'Journey request update error toaster message is displayed');
  });

  test('it should display error toaster if journey fetch API throws 5XX error', async function (assert) {
    this.store.unloadAll('journey');
    this.server.get('/api/_/journeys/requests/config/:id/form', {}, 500);
    const errorFlashSpy = spyFlashMessage('danger');
    await renderComponent();
    assert.ok(errorFlashSpy.calledOnce, 'Journey fetch api error toaster message is displayed');
  });

  test('it should scroll and focus on first errored out field on form update', async function (assert) {
    await renderComponent();
    await JourneyDetails.fillSecondColTextField('Updated single line text field in second column');
    await JourneyDetails.clickUpdateBtn();

    assert.equal(document.activeElement.getAttribute('name'), `journey-request[${customFieldPrefix}cf_single_line_text]`, 'Focus should move to the first invalid field');
  });

  test('it should disable update button when attachment upload is in progress', async function (assert) {
		assert.expect(3);

		await renderComponent();

		await JourneyDetails.fillTextField('Some text to enable button logic');
		assert.notOk(JourneyDetails.isUpdateFormBtnDisabled, 'Update form button is initially enabled when form data is changed');

		this.journeyRequest.inProgressAttachmentCount = 1;
    await settled();
		assert.ok(JourneyDetails.isUpdateFormBtnDisabled, 'Update form button is disabled when file upload is in progress');

		this.journeyRequest.inProgressAttachmentCount = 0;
    await settled();
		assert.notOk(JourneyDetails.isUpdateFormBtnDisabled, 'Update form button is enabled when file upload is completed');
	});

});
