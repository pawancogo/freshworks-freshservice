import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { hbs } from 'ember-cli-htmlbars';
import {
  render,
  click,
  find,
  triggerEvent,
  waitUntil } from '@ember/test-helpers';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { selectChoose } from 'ember-power-select/test-support';
import { typeInSearch, clickTrigger } from 'ember-power-select/test-support/helpers';
import { setLocaleAndTimeZoneForMoment } from "freshservice/tests/lib/set-locale-timezone-moment";
import { stubFetch } from "freshservice/tests/lib/stub-fetch";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { IMPORT_PARAMS_OBJECTS, INFO_TEMPLATE_OPTIONS } from 'freshservice/constants/clients/list-table-config';
import { MAP_FIELD_OPTIONS, UPLOAD_FILE_STEP_OPTIONS } from 'freshservice/constants/business-object-constants';
import {
	MAP_FIELD_OPTIONS as CLIENT_MAP_FIELD_OPTIONS,
	UPLOAD_FILE_STEP_OPTIONS as CLIENT_UPLOAD_FILE_STEP_OPTIONS,
} from 'freshservice/constants/clients/list-table-config';

const MAPPING_MOCK_DATA = {
  "success": true,
  "csv_fields": [
    {
      "name": "Text_field_one",
      "id": 0,
      "value": "record 2"
    },
    {
      "name": "field two",
      "id": 1,
      "value": "value 1"
    }
  ],
  "bo_fields": [
    {
      "name": "text_field_one",
      "label": "text_field_one",
      "required": true
    },
    {
      "name": "number_field_one",
      "label": "number field one",
      "required": false
    }
  ]
}

module('Integration | Component | ui-components/import', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
	setupMirage(hooks);
  setupSinonSandbox(hooks);
  setLocaleAndTimeZoneForMoment(hooks);

  test('check import flow', async function(assert) {
    const sinon = getSinonContext();

    this.set('importParamsObj', {
        IMPORT_STATUS_URL : 'business_objects/1/show_import',
        FIELD_MAPPING_URL : 'business_objects/1/map_fields',
        IMPORT_URL : 'business_objects/1/import_data'
    }),
    this.set('mapFieldOptions', MAP_FIELD_OPTIONS);
    this.set('uploadFileStepOptions', UPLOAD_FILE_STEP_OPTIONS);
    this.set('closeAction', () => {});

    sinon.stub(FileReader.prototype, 'readAsDataURL').callsFake(function() {
      this.onload({ target: { result: 'text/csv' }});
    });

    let fetchStub = stubFetch();

    fetchStub
      .withArgs('business_objects/1/show_import')
      .onCall(0).returns(Promise.resolve({}));

    fetchStub
      .withArgs('business_objects/1/show_import')
      .onCall(1).returns(Promise.resolve({
        import_running: true,
        import_status: {
          created: 50,
          failed: 5,
          started_at: "2020-10-08 21:50:22 +0530",
          total: 100,
          updated: 2,
          user: "Robin Thomas"
        },
        success: true
      }));

    fetchStub
      .withArgs('business_objects/1/show_import')
      .onCall(2).returns(Promise.resolve({
        import_running: false,
        import_status: {
          created: 85,
          failed: 10,
          started_at: "2020-10-08 21:50:22 +0530",
          total: 100,
          updated: 5,
          user: "Robin Thomas"
        },
        success: true
      }));

    fetchStub
      .withArgs('business_objects/1/map_fields')
      .returns(Promise.resolve(MAPPING_MOCK_DATA));

      fetchStub
      .withArgs('business_objects/1/import_data')
      .returns(Promise.resolve({}));

    await render(hbs`
      <UiComponents::Import
          @closeAction={{this.closeAction}}
          @showFieldMapping={{true}}
          @statusPollingInterval={{1000}}
          @fieldsPath="bo_fields"
          @mapFieldOptions={{this.mapFieldOptions}}
          @uploadFileStepOptions={{this.uploadFileStepOptions}}
          @pathURLs={{this.importParamsObj}}/>
    `);


    await triggerEvent(
      '[name="files[]"]',
      'change',
      { files: [ { name: 'sample-csv-file.csv', type: 'csv'} ] }
    );

    assert.equal(find('#file-name').textContent, 'sample-csv-file.csv', 'file selected');
    await click('[data-test-id="modal-submit"]');

    await clickTrigger('[data-test-field-name="number field one"]');
    await typeInSearch("field two");
    await selectChoose('[data-test-field-name="number field one"]', "field two");

    click('[data-test-id="modal-submit"]');

    await waitUntil(() => find("[data-test-status-pill]").textContent.trim() === this.intl.t('fs.common.in-progress'), { timeout: 1000 });
    await waitUntil(() => find("[data-test-status-pill]").textContent.trim() === this.intl.t('fs.form.attachfile.partial-complete'), { timeout: 2000 });

    assert.equal(find('[data-test-result="total"]').textContent.trim(), 100);
    assert.equal(find('[data-test-result="created"]').textContent.trim(), 85);
    assert.equal(find('[data-test-result="updated"]').textContent.trim(), 5);
    assert.equal(find('[data-test-result="failed"]').textContent.trim(), 10);
  });

  test('check drag and drop file', async function(assert) {
    const sinon = getSinonContext();

    this.set('importParamsObj', {
        IMPORT_STATUS_URL : 'business_objects/1/show_import',
        FIELD_MAPPING_URL : 'business_objects/1/map_fields',
        IMPORT_URL : 'business_objects/1/import_data'
    }),
    this.set('mapFieldOptions', MAP_FIELD_OPTIONS);
    this.set('uploadFileStepOptions', UPLOAD_FILE_STEP_OPTIONS);
    this.set('closeAction', () => {});

    sinon.stub(FileReader.prototype, 'readAsDataURL').callsFake(function() {
      this.onload({ target: { result: 'text/csv' }});
    });

    let fetchStub = stubFetch();

    fetchStub
      .withArgs('business_objects/1/show_import')
      .onCall(0).returns(Promise.resolve({}));

    await render(hbs`
      <UiComponents::Import
          @closeAction={{this.closeAction}}
          @showFieldMapping={{true}}
          @fieldsPath="bo_fields"
          @statusPollingInterval={{1000}}
          @mapFieldOptions={{this.mapFieldOptions}}
          @uploadFileStepOptions={{this.uploadFileStepOptions}}
          @pathURLs={{this.importParamsObj}}/>
    `);

    await triggerEvent(
      '[name="files[]"]',
      'drop',
      { dataTransfer: {
          files: [ { name: 'sample-csv-file.csv', type: 'csv'} ]
        }
      }
    );

    assert.equal(find('#file-name').textContent, 'sample-csv-file.csv', 'file selected');
    await click('.file-container .close-icon');

    assert.notOk(find('#file-name'), 'file removed');
  });

  test('check import flow validation with supportAdvancedValidation true', async function(assert) {
    const sinon = getSinonContext();
    let failureToastrSpy = spyFlashMessage("danger");

    // Stub FileReader.readAsDataURL to invoke onload asynchronously with proper base64 data URL.
    // FileReader.result is read-only on the prototype, so Object.defineProperty is used on the
    // instance to shadow it — direct assignment throws "Cannot set property result ... only a getter".
    sinon.stub(FileReader.prototype, 'readAsDataURL').callsFake(function(file) {
      const reader = this;
      file.arrayBuffer().then((buffer) => {
        const bytes = new Uint8Array(buffer);
        const binary = Array.from(bytes, (b) => String.fromCharCode(b)).join('');
        Object.defineProperty(reader, 'result', {
          value: `data:${file.type};base64,${btoa(binary)}`,
          writable: true,
          configurable: true,
        });
        if (reader.onload) {
          reader.onload({ target: reader });
        }
      });
    });

    this.set('importParamsObj', IMPORT_PARAMS_OBJECTS['clients']);
		this.set('infoTemplateOptions', INFO_TEMPLATE_OPTIONS['clients']);
    this.set('mapFieldOptions', CLIENT_MAP_FIELD_OPTIONS['clients']);
    this.set('uploadFileStepOptions', CLIENT_UPLOAD_FILE_STEP_OPTIONS);
		this.set('closeAction', () => {});
		this.set('validationMeta', {
			min: 2,
			max: 10,
		});

    const generateFieldMappingPayloadSpy = sinon.spy((fileContent, fileObj) => {
      return {
        content: fileContent,
        content_updated_at: parseInt(fileObj.lastModified, 10),
        content_file_name: fileObj.name,
        content_file_size: fileObj.size,
        content_type: fileObj.type
      };
    });

    this.set('generateFieldMappingPayload', generateFieldMappingPayloadSpy);

    await render(hbs`
        <UiComponents::Import
          @title="Import Clients"
          @closeAction={{this.closeAction}}
          @showFieldMapping={{true}}
  				@pathURLs={{this.importParamsObj}}
				  @fieldsPath={{this.importParamsObj.fieldsPath}}
				  @infoTemplate={{"module-clients/list/import-info"}}
          @infoTemplateOptions={{this.infoTemplateOptions}}
          @mapFieldOptions={{this.mapFieldOptions}}
        	@supportAdvancedValidation={{true}}
        	@validationMeta={{this.validationMeta}}
          @uploadFileStepOptions={{this.uploadFileStepOptions}}
          @generateFieldMappingPayload={{this.generateFieldMappingPayload}}
        />
      `);

    // eslint-disable-next-line ember/require-valid-css-selector-in-test-helpers
    await triggerEvent(
      '[name="files[]"',
      'change',
      { files: [ new File(['name,age\n'], 'sample-csv-file.csv', { type: 'text/csv' }) ] }
    );
    await waitUntil(() => failureToastrSpy.callCount >= 1, { timeout: 2000 });

    assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.components.import.too_few_rows', {
      num: this.validationMeta.min
    })), 'Expected failure toastr is shown');

    // eslint-disable-next-line ember/require-valid-css-selector-in-test-helpers
    await triggerEvent(
      '[name="files[]"',
      'change',
      { files: [ new File(['name,age\n'.concat(Array(11).join('John Doe,30\n'))], 'sample-csv-file.csv', { type: 'text/csv' }) ] }
    );
    await waitUntil(() => failureToastrSpy.callCount >= 2, { timeout: 2000 });

    assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.components.import.too_many_rows', {
      num: this.validationMeta.max
    })), 'Expected failure toastr is shown');

    const largeFileContent = 'name,age\n' + 'John Doe,30\n'.repeat(1024 * 1024 / 10); // Approx 1.2 MB
    const largeFile = new File([largeFileContent], 'large-sample-csv-file.csv', { type: 'text/csv' });

    // eslint-disable-next-line ember/require-valid-css-selector-in-test-helpers
    await triggerEvent(
      '[name="files[]"',
      'change',
      { files: [ largeFile ] }
    );
    await waitUntil(() => failureToastrSpy.callCount >= 3, { timeout: 2000 });

    assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.validation.attachment_validation.size_limit')), 'Expected failure toastr is shown for large file');

    // eslint-disable-next-line ember/require-valid-css-selector-in-test-helpers
    await triggerEvent(
      '[name="files[]"',
      'change',
      { files: [ new File(['name,age\n'.concat(Array(10).join('John Doe,30\n'))], 'sample-csv-file.csv', { type: 'text/csv' }) ] }
    );

    // not called on valid files
    assert.ok(failureToastrSpy.calledThrice, 'Toaster only called thrice and not called for valid file');

    // click on next
    await click('[data-test-id="modal-submit"]');
    // check to see if generateFieldMappingPayload is called if passed
    assert.ok(generateFieldMappingPayloadSpy.calledOnce, 'generateFieldMappingPayloadSpy is called once');
  });

  test('it handles FileReader error correctly', async function (assert) {
		const failureToastrSpy = spyFlashMessage('danger');
    const sinon = getSinonContext();

		this.set('importParamsObj', IMPORT_PARAMS_OBJECTS['clients']);
		this.set('infoTemplateOptions', INFO_TEMPLATE_OPTIONS['clients']);
    this.set('mapFieldOptions', CLIENT_MAP_FIELD_OPTIONS['clients']);
    this.set('uploadFileStepOptions', UPLOAD_FILE_STEP_OPTIONS);
		this.set('closeAction', () => {});
		this.set('validationMeta', {
			min: 2,
			max: 10,
		});

		await render(hbs`
        <UiComponents::Import
          @title="Import Clients"
          @closeAction={{this.closeAction}}
          @showFieldMapping={{true}}
  				@pathURLs={{this.importParamsObj}}
				  @fieldsPath={{this.importParamsObj.fieldsPath}}
				  @infoTemplate={{"module-clients/list/import-info"}}
          @infoTemplateOptions={{this.infoTemplateOptions}}
          @mapFieldOptions={{this.mapFieldOptions}}
        	@supportAdvancedValidation={{true}}
          @uploadFileStepOptions={{this.uploadFileStepOptions}}
        	@validationMeta={{this.validationMeta}}
        />
      `);

		let mockFile = new Blob(['file content'], { type: 'text/csv' });
		mockFile.name = 'test.csv';

		let fileReaderStub = sinon
			.stub(window, 'FileReader')
			.callsFake(function () {
				this.readAsDataURL = function () {
					this.onerror({ target: { error: 'mock error' } });
				};
				this.onload = sinon.spy();
				this.onerror = sinon.spy();
			});

		await triggerEvent('[name="files[]"]', 'change', { files: [mockFile] });
		assert.ok(
			failureToastrSpy.calledOnce,
			'flashMessages.danger was called once'
		);
		assert.ok(
			failureToastrSpy.calledWith(
				this.intl.t('fs.components.import.file-read-error')
			),
			'flashMessages.danger was called with the correct message'
		);

		fileReaderStub.restore();
	});
});
