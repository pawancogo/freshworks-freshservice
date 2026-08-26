import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { camelize } from '@ember/string';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { LOCATION_LOOKUP_API } from 'freshservice/constants/common/form-field-configs/default';
import { FILE_SIZE_40_MB_LIMIT } from 'freshservice/constants/attachments';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import JOURNEYS from "freshservice/mirage/fixtures/journeys";
import LOCATIONS from "freshservice/mirage/fixtures/locations";
import { helpdeskDateFormats, helpdeskTimeFormats } from 'freshservice/constants/date-time';

const toArray = function () {
  return this;
}

module('Unit | Service | dynamic-form', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(async function () {
    stubCurrentAccount();
    stubCurrentUser();
    this.currentAccount = this.owner.lookup('service:current-account');
    this.currentUser = this.owner.lookup('service:current-user');
    this.dynamicFormService = this.owner.lookup('service:dynamic-form');
    this.store = this.owner.lookup('service:store');
    this.fetch = this.owner.lookup('service:fetch');

    Array.prototype.toArray = toArray;
    this.server.loadFixtures('journeys');
    this.store.pushPayload({ 'journeys': JOURNEYS });
    this.journey = await this.store.peekRecord('journey', 1);
    this.journeyRequest = this.store.createRecord('journey-request');

    const formKey = 'initiatorData';
    const customFieldPrefix = `${formKey}.customFields.`;
    const { fieldsSchema, model } = await this.dynamicFormService.getSchema({ form: this.journey.initiatorConfig.form, model: this.journeyRequest, formKey: formKey, module: 'journey' });
    this.fieldsSchema = fieldsSchema;
    this.model = model;
    this.defaultFieldPrefix = `${formKey}.`;
    this.customFieldPrefix = customFieldPrefix;
  });

  hooks.afterEach(async function () {
    this.store.unloadAll('journeys');
    this.store.unloadAll('journey-requests');
  });

  function getFieldByName(_this, sectionName, fieldName) {
    const fieldsSchema = sectionName ? _this.fieldsSchema.find(field => field.name == sectionName).fields : _this.fieldsSchema;
    return fieldsSchema.find(field => field.name == fieldName);
  }

  function getAttachmentFieldData(_this) {
    const fieldName = 'cf_attachment';
    const field = getFieldByName(_this, 'cf_section_new_hire_details', 'cf_attachment')
    const currentAttachments = _this.model.get(`${_this.customFieldPrefix}${fieldName}`);

    return { field, currentAttachments};
  }

  async function renderAttachmentInput() {
    await render(hbs`<div formserv-field-name='initiatorData.customFields.cf_attachment'><input id="attachment" type="file" /></div>`);
  }

  test('it sets the required field properties for attachment field', async function (assert) {
    const field = getFieldByName(this, 'cf_section_new_hire_details', 'cf_attachment');
    const sizeLimitInMB = FILE_SIZE_40_MB_LIMIT / (1024 * 1024);
    assert.ok(field.label.includes(`${this.intl.t('fs.form.attachfile.file_size_helptext', { size: sizeLimitInMB } )}`), 'Attachment label contains the size limit as expected');

    assert.ok(field.fieldOptions.svgImage.includes('svg'), 'Attachment field contains the svg for attach file');

    assert.equal(field.fieldOptions.filePreviewComponentPath, 'ui-components/uploaded-file-preview', 'Attachment field contains component path for uploaded file preview component');

    assert.equal(typeof field.fieldOptions.onFileUpload, 'function', 'File upload callback is present in attachment field schema');

    assert.equal(typeof field.fieldOptions.onRemove, 'function', 'File remove callback is present in attachment field schema');

    assert.equal(field.accept, '.pdf,.png', 'File input accept attribute value is as expected');

    assert.equal(field.fieldOptions.loaderComponentPath, 'app-components/loading-spinner', 'Loader component path is present in attachment field schema');

    assert.notOk(field.fieldOptions.forceShowFieldError, 'Attachment field errors are hidden by default');

  });

  test('it sets the required field properties for location lookup field', async function (assert) {
    const field = this.fieldsSchema.find(field => field.name == 'data_source_dropdown_location');

    assert.equal(field.locationLookupApiLink, `${this.fetch.host}${LOCATION_LOOKUP_API}`, 'Location lookup api url is as expected in field schema');
  });

  test('it sets the required field properties for a lookup field', async function (assert) {
    const field = this.fieldsSchema.find(field => field.name == 'data_source_agents');
    const link = field.link;

    assert.ok(link.includes('field_name'), 'Query param field_name is present in lookup api url');

    assert.ok(link.includes('module'), 'Query param module is present in lookup api url');

    assert.ok(link.includes('form_id'), 'Query param form_id is present in lookup api url');

    assert.equal(field.optionTargetPath, 'results', 'Target key to fetch lookup results is correct');

    assert.ok(field.fieldOptions.multiple, 'multiple attribute is true for multiselect data source dropdown');
  });

  test('it sets the required field properties for asset lookup field', async function (assert) {
    const field = this.fieldsSchema.find(field => field.name == 'data_source_assets');

    assert.equal(field.fieldOptions.optionsComponent, 'ui-components/dropdown/asset', 'Asset dropdown component path is attached in asset lookup field');

  });

  test('it generates the correct lookup api query params for custom object lookup fields', async function (assert) {
    const field = this.fieldsSchema.find(field => field.name == 'data_source_custom_obj');

    const testString = 'testing';
    this.model.set(`${this.customFieldPrefix}cf_single_line_text`, testString);

    const location = LOCATIONS[0];
    this.model.set(`${this.customFieldPrefix}data_source_dropdown_location`, location);

    const requester = this.server.create('requester');
    const defaultFieldName = 'request_for';
    this.model.set(`${this.defaultFieldPrefix}${camelize(defaultFieldName)}`, requester);

    const { url: modifiedURL } = field.fieldOptions.modifySearchQuery('/lookup_choices?field_name=data_source_custom_obj', '', this.model);

    // for custom field
    assert.ok(modifiedURL.includes('cf_single_line_text'), 'URL contains custom field name as expected');
    assert.ok(modifiedURL.includes(testString), 'URL contains custom field value as expected');

    // for custom field that requires serialization
    assert.ok(modifiedURL.includes('data_source_dropdown_location'), 'URL contains custom lookup field name as expected');
    assert.ok(modifiedURL.includes(location.id), "URL contains selected custom lookup object's id as expected");

    // for default field
    assert.ok(modifiedURL.includes(defaultFieldName), 'URL contains default field name as expected');
    assert.ok(modifiedURL.includes(requester.id), "URL contains default field value as expected");
  });

  test('it uploads the selected file as attachment and push it in the model', async function (assert) {
    await renderAttachmentInput();
    const { field, currentAttachments } = getAttachmentFieldData(this);
    const fileOptions = { content_file_name: 'test.png', content_file_size: 1000 };

    assert.equal(currentAttachments.length, 0, 'No attachments are present in model');

    await field.fieldOptions.onFileUpload(fileOptions);

    assert.equal(currentAttachments.length, 1, 'Selected file is present in model attachments');

    assert.notOk(currentAttachments.objectAt(0).uploadOnProgress, 'uploadOnProgress is set to false on attachment after successful upload');

    assert.notOk(currentAttachments.objectAt(0).failed, 'failed is set to false on attachment after successful upload');
  });

  test('it throws validation error for any invalid file uploaded', async function (assert) {
    await renderAttachmentInput();
    const { field, currentAttachments } = getAttachmentFieldData(this);
    const invalidFileOptions = { content_file_name: 'big_test_file.png', content_file_size: 41*1024*1024 };

    assert.equal(currentAttachments.length, 0, 'No attachments are present in model');

    await field.fieldOptions.onFileUpload(invalidFileOptions);

    assert.equal(currentAttachments.length, 1, 'Selected file is present in model attachments');

    assert.ok(currentAttachments.objectAt(0).limitError, 'limitError is set to true on attachment after invalid file upload');

    assert.ok(field.fieldOptions.forceShowFieldError, 'Field error message is displayed on uploading invalid file');

    this.server.post('/api/_/itil_attachments', {}, 500);

    const failedFileOptions = { content_file_name: 'test.png', content_file_size: 1000 };
    await field.fieldOptions.onFileUpload(failedFileOptions);

    assert.equal(currentAttachments.length, 2, '2 files are present in the form model attachment field');

    assert.ok(currentAttachments.objectAt(1).failed, 'failed is set to true on attachment if server throws 500 error');
  });

  test('it removes the deleted file from model', async function (assert) {
    await renderAttachmentInput();
    const { field, currentAttachments } = getAttachmentFieldData(this);
    const fileOptions = { content_file_name: 'test.png', content_file_size: 1000 };

    assert.equal(currentAttachments.length, 0, 'No attachments are present in model');

    await field.fieldOptions.onFileUpload(fileOptions);

    assert.equal(currentAttachments.length, 1, 'Selected file is present in model attachments');

    await field.fieldOptions.onRemove(currentAttachments.objectAt(0));

    assert.equal(currentAttachments.length, 0, 'No attachments are present in model');
  });

  test('it sets the common field properties for all fields', async function (assert) {
    const dependentParentField = getFieldByName(this, 'cf_section_new_hire_details', 'cf_level_1');
    assert.ok(dependentParentField.fieldClasses.includes('nested-parent-field'), 'Dependent parent field contains nested-parent-field class');

    const nestedChildField = dependentParentField.fields.find(field => field.name == 'cf_level_2');
    assert.ok(nestedChildField.fieldClasses.includes('nested-child'), 'Nested child field inside dependent field contains nested-child class');

    const dynamicSectionField = getFieldByName(this, 'cf_section_new_hire_details', 'cf_dd_with_dynamic_section');
    assert.ok(dynamicSectionField.fieldClasses.includes('section-parent-field'), 'Nested child field inside dependent field contains section-parent-field class');

    assert.ok(dynamicSectionField.fieldOptions.allowClear, 'Field has allowClear option enabled');

    assert.ok(dynamicSectionField.fieldOptions.escapeOptionText, 'Field has escapeOptionText option enabled');

    const dateField = getFieldByName(this, 'cf_section_new_hire_details', 'cf_date_with_time');
    assert.equal(dateField.fieldOptions.dateFormat, helpdeskDateFormats[this.currentAccount.dateFormat], 'Field has date format set according to account settings');
    assert.equal(dateField.fieldOptions.twentyFourHrFormat, helpdeskTimeFormats[this.currentUser.timeFormat], 'Field has time format set according to account settings');

  });

  test('it resets isAttachmentProcessing and inProgressAttachmentCount to default values when removing file with uploadOnProgress true', async function (assert) {
    assert.expect(2);

    await renderAttachmentInput();
    const { field, currentAttachments } = getAttachmentFieldData(this);
    
    const file = {
      contentFileName: 'test.png',
      contentFileSize: 1000
    };
    await field.fieldOptions.onFileUpload(file);
    const uploadedFile = currentAttachments.objectAt(0);

    // Simulate that the file is being uploaded
    uploadedFile.uploadOnProgress = true;
    this.model.inProgressAttachmentCount = 1;
    
    await field.fieldOptions.onRemove(uploadedFile);
    
    assert.notOk(this.model.isAttachmentProcessing, 'isAttachmentProcessing is set to false when the file being uploaded is removed');
    assert.equal(this.model.inProgressAttachmentCount, 0, 'inProgressAttachmentCount is set to 0 when the file being uploaded is removed');
  });

}); 
