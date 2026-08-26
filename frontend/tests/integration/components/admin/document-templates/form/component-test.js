import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupWindowMock } from 'ember-window-mock';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render, click, settled, fillIn, waitFor, focus, blur, triggerKeyEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { setOwner } from '@ember/application';
import Service from '@ember/service';
import workspace from "freshservice/utils/workspace";
import documentTemplate from "freshservice/utils/document-template";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import pdfViewerUtils from 'freshservice/tests/pages/components/utils/pdf-viewer';
import { LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';

import DOC_TEMPLATE_FORM_PAGE from 'freshservice/tests/pages/components/admin/document-templates/list';
import PLACEHOLDER_ERROR_MODAL from 'freshservice/tests/pages/components/admin/document-templates/placeholder-error-model';
import STORAGE_CONFIGURATION from 'freshservice/tests/pages/components/admin/document-templates/storage-configuration';
import documentTemplateFixture from 'freshservice/mirage/fixtures/document-template';
import Response from 'ember-cli-mirage/response';

const ESM_TEST_USER = {
	privileges: ['service_catalog'],
	userData: {
		privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23] }
	}
};
const ESM_TEST_ACCOUNT = {
	temp_features: [],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

const SELECTORS = {
	name: '[data-test-field-name="name"]',
	description: '[data-test-field-name="description"]',
	preview: '[data-test-id="doc-preview"]',
	placeholders: '[data-test-id="placeholder-list"] .placeholder',
	submit: '[data-test-id="template-form-submit"]',
	esignSubmit: '[data-test-id="submit"]',
	noPlaceholderWarning: '[data-test-id="no-placeholder-warning"]',
	tab: '[data-test-id="switch-view-tabs"]',
	tabNum: '.tab-number',
	tabLabel: '.tab-label',
};

// Glimmer component instance for placeholder-list (no .create(); use Object.create + setOwner)
function createPlaceholderListInstance(owner, args = {}) {
	const ComponentClass = owner.factoryFor('component:admin/document-templates/form/placeholder-list').class;
	const instance = Object.create(ComponentClass.prototype);
	setOwner(instance, owner);
	instance.args = args;
	instance.openConfigureDropdownChoicesPanel = false;
	instance.currentSelectedDropdown = null;
	instance.showDataTypeChangeConfirmModal = false;
	instance.messagePort = undefined;
	instance.dropdownChoicesData = undefined;
	instance.currentlyChangedDataTypeField = undefined;
	instance.currentlyChangedDataTypeFieldOldData = undefined;
	return instance;
}

const uniq = function () {
  let uniqList = [];

  for (let i = 0; i < this.length; i++) {
    if (uniqList.indexOf(this[i]) === -1) {
      uniqList.push(this[i]);
    }
  }

  return uniqList;
};

const placeholders = [
	'{{current.date}}',
	'{{bank_address}}',
	'{{employee.name}}',
	'{{employee.salary}}',
	'{{purpose}}'
];

class MockMarketplaceAdapterService extends Service {

	initializeMarketplaceManager() {
		return {
			getApps: () => {}
		};
	}
}

module('Integration | Component | admin/document-templates/form/component', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(async function() {
		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubRouter();

		set(this, 'store', this.owner.lookup('service:store'));
		this.intl = this.owner.lookup('service:intl');
		set(this, 'currentAccount', this.owner.lookup('service:current-account'));
		set(this, 'currentUser', this.owner.lookup('service:current-user'));
		this.router = this.owner.lookup('service:router');

		set(this, 'sinon', getSinonContext());
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8/');
		this.sinon.stub(documentTemplate, 'workspaceIdFromUrl').returns('8');

		this.store.pushPayload(workspaceListData);
		await this.store.findAll('workspace');
		let wsRecord = this.store.peekRecord('workspace', 8);
		this.server.create('workspace', { id: 8, name: wsRecord.name });

		this.attachment = this.store.createRecord('itilAttachment', {
			'id': 1,
			'content': 'data:application/vnd.openxmlformats-officedocument.wordprocessingml.document;base64,c2FtcGxlLmRvY3g=',
			'content_updated_at': 1687241474,
			'content_file_name': 'sample.docx',
			'content_file_size': 11,
			'attachmentUrl': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf',
			'content_content_type': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
		});
		Array.prototype.uniq = uniq;

		// Create spy for onAppSelect callback
		const onAppSelectSpy = this.sinon.spy();
		set(this, 'onAppSelect', onAppSelectSpy);
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`
			<Admin::DocumentTemplates::Form @page={{this.page}} @model={{this.model}} @onAppSelect={{this.onAppSelect}} />
		`);
	}

	function setupData(server) {
		server.db.documentTemplates.remove();
		server.db.itilAttachments.remove();

		server.create('document-template', {
			id: 1,
			name: 'Verification letter',
			description: 'This is a verification letter',
			state: 'active',
			workspaceId: 8,
			placeholders: placeholders,
			config: null
		});
	}

	function setupTemplateData(server) {
		server.db.documentTemplates.remove();
		server.db.itilAttachments.remove();

		server.create('document-template', documentTemplateFixture[0]);
	}

	function createActiveDocument(server, store) {
		return store.createRecord('document-template', { state: 'active' , placeholders: placeholders});
	}

	async function addAttachment() {
		let fileName = 'sample.docx';
		let type = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
		await DOC_TEMPLATE_FORM_PAGE.addAttachment(fileName, type);
		await settled();
	}

	async function selectPlaceholderTypes(placeholderTypeMap) {
		// Map dataTypeKey to its 0-based index in the dropdown
		const placeholderOptionsIndexMap = {
			'text': 0,
			'paragraph': 1,
			'date_time': 2,
			'number': 3,
			'decimal': 4,
			'dropdown': 5,
			'checkbox': 6
		};
		
		// Select data types for each placeholder using the page object method
		for (const [placeholderName, dataTypeKey] of Object.entries(placeholderTypeMap)) {
			const optionIndex = placeholderOptionsIndexMap[dataTypeKey];
			await DOC_TEMPLATE_FORM_PAGE.selectPlaceholderTypeOption(placeholderName, optionIndex);
		}
	}

	test('Edit saved document template addition', async function(assert) {
		assert.expect(8);
		this.page = 'edit';

		setupData(this.server);

		let template = await this.store.findRecord('document-template', 1);
		let attachment = this.attachment;
		template.set('attachments', [attachment]);
		this.model = template;

		await renderComponent();

		assert.equal(DOC_TEMPLATE_FORM_PAGE.placeholderTitle , this.intl.t('fs.module_admin.document_templates.dynamic_placeholder_title'));
		assert.equal(DOC_TEMPLATE_FORM_PAGE.placeholderHelpLine1 , this.intl.t('fs.module_admin.document_templates.placeholder_info_line_1'));
		assert.equal(DOC_TEMPLATE_FORM_PAGE.placeholderHelpLine2 , this.intl.t('fs.module_admin.document_templates.placeholder_info_line_2'));

		await click('.attachment-list [data-test-id="delete-btn"]');
		assert.dom('.ember-modal-wrapper').exists('Delete confirmation modal is shown');
		await click('[data-test-id="modal-cancel"]');
		assert.dom('.ember-modal-wrapper').doesNotExist('Delete confirmation modal is closed');

		await click('.attachment-list [data-test-id="delete-btn"]');
		assert.dom('.ember-modal-header .title').hasText(this.intl.t('fs.module_admin.document_templates.delete_title'));
		assert.dom('[data-test-id="ui-modal-body"]').hasText(this.intl.t('fs.module_admin.document_templates.attachment_delete_warning'));
		await click('[data-test-id="modal-submit"]');
		assert.dom(SELECTORS.preview).doesNotExist('The document preview is removed');
	});

	test('Page interaction and error handling', async function(assert) {
		assert.expect(2);
		this.page = 'edit';

		setupData(this.server);

		let template = await this.store.findRecord('document-template', 1);
		let attachment = this.attachment;
		template.set('attachments', [attachment]);
		this.model = template;

		await renderComponent();

		await click('[data-test-id="template-form-cancel"]');
		assert.ok(this.router.transitionTo.calledWithMatch('admin.document-templates.index'));

		await click('.attachment-list [data-test-id="delete-btn"]');
		await click('[data-test-id="modal-submit"]');

		this.server.serverError = true;
		await addAttachment();

		let errorToastrSpy = spyFlashMessage("danger");

		await click(SELECTORS.submit);
		assert.ok(
			errorToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong_contact_support'))
		);
	})

	test('E-Sign enabled - Tab view is rendered', async function(assert) {
		assert.expect(11);
		this.page = 'new';
		this.model = createActiveDocument(this.server, this.store);

		await renderComponent();

		assert.dom('[data-test-id="switch-view-tabs"]').exists('Tabs switch view is displayed');

		assert.dom(`${SELECTORS.tab} [data-test-id="tab-0"]`).hasClass('active', 'The first tab is active by default');
		assert.dom(`${SELECTORS.tab} [data-test-id="tab-0"] ${SELECTORS.tabNum}`).hasText('1');
		assert.dom(`${SELECTORS.tab} [data-test-id="tab-0"] ${SELECTORS.tabLabel}`).hasText(this.intl.t('fs.module_admin.document_templates.form_document_upload_doc_label'));

		assert.dom(`${SELECTORS.tab} .tab-wrapper:nth-of-type(2) > div`).hasAttribute('aria-label', this.intl.t('fs.module_admin.document_templates.disable_signature_tooltip'), 'The disabled tab has a tooltip with info');
		assert.dom(`${SELECTORS.tab} [data-test-id="tab-1"]`).hasClass('disabled', 'The second tab is disabled by default');
		assert.dom(`${SELECTORS.tab} [data-test-id="tab-1"] ${SELECTORS.tabNum}`).hasText('2');
		assert.dom(`${SELECTORS.tab} [data-test-id="tab-1"] ${SELECTORS.tabLabel}`).hasText(this.intl.t('fs.module_admin.document_templates.esign_title'));

		await addAttachment();
		assert.dom(`${SELECTORS.tab} [data-test-id="tab-1"]`).doesNotHaveClass('disabled', 'The second tab is enabled by after adding a valid attachment with placeholders');

		await click(`${SELECTORS.tab} [data-test-id="tab-1"]`);
		assert.dom('[data-test-id="esign-view"]').exists('E-Sign configuration view is rendered');

		await click(`${SELECTORS.tab} [data-test-id="tab-0"]`);
		assert.dom('[data-test-id="document-form"]').exists('Document form view is rendered');
	})

	test('New restricted document template addition', async function(assert) {
		assert.expect(2);
		const WITH_HR_DATA_TEMP_FLAG = {
			hasOrIsOldSandboxAccount: false,
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 8
		};
		stubCurrentAccount(WITH_HR_DATA_TEMP_FLAG);

		this.server.db.itilAttachments.remove();

		this.page = 'new';
		this.model = createActiveDocument(this.server, this.store);

		await renderComponent();

		assert.dom('[data-test-id="restricted-doc"]').exists('Restricted document checkbox coontainer is shown');
		await click('[data-test-id="restricted-doc"] input');

		await DOC_TEMPLATE_FORM_PAGE.fillName('BGV Restricted Document');

		await addAttachment();

		let successToastrSpy = spyFlashMessage("success");
		await click(SELECTORS.submit);

		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.new_template_success'))
		);
	});

	test('Show error toast when the extract placeholder call fails', async function(assert){
		assert.expect(1);
		this.server.db.itilAttachments.remove();
		let errorToastrSpy = spyFlashMessage("danger");
		this.server.errorPlaceholders = true;

		this.page = 'new';
		this.model = createActiveDocument(this.server, this.store);

    await renderComponent();

		await DOC_TEMPLATE_FORM_PAGE.fillName('BGV Document');

		await addAttachment();

		assert.ok(
			errorToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong'))
		);
	});

	test('Show the error in the form when submitted from the esign view and form submission', async function(assert){
		assert.expect(2);
		this.server.db.itilAttachments.remove();
		this.page = 'edit';
		this.model = createActiveDocument(this.server, this.store);
		let successToastrSpy = spyFlashMessage("success");

		let attachment = this.attachment;
		this.model.set('attachments', [attachment]);
		this.model.set('signatureInfo', [{
				'id': 1,
				'page': 1,
				'label': 'Sign1',
				'signeeName': 'Name 1',
				'signeeEmail': 'fs.automation77@gmail.com'
			}] 
		);

		await renderComponent();

		const longDescription = 'a'.repeat(651);
		await DOC_TEMPLATE_FORM_PAGE.clickAddDescription();
		await DOC_TEMPLATE_FORM_PAGE.fillDescription(longDescription);

		await click(`${SELECTORS.tab} [data-test-id="tab-1"]`);
		await click(SELECTORS.esignSubmit);
		assert.equal(DOC_TEMPLATE_FORM_PAGE.descriptionError, this.intl.t('fs.module_admin.document_templates.description_limit_exceeded', { count: longDescription.length, max_count: 650 }));
		await fillIn(`${SELECTORS.name} input`, 'BGV Document');
		await DOC_TEMPLATE_FORM_PAGE.fillDescription(longDescription.slice(0, 650));
		await click(SELECTORS.submit);

		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.edit_template_success'))
		);
	});

	test('Show error when description characters length is greater than 650', async function(assert) {
		assert.expect(1);
		this.page = 'new';
		this.model = createActiveDocument(this.server, this.store);
	
		await renderComponent();
	
		await DOC_TEMPLATE_FORM_PAGE.fillName('BGV Document');
		// Fill in a description with more than 650 characters
		const longDescription = 'a'.repeat(651);
		await DOC_TEMPLATE_FORM_PAGE.clickAddDescription();
		await DOC_TEMPLATE_FORM_PAGE.fillDescription(longDescription);
	
		await click(SELECTORS.submit);
	
		// Assert that the error message is displayed
		assert.equal(DOC_TEMPLATE_FORM_PAGE.descriptionError, this.intl.t('fs.module_admin.document_templates.description_limit_exceeded', { count: longDescription.length, max_count: 650 }));
	});

	test('Max placeholder limit exceeded error validation', async function(assert) {
		assert.expect(1);

		this.server.db.itilAttachments.remove();

		this.page = 'new';
		this.model = createActiveDocument(this.server, this.store);
		this.server.maxPlaceholders = true;

		await renderComponent();

		await DOC_TEMPLATE_FORM_PAGE.fillName('Max placeholder Document');

		await addAttachment();

		assert.ok(DOC_TEMPLATE_FORM_PAGE.maxPlaceholderError);
	});

	test('Should throw error when invalid document is uploaded', async function(assert) {
		assert.expect(1);

		this.server.db.itilAttachments.remove();

		this.page = 'new';
		this.model = createActiveDocument(this.server, this.store);
		this.server.invalidDocumentUploaded = true;

		await renderComponent();

		await DOC_TEMPLATE_FORM_PAGE.fillName('Invalid Document');

		await addAttachment();

		assert.equal(DOC_TEMPLATE_FORM_PAGE.invalidDocumentError, this.intl.t('fs.module_admin.document_templates.invalid_file_uploaded_info'));
	});

	test('New document template addition with pdf preview', async function(assert) {
		assert.expect(13);
		this.server.db.itilAttachments.remove();

		this.page = 'new';
		this.model = createActiveDocument(this.server, this.store);

		await renderComponent();

		assert.equal(DOC_TEMPLATE_FORM_PAGE.formatLabel , this.intl.t('fs.module_admin.document_templates.help_upload_format_label'));
		let line1 = `${this.intl.t('fs.module_admin.document_templates.upload_format_line_1')} ${this.intl.t('fs.module_admin.document_templates.upload_format_download_link')}`
		assert.equal(DOC_TEMPLATE_FORM_PAGE.uploadFormatLine1 , line1);
		assert.equal(DOC_TEMPLATE_FORM_PAGE.uploadFormatLine2 , this.intl.t('fs.module_admin.document_templates.upload_format_line_2'));
		assert.equal(DOC_TEMPLATE_FORM_PAGE.uploadFormatLine3 , this.intl.t('fs.module_admin.document_templates.upload_format_line_3'));

		assert.dom(SELECTORS.description).doesNotExist('Description is not shown initially');
		await click('[data-test-id="add-description"]');
		assert.dom(SELECTORS.description).exists('Description field is shown')

		await click(SELECTORS.submit);

		assert.dom('[data-test-field-name="name"] .form-field--errors').hasText("This field can't be blank")

		await DOC_TEMPLATE_FORM_PAGE.fillName('BGV Document');
		await DOC_TEMPLATE_FORM_PAGE.fillDescription('BGV Document');

		await click(SELECTORS.submit);

		assert.dom('[data-test-id="template-attached-files"] .field-required-error').hasText(this.intl.t('fs.validation.attachment_required'));

		assert.dom('[data-test-id="attachment-list-container-drag-drop"] .drop-text-message').hasText(this.intl.t('fs.form.attachfile.drop_file_message'))
		assert.dom('[data-test-id="attachment-list-container-drag-drop"] .file-size-message').hasText(this.intl.t('fs.form.attachfile.drop_files_limit', { size: 25 }))

		await addAttachment();

		await settled();

		await waitFor('.pdfjs-pdf-viewer.all-pages-loaded', {timeout: 5000});

		assert.ok(DOC_TEMPLATE_FORM_PAGE.pdfDocumentVisible, 'document pdf preview is displayed');
		assert.dom(SELECTORS.placeholders).exists({ count: 5 });

		let successToastrSpy = spyFlashMessage("success");
		await click(SELECTORS.submit);

		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.new_template_success'))
		);
	});

	test('View saved document template with existing pdf attachment data', async function(assert) {
		assert.expect(5);
		this.page = 'edit';

		setupData(this.server);

		let template = await this.store.findRecord('document-template', 1);
		let attachment = this.attachment;
		template.set('attachments', [attachment]);
		template.set('pdfAttachment', {attachment_url: { data: atob(pdfViewerUtils.base64Pdf) }});
		this.model = template;

		await renderComponent();

		await settled();
		await waitFor('.document-preview .pdfjs-pdf-viewer.all-pages-loaded', {timeout: 5000});
		assert.ok(DOC_TEMPLATE_FORM_PAGE.pdfDocumentVisible, 'document pdf preview is displayed');

		await click('.attachment-list [data-test-id="delete-btn"]');
		await click('[data-test-id="modal-submit"]');
		
		assert.ok(DOC_TEMPLATE_FORM_PAGE.noPreviewAttachment, 'no preview attachment is displayed');
		assert.notOk(DOC_TEMPLATE_FORM_PAGE.pdfDocumentVisible, 'document pdf preview is displayed');
		
		await addAttachment();
		await settled();
		await waitFor('.document-preview .pdfjs-pdf-viewer.all-pages-loaded', {timeout: 5000});

		assert.ok(DOC_TEMPLATE_FORM_PAGE.pdfDocumentVisible, 'document pdf preview is displayed');

		await DOC_TEMPLATE_FORM_PAGE.addSignatureTab();

		await settled();
		await waitFor('.template-pages .pdfjs-pdf-viewer.all-pages-loaded', {timeout: 5000});

		assert.ok(DOC_TEMPLATE_FORM_PAGE.esignPdfDocumentVisible, 'Add signature tab document pdf preview is displayed');

	});

	test('New document template Pdf preview failure error', async function(assert) {
		assert.expect(1);
		this.server.db.itilAttachments.remove();
		this.server.pdfGenerationFailed = true;
		let errorToastrSpy = spyFlashMessage("danger");

		this.page = 'new';
		this.model = createActiveDocument(this.server, this.store);

		await renderComponent();

		await addAttachment();

		await settled();
		
		assert.ok(errorToastrSpy.calledOnce, 'Error toastr is displayed once for pdf generation failed');
	});

	test('New document template Pdf preview timeout error', async function(assert) {
		assert.expect(1);
		this.server.db.itilAttachments.remove();
		this.server.pdfGenerationTimeout = true;
		let errorToastrSpy = spyFlashMessage("danger");

		this.page = 'new';
		this.model = createActiveDocument(this.server, this.store);

		await renderComponent();

		await addAttachment();

		await settled();
		
		assert.ok(errorToastrSpy.calledOnce, 'Error toastr is displayed once for pdf generation timeout');
	});

	test('View saved document template without pdf attachment data', async function(assert) {
		assert.expect(1);
		this.page = 'edit';

		setupData(this.server);

		let template = await this.store.findRecord('document-template', 1);
		let attachment = this.attachment;
		template.set('attachments', [attachment]);
		this.model = template;

		await renderComponent();

		await settled();
		await waitFor('.document-preview .pdfjs-pdf-viewer.all-pages-loaded', {timeout: 5000});

		assert.ok(DOC_TEMPLATE_FORM_PAGE.pdfDocumentVisible, 'document pdf preview is displayed');
	});

	test('Placeholder Error modal is shown on placeholder change in newly uploaded attachment', async function(assert) {
		assert.expect(2);
		this.page = 'edit';
		this.server.invalidCharacterPlaceholders = true;
		this.server.pdfGenerationReady = true;

		setupData(this.server);

		let template = await this.store.findRecord('document-template', 1);
		let attachment = this.attachment;
		template.set('attachments', [attachment]);
		template.set('placeholders', ['{{current.date}}']);
		this.model = template;

		await renderComponent();
		await DOC_TEMPLATE_FORM_PAGE.removeAttachment();
		await DOC_TEMPLATE_FORM_PAGE.confirmModalPrimaryBtn();
		
		await addAttachment();

		assert.ok(PLACEHOLDER_ERROR_MODAL.placeholderErrorModelVisible, 'Placeholder error modal is displayed');
		await PLACEHOLDER_ERROR_MODAL.placeholderModalSubmit();
		assert.notOk(DOC_TEMPLATE_FORM_PAGE.attachmentVisible, 'Attachment removed');
	});

	test('Placeholder Change confirm modal is shown on new placeholder added in newly uploaded attachment', async function(assert) {
		assert.expect(3);
		this.page = 'edit';
		this.server.pdfGenerationReady = true;
		let successToastrSpy = spyFlashMessage("success");

		setupData(this.server);

		let template = await this.store.findRecord('document-template', 1);
		let attachment = this.attachment;
		template.setProperties({
			srLinked: true,
			attachments: [attachment],
			placeholders: ['{{current.date}}','{{bank_address}}']
		})
		this.model = template;

		await renderComponent();
		await DOC_TEMPLATE_FORM_PAGE.removeAttachment();
		await DOC_TEMPLATE_FORM_PAGE.confirmModalPrimaryBtn();
		
		await addAttachment();

		await click(SELECTORS.submit);

		assert.ok(DOC_TEMPLATE_FORM_PAGE.placeholderChangeModal.isVisible, 'Placeholder change modal is displayed');
		await DOC_TEMPLATE_FORM_PAGE.placeholderChangeModal.cancelButton();

		await click(SELECTORS.submit);

		assert.ok(DOC_TEMPLATE_FORM_PAGE.placeholderChangeModal.isVisible, 'Placeholder change modal is displayed again');
		await DOC_TEMPLATE_FORM_PAGE.placeholderChangeModal.toggleCheckbox();
		await DOC_TEMPLATE_FORM_PAGE.placeholderChangeModal.confirmButton();

		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.edit_template_success'))
		);
	});

	test('Placeholder Change confirm modal is shown on placeholder change in newly uploaded attachment', async function(assert) {
		assert.expect(2);
		this.page = 'edit';
		this.server.pdfGenerationReady = true;
		let successToastrSpy = spyFlashMessage("success");

		setupData(this.server);

		let template = await this.store.findRecord('document-template', 1);
		let attachment = this.attachment;
		template.setProperties({
			srLinked: true,
			attachments: [attachment],
			placeholders: ['{{current.date}}', '{{address}}', '{{employee.name}}', '{{employee.salary}}', '{{purpose}}']
		})
		this.model = template;

		await renderComponent();
		await DOC_TEMPLATE_FORM_PAGE.removeAttachment();
		await DOC_TEMPLATE_FORM_PAGE.confirmModalPrimaryBtn();
		
		await addAttachment();

		await click(SELECTORS.submit);

		assert.ok(DOC_TEMPLATE_FORM_PAGE.placeholderChangeModal.isVisible, 'Placeholder change modal is displayed');
		await DOC_TEMPLATE_FORM_PAGE.placeholderChangeModal.confirmButton();

		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.edit_template_success'))
		);
	});

	test('Signature change confirm modal is shown when a signature was removed from the template when sr was linked', async function(assert){
		assert.expect(2);
		this.page = 'edit';
		this.server.pdfGenerationReady = true;
		let successToastrSpy = spyFlashMessage("success");

		setupData(this.server);

		this.model = await this.store.findRecord('document-template', 1);
		let attachment = this.attachment;
		this.model.setProperties({
			srLinked: true,
			attachments: [attachment],
			placeholders: ['{{current.date}}','{{bank_address}}'],
			signatureInfo: [{
				"x": 73,
				"y": 57,
				"id": 1,
				"name": "Sign 1",
				"page": 1,
				"order": 0,
				"width": 111,
				"height": 23
            },
			{
				"x": 93,
				"y": 87,
				"id": 2,
				"name": "Sign 2",
				"page": 1,
				"order": 1,
				"width": 111,
				"height": 23
            }] 
		});

		await renderComponent();

		await DOC_TEMPLATE_FORM_PAGE.addSignatureTab();

		await settled();
		await waitFor('.pdfjs-pdf-viewer.all-pages-loaded', {timeout: 5000});

		await click('[data-test-id="reorder-action-btn"] [data-test-id="reorder"]');
		await click('.manage-signature-list .signature-info-card:first-child [data-test-id="delete-sign"]');
		await click('[data-test-id="modal-submit"]');
		await click(SELECTORS.esignSubmit);

		assert.ok(DOC_TEMPLATE_FORM_PAGE.placeholderChangeModal.isVisible, 'Placeholder change modal is displayed');

		await DOC_TEMPLATE_FORM_PAGE.placeholderChangeModal.confirmButton(); 

		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.edit_template_success'))
		);
	});

	test('Should not allow attachment upload other than .docx type file', async function(assert) {
		assert.expect(1);
		this.server.db.itilAttachments.remove();

		this.page = 'new';
		this.model = createActiveDocument(this.server, this.store);

		await renderComponent();

		// Try to upload a PDF file (invalid type)
		await DOC_TEMPLATE_FORM_PAGE.addAttachment('sample.pdf', 'application/pdf');
		await settled();

		assert.ok(DOC_TEMPLATE_FORM_PAGE.invalidFileTypeError, 'Attachment upload is restricted to .docx files only');
	});
	module('Configure Storage', function(hooks) {
		hooks.beforeEach(function() {
			stubCurrentAccount({ ...ESM_TEST_ACCOUNT });
			this.owner.unregister('service:marketplaceAdapter');
			MockMarketplaceAdapterService.self = this;
			this.owner.register('service:marketplaceAdapter', MockMarketplaceAdapterService);
		});

		hooks.afterEach(function() {
			this.server.storageAppsNotInstalled = false;
			this.server.storageAppsBothInstalled = false;
			this.server.storageAppsWithGdriveNotInstalled = false;
			this.server.storageAppIsGdrive = false;
		});

		async function waitPlaceholderDebounce() {
			await new Promise((resolve) => setTimeout(resolve, 400));
			await settled();
		}
		test('Should show configure storage tab', async function(assert) {
			assert.expect(3);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', { state: 'active' });

			await renderComponent();
			
			this.model.setProperties({ storageAppId: null });

			await click(`${SELECTORS.tab} [data-test-id="tab-2"]`);
			// Verify the 3rd tab exists and has correct label
			assert.dom(`${SELECTORS.tab} [data-test-id="tab-2"]`).exists('Storage configuration tab is present');
			assert.dom(`${SELECTORS.tab} [data-test-id="tab-2"] ${SELECTORS.tabLabel}`).hasText(this.intl.t('fs.module_admin.document_templates.storage_configuration.title'));
			assert.dom(`${SELECTORS.tab} [data-test-id="tab-2"]`).hasClass('active', 'Storage configuration tab is focused');
		});

		test('[test-id: 61821494] Selecting storage app but empty path focuses Storage tab and shows mandatory error', async function(assert) {
			assert.expect(3);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', { state: 'active' });

			await renderComponent();

			// Fill minimum valid data on form tab
			await DOC_TEMPLATE_FORM_PAGE.fillName('BGV Document');
			await addAttachment();
			await settled();

			// Preselect a storage app and keep empty storage path
			this.model.setProperties({ storageAppId: 697728, storageConfig: { storage_path: '' } });

			let errorToastrSpy = spyFlashMessage('danger');
			await click(SELECTORS.submit);

			// Should switch to storage tab and show mandatory error toast
			assert.dom(`${SELECTORS.tab} [data-test-id="tab-2"]`).hasClass('active', 'Storage configuration tab is focused');
			assert.ok(errorToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.mandatory_fields')));
			// Error hint rendered in storage path field
			assert.ok(STORAGE_CONFIGURATION.isErrorVisible, 'Shows mandatory storage path error');
		});

		test('[test-id: 61821496] Unsupported placeholders in storage path shows error', async function(assert) {
			assert.expect(2);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', { state: 'active' });

			await renderComponent();

			await DOC_TEMPLATE_FORM_PAGE.fillName('BGV Document');
			await addAttachment();
			await settled();

			this.model.setProperties({ storageAppId: 697728, storageConfig: { storage_path: '{{unknown}}/folder' } });

			await click(SELECTORS.submit);

			assert.dom(`${SELECTORS.tab} [data-test-id="tab-2"]`).hasClass('active');
			assert.ok(STORAGE_CONFIGURATION.isErrorVisible, 'Shows unsupported placeholders in storage path error');
		});

		test('[test-id: 61821495] Invalid characters in storage path shows detailed error', async function(assert) {
			assert.expect(2);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', { state: 'active' });

			await renderComponent();

			await DOC_TEMPLATE_FORM_PAGE.fillName('BGV Document');
			await addAttachment();
			await settled();

			// Path with illegal char and starting with dot folder, ending with ~
			this.model.setProperties({ storageAppId: 697728, storageConfig: { storage_path: 'invalid~/./inva|id' } });

			await click(SELECTORS.submit);

			assert.dom(`${SELECTORS.tab} [data-test-id="tab-2"]`).hasClass('active');
			assert.ok(STORAGE_CONFIGURATION.isErrorVisible, 'Shows invalid storage path error');
		});

		test('storage app placeholder api failed shows error', async function(assert) {
			assert.expect(1);
			this.server.get('/api/_/ws/:workspace_id/admin/document_templates/storage-app-placeholder', {}, 500);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', { state: 'active' });
			let errorToastrSpy = spyFlashMessage("danger");

			await renderComponent();
			
			assert.ok(errorToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')), 'Shows error toast when storage app placeholder api failed');
		});

		test('ignore storage path validation if storage app is not selected', async function(assert) {
			assert.expect(1);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', { state: 'active' });

			await renderComponent();
			
			this.model.setProperties({ storageAppId: null, storageConfig: { storage_path: '{{unknown}}/folder' } });
			await click(`${SELECTORS.tab} [data-test-id="tab-2"]`);

			await click(SELECTORS.submit);
			assert.notOk(STORAGE_CONFIGURATION.isErrorVisible, "Didn't show invalid storage path error");
		});

		test('Google Drive selected sends concatenated storage_path (storageRootFolder + storageConfig.storage_path) in API payload', async function(assert) {
			assert.expect(3);
			stubCurrentAccount({ ...ESM_TEST_ACCOUNT, temp_features: ['esm_gdrive_integration'] });
			this.server.storageAppIsGdrive = true;

			let capturedPayload;
			this.server.post('/api/_/ws/:id/admin/document_templates', (schema, request) => {
				const body = JSON.parse(request.requestBody);
				capturedPayload = body.document_template ?? body;
				const id = schema.documentTemplates.length + 1;
				const template = { id, ...capturedPayload };
				schema.documentTemplates.create(template);
				return new Response(200, {}, { document_template: template });
			});

			this.page = 'new';
			this.model = this.store.createRecord('document-template', {
				state: 'active',
				storageAppId: 697728,
				storageRootFolder: 'my-drive',
				storageConfig: { storage_path: 'sample/path' }
			});

			await renderComponent();

			await DOC_TEMPLATE_FORM_PAGE.fillName('BGV Document');
			await addAttachment();
			await settled();

			await click(SELECTORS.submit);

			assert.ok(!!capturedPayload, 'POST request was made');
			assert.strictEqual(
				capturedPayload.storage_config?.storage_path,
				'my-drive/sample/path',
				'API payload storage_path is concatenation of storageRootFolder and storageConfig.storage_path'
			);
			assert.strictEqual(capturedPayload.storage_root_folder, undefined, 'storage_root_folder is not sent in API payload');

			this.server.storageAppIsGdrive = false;
		});

		test('[test-id: 61821463] Configure Storage shows install prompt for new and edit template when no storage apps are installed', async function(assert) {
			assert.expect(2);
			this.server.storageAppsNotInstalled = true;
			this.page = 'new';
			this.model = this.store.createRecord('document-template', { state: 'active' });

			await renderComponent();
			await click(`${SELECTORS.tab} [data-test-id="tab-2"]`);

			assert.ok(STORAGE_CONFIGURATION.isAppsListVisible, 'Storage app install prompt is shown when nothing is installed (new template)');

			this.server.storageAppsNotInstalled = true;
			this.page = 'edit';
			setupData(this.server);
			const template = await this.store.findRecord('document-template', 1);
			template.set('attachments', [this.attachment]);
			this.model = template;

			await renderComponent();
			await click(`${SELECTORS.tab} [data-test-id="tab-2"]`);

			assert.ok(STORAGE_CONFIGURATION.isAppsListVisible, 'Install prompt is shown on edit flow when no storage apps are installed');
		});

		test('[test-id: 61821464] Storage app dropdown lists installed SharePoint and Google Drive when both are available', async function(assert) {
			assert.expect(3);
			stubCurrentAccount({ ...ESM_TEST_ACCOUNT, temp_features: ['esm_gdrive_integration'] });
			this.server.storageAppsBothInstalled = true;
			this.page = 'new';
			this.model = this.store.createRecord('document-template', { state: 'active' });

			await renderComponent();
			await click(`${SELECTORS.tab} [data-test-id="tab-2"]`);

			await STORAGE_CONFIGURATION.storageAppDropdown.trigger();
			assert.equal(STORAGE_CONFIGURATION.storageAppDropdown.options.length, 2, 'Dropdown lists each installed storage app');
			let combined = '';
			for (let i = 0; i < STORAGE_CONFIGURATION.storageAppDropdown.options.length; i++) {
				combined += STORAGE_CONFIGURATION.storageAppDropdown.options.objectAt(i).text;
			}
			assert.ok(combined.includes('SharePoint'), 'SharePoint is listed');
			assert.ok(combined.includes('Google Drive'), 'Google Drive is listed');
		});

		test('[test-id: 61821482] Insert Placeholder control appears after a storage app is selected', async function(assert) {
			assert.expect(1);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', {
				state: 'active',
				storageAppId: 697728,
				storageConfig: { storage_path: '' }
			});

			await renderComponent();
			await click(`${SELECTORS.tab} [data-test-id="tab-2"]`);

			assert.dom('.placeholder-textarea-container .insert-placeholder-button').exists('Insert Placeholder is available once storage is configured');
		});

		test('[test-id: 61821483] Placeholder panel opens from Insert Placeholder and closes via X', async function(assert) {
			assert.expect(2);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', {
				state: 'active',
				storageAppId: 697728,
				storageConfig: { storage_path: '' }
			});

			await renderComponent();
			await click(`${SELECTORS.tab} [data-test-id="tab-2"]`);

			await click('.placeholder-textarea-container .insert-placeholder-button');
			assert.dom('.placeholder-select-modal-container').exists('Floating placeholder panel opens');

			await click('[data-test-id="placeholder-select-close"]');
			assert.dom('.placeholder-select-modal-container').doesNotExist('Panel closes when X is used');
		});

		test('[test-id: 61821484] Hide placeholder toggles close the floating panel', async function(assert) {
			assert.expect(2);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', {
				state: 'active',
				storageAppId: 697728,
				storageConfig: { storage_path: '' }
			});

			await renderComponent();
			await click(`${SELECTORS.tab} [data-test-id="tab-2"]`);

			await click('.placeholder-textarea-container .insert-placeholder-button');
			assert.dom('.placeholder-select-modal-container').exists();

			await click('.placeholder-textarea-container .insert-placeholder-button');
			assert.dom('.placeholder-select-modal-container').doesNotExist('Toggling Hide placeholder closes the panel');
		});

		test('[test-id: 61821485] Placeholder panel lists default requester fields from storage-app-placeholder response', async function(assert) {
			assert.expect(6);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', {
				state: 'active',
				storageAppId: 697728,
				storageConfig: { storage_path: '' }
			});

			await renderComponent();
			await click(`${SELECTORS.tab} [data-test-id="tab-2"]`);

			await click('.placeholder-textarea-container .insert-placeholder-button');

			assert.dom('.placeholder-select-modal-container').includesText('First Name');
			assert.dom('.placeholder-select-modal-container').includesText('Last Name');
			assert.dom('.placeholder-select-modal-container').includesText('Title');
			assert.dom('.placeholder-select-modal-container').includesText('Email');
			assert.dom('.placeholder-select-modal-container').includesText('Name');
			assert.dom('.placeholder-select-modal-container').includesText('Reporting Manager');
		});

		test('[test-id: 61821486] Reporting Manager exposes nested Reporting Manager Email in dependent dropdown', async function(assert) {
			assert.expect(2);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', {
				state: 'active',
				storageAppId: 697728,
				storageConfig: { storage_path: '' }
			});

			await renderComponent();
			await click(`${SELECTORS.tab} [data-test-id="tab-2"]`);

			await click('.placeholder-textarea-container .insert-placeholder-button');

			const rows = document.querySelectorAll('.placeholder-select-modal-container .phs-item');
			let chevronBtn;
			rows.forEach((row) => {
				if (row.textContent.includes('Reporting Manager') && row.querySelector('.dropdown-btn')) {
					chevronBtn = row.querySelector('.dropdown-btn');
				}
			});
			assert.ok(chevronBtn, 'Reporting Manager row has nested placeholder control');
			await click(chevronBtn);
			assert.dom('[data-test-id="email-placeholder-dropdown-list"] .nested-list').includesText('Reporting Manager Email');
		});

		test('[test-id: 61821487] Custom single-line requester field appears in placeholder panel', async function(assert) {
			assert.expect(1);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', {
				state: 'active',
				storageAppId: 697728,
				storageConfig: { storage_path: '' }
			});

			await renderComponent();
			await click(`${SELECTORS.tab} [data-test-id="tab-2"]`);

			await click('.placeholder-textarea-container .insert-placeholder-button');

			assert.dom('.placeholder-select-modal-container').includesText('Custom single-line');
		});

		test('[test-id: 61821488] Typing {{ opens inline suggestions with at least five entries', async function(assert) {
			assert.expect(2);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', {
				state: 'active',
				storageAppId: 697728,
				storageConfig: { storage_path: '' }
			});

			await renderComponent();
			await click(`${SELECTORS.tab} [data-test-id="tab-2"]`);

			await focus('#placeholder-textarea');
			await fillIn('#placeholder-textarea', '{{');
			await waitPlaceholderDebounce();

			assert.ok(STORAGE_CONFIGURATION.storagePathTextarea.isDropdownVisible, 'Dropdown appears after typing {{');
			assert.ok(
				document.querySelectorAll('.placeholder-textarea-dropdown li').length >= 5,
				'At least five placeholder suggestions are offered'
			);
		});

		test('[test-id: 61821489] Keyboard navigation in {{ dropdown: ArrowDown, Enter to select; Escape closes', async function(assert) {
			assert.expect(4);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', {
				state: 'active',
				storageAppId: 697728,
				storageConfig: { storage_path: '' }
			});

			await renderComponent();
			await click(`${SELECTORS.tab} [data-test-id="tab-2"]`);

			await focus('#placeholder-textarea');
			await fillIn('#placeholder-textarea', '{{ticket');
			await waitPlaceholderDebounce();

			await triggerKeyEvent('#placeholder-textarea', 'keydown', 'ArrowDown');
			await triggerKeyEvent('#placeholder-textarea', 'keydown', 'Enter');

			const path = this.model.storageConfig.storage_path || '';
			assert.ok(path.includes('{{'), 'Path contains an opening placeholder');
			assert.ok(path.includes('ticket'), 'Path contains ticket-related placeholder content');

			await fillIn('#placeholder-textarea', '{{');
			await waitPlaceholderDebounce();
			assert.ok(STORAGE_CONFIGURATION.storagePathTextarea.isDropdownVisible);

			await triggerKeyEvent('#placeholder-textarea', 'keydown', 'Escape');
			assert.notOk(STORAGE_CONFIGURATION.storagePathTextarea.isDropdownVisible, 'Escape dismisses suggestions');
		});

		test('[test-id: 61821490] Partial text after {{ filters placeholder suggestions', async function(assert) {
			assert.expect(2);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', {
				state: 'active',
				storageAppId: 697728,
				storageConfig: { storage_path: '' }
			});

			await renderComponent();
			await click(`${SELECTORS.tab} [data-test-id="tab-2"]`);

			await focus('#placeholder-textarea');
			await fillIn('#placeholder-textarea', '{{requested_for');
			await waitPlaceholderDebounce();

			const items = [...document.querySelectorAll('.placeholder-textarea-dropdown li')];
			assert.ok(items.length > 0, 'Filtered list is non-empty');
			assert.ok(
				items.some((li) => li.textContent.toLowerCase().includes('requested_for')),
				'At least one suggestion matches the partial filter'
			);
		});

		test('[test-id: 61821472] Storage path helper uses error styling then returns to neutral hint when path becomes valid', async function(assert) {
			assert.expect(3);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', { state: 'active' });

			await renderComponent();
			await DOC_TEMPLATE_FORM_PAGE.fillName('Storage path validation doc');
			await addAttachment();
			await settled();

			this.model.setProperties({ storageAppId: 697728, storageConfig: { storage_path: '{{not_a_real_placeholder}}' } });
			await click(SELECTORS.submit);
			assert.ok(STORAGE_CONFIGURATION.storagePathTextarea.isErrorVisible, 'Invalid path shows error styling');

			await fillIn('#placeholder-textarea', 'folder/{{ticket.requester.email}}');
			await blur('#placeholder-textarea');

			assert.notOk(STORAGE_CONFIGURATION.storagePathTextarea.isErrorVisible, 'Error styling clears for a supported placeholder path');
			assert.ok(
				STORAGE_CONFIGURATION.storagePathTextarea.hintText.includes(this.intl.t('fs.module_admin.document_templates.storage_configuration.storage_path_hint')),
				'Default hint copy returns after the path is valid'
			);
		});

		test('[test-id: 61821527] Invalid storage path error surfaces disallowed characters in the helper', async function(assert) {
			assert.expect(2);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', { state: 'active' });

			await renderComponent();
			await DOC_TEMPLATE_FORM_PAGE.fillName('Invalid chars doc');
			await addAttachment();
			await settled();

			this.model.setProperties({ storageAppId: 697728, storageConfig: { storage_path: 'bad|name' } });
			await click(SELECTORS.submit);

			const hint = document.querySelector('.storage-configuration-content .placeholder-textarea-hint.error')?.textContent || '';
			assert.ok(hint.includes('('), 'Error helper includes character list open paren');
			assert.ok(hint.includes(')'), 'Error helper includes character list close paren');
		});

		test('[test-id: 61821501] Script-like characters in storage path are rejected by validation (not accepted as a valid path)', async function(assert) {
			assert.expect(1);
			this.page = 'new';
			this.model = this.store.createRecord('document-template', { state: 'active' });

			await renderComponent();
			await DOC_TEMPLATE_FORM_PAGE.fillName('XSS path doc');
			await addAttachment();
			await settled();

			this.model.setProperties({ storageAppId: 697728, storageConfig: { storage_path: '<script>alert(1)</script>' } });
			await click(SELECTORS.submit);

			assert.ok(STORAGE_CONFIGURATION.storagePathTextarea.isErrorVisible, 'Angle brackets are treated as invalid storage characters');
		});

		test('[test-id: 61821492] Static text combined with placeholders saves in storage_path payload', async function(assert) {
			assert.expect(1);
			let capturedPayload;
			this.server.post('/api/_/ws/:id/admin/document_templates', (schema, request) => {
				const body = JSON.parse(request.requestBody);
				capturedPayload = body.document_template ?? body;
				const id = schema.documentTemplates.length + 1;
				const template = { id, ...capturedPayload };
				schema.documentTemplates.create(template);
				return new Response(200, {}, { document_template: template });
			});

			this.page = 'new';
			this.model = this.store.createRecord('document-template', {
				state: 'active',
				storageAppId: 697728,
				storageConfig: { storage_path: 'static-{{ticket.requester.email}}-end' }
			});

			await renderComponent();
			await DOC_TEMPLATE_FORM_PAGE.fillName('Static and placeholders');
			await addAttachment();
			await settled();
			await click(SELECTORS.submit);

			assert.strictEqual(
				capturedPayload.storage_config?.storage_path,
				'static-{{ticket.requester.email}}-end',
				'Mixed static segments and placeholders persist'
			);
		});

		test('[test-id: 61821497] Requested For placeholder in storage path is accepted in save payload', async function(assert) {
			assert.expect(1);
			let capturedPayload;
			this.server.post('/api/_/ws/:id/admin/document_templates', (schema, request) => {
				const body = JSON.parse(request.requestBody);
				capturedPayload = body.document_template ?? body;
				const id = schema.documentTemplates.length + 1;
				const template = { id, ...capturedPayload };
				schema.documentTemplates.create(template);
				return new Response(200, {}, { document_template: template });
			});

			this.page = 'new';
			this.model = this.store.createRecord('document-template', {
				state: 'active',
				storageAppId: 697728,
				storageConfig: { storage_path: 'hr/{{requested_for.email}}' }
			});

			await renderComponent();
			await DOC_TEMPLATE_FORM_PAGE.fillName('Requested For path');
			await addAttachment();
			await settled();
			await click(SELECTORS.submit);

			assert.strictEqual(
				capturedPayload.storage_config?.storage_path,
				'hr/{{requested_for.email}}',
				'Requested For placeholder is stored for resolution at request time'
			);
		});

		test('[test-id: 61821498] Number-type requester placeholder in storage path is accepted as a string segment', async function(assert) {
			assert.expect(1);
			let capturedPayload;
			this.server.post('/api/_/ws/:id/admin/document_templates', (schema, request) => {
				const body = JSON.parse(request.requestBody);
				capturedPayload = body.document_template ?? body;
				const id = schema.documentTemplates.length + 1;
				const template = { id, ...capturedPayload };
				schema.documentTemplates.create(template);
				return new Response(200, {}, { document_template: template });
			});

			this.page = 'new';
			this.model = this.store.createRecord('document-template', {
				state: 'active',
				storageAppId: 697728,
				storageConfig: { storage_path: 'nums/{{ticket.requester.custom_number}}' }
			});

			await renderComponent();
			await DOC_TEMPLATE_FORM_PAGE.fillName('Number placeholder path');
			await addAttachment();
			await settled();
			await click(SELECTORS.submit);

			assert.strictEqual(
				capturedPayload.storage_config?.storage_path,
				'nums/{{ticket.requester.custom_number}}',
				'Number field placeholder is serialized as part of the path string'
			);
		});

		test('[test-id: 61821491] Inserting multiple placeholders from the panel into the path persists on save', async function(assert) {
			assert.expect(2);
			let capturedPayload;
			this.server.post('/api/_/ws/:id/admin/document_templates', (schema, request) => {
				const body = JSON.parse(request.requestBody);
				capturedPayload = body.document_template ?? body;
				const id = schema.documentTemplates.length + 1;
				const template = { id, ...capturedPayload };
				schema.documentTemplates.create(template);
				return new Response(200, {}, { document_template: template });
			});

			this.page = 'new';
			this.model = this.store.createRecord('document-template', {
				state: 'active',
				storageAppId: 697728,
				storageConfig: { storage_path: '' }
			});

			await renderComponent();
			await DOC_TEMPLATE_FORM_PAGE.fillName('Multi placeholder path');
			await addAttachment();
			await settled();

			await click(`${SELECTORS.tab} [data-test-id="tab-2"]`);

			await focus('#placeholder-textarea');
			await click('.placeholder-textarea-container .insert-placeholder-button');
			const buttons = document.querySelectorAll('.placeholder-select-modal-container [data-test-id="btn-placeholder"]');
			assert.ok(buttons.length >= 2, 'Panel exposes at least two insertable placeholders');
			await click(buttons[0]);
			await click(buttons[1]);

			await click(SELECTORS.submit);

			const path = capturedPayload.storage_config?.storage_path || '';
			const openBraces = (path.match(/\{\{/g) || []).length;
			assert.ok(openBraces >= 2, 'Multiple placeholders from the panel are present in the saved path');
		});
	})

	test('should create document template with placeholder fields', async function(assert) {
		assert.expect(4);
		stubCurrentAccount({ ...ESM_TEST_ACCOUNT, temp_features: ['esm_doc_list_view'] });
		let successToastrSpy = spyFlashMessage("success");

		this.server.db.itilAttachments.remove();

		this.page = 'new';
		this.model = createActiveDocument(this.server, this.store);

		await renderComponent();

		await DOC_TEMPLATE_FORM_PAGE.fillName('Document with placeholder fields');

		await addAttachment();

		await selectPlaceholderTypes({
			'current.date': 'date_time',
			'bank_address': 'paragraph',
			'employee.name': 'dropdown',
			'employee.salary': 'number',
			'purpose': 'dropdown'
		});

		await DOC_TEMPLATE_FORM_PAGE.setOrUnsetPlaceholderAsMandatory('current.date', false);

		await click(SELECTORS.submit);

		assert.ok(DOC_TEMPLATE_FORM_PAGE.isDropdownChoicesErrorVisible('employee.name'), 'Employee Name dropdown choices error message should be visible');
		assert.ok(DOC_TEMPLATE_FORM_PAGE.isDropdownChoicesErrorVisible('purpose'), 'Purpose dropdown choices error message should be visible');

		await DOC_TEMPLATE_FORM_PAGE.clickConfigureDropdownChoicesButton('employee.name');

		await selectPlaceholderTypes({'employee.name': 'text'});

		assert.notOk(DOC_TEMPLATE_FORM_PAGE.placeholderDataTypeChangeModal.isVisible, 'Placeholder data type change modal is not displayed');

		await selectPlaceholderTypes({'purpose': 'text'});

		await DOC_TEMPLATE_FORM_PAGE.deleteDocumentOnTicketDeleteCheckbox();

		await click(SELECTORS.submit);

		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.new_template_success'))
		);
	});


	test('should create document template with default field type', async function(assert) {
		assert.expect(3);
		stubCurrentAccount({ ...ESM_TEST_ACCOUNT, temp_features: ['esm_doc_list_view'] });
		let successToastrSpy = spyFlashMessage("success");
		this.server.db.itilAttachments.remove();
		this.page = 'new';
		this.model = this.store.createRecord('document-template', { state: 'active' });

		await renderComponent();

		await DOC_TEMPLATE_FORM_PAGE.fillName('Document with default field type');

		await addAttachment();

		await click(SELECTORS.submit);

		assert.ok(DOC_TEMPLATE_FORM_PAGE.emptyDataTypeWarningModal.isVisible, 'Empty data type warning modal is displayed');
		await DOC_TEMPLATE_FORM_PAGE.emptyDataTypeWarningModal.cancelButton();

		await click(SELECTORS.submit);
		assert.ok(DOC_TEMPLATE_FORM_PAGE.emptyDataTypeWarningModal.isVisible, 'Empty data type warning modal is displayed again');
		await DOC_TEMPLATE_FORM_PAGE.emptyDataTypeWarningModal.proceedButton();

		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.new_template_success'))
		);
	});


	test('should update document template with changed field type', async function(assert) {
		assert.expect(7);
		stubCurrentAccount({ ...ESM_TEST_ACCOUNT, temp_features: ['esm_doc_list_view'] });
		let successToastrSpy = spyFlashMessage("success");
		this.page = 'edit';

		setupTemplateData(this.server);

		let template = await this.store.findRecord('document-template', 1);
		let attachment = this.attachment;
		template.set('attachments', [attachment]);
		this.model = template;

		await renderComponent();

		await selectPlaceholderTypes({'employee.name': 'text'});

		assert.ok(DOC_TEMPLATE_FORM_PAGE.placeholderDataTypeChangeModal.isVisible, 'Placeholder data type change modal is displayed');
		await DOC_TEMPLATE_FORM_PAGE.placeholderDataTypeChangeModal.cancelButton();

		assert.equal(DOC_TEMPLATE_FORM_PAGE.getSelectedDataTypeByFieldName('employee.name'), this.intl.t('fs.form.data_type.dropdown'), 'Employee Name dropdown selected option is dropdown');

		await selectPlaceholderTypes({'employee.name': 'text'});
		assert.ok(DOC_TEMPLATE_FORM_PAGE.placeholderDataTypeChangeModal.isVisible, 'Placeholder data type change modal is displayed again');
		await DOC_TEMPLATE_FORM_PAGE.placeholderDataTypeChangeModal.proceedButton();
		assert.equal(DOC_TEMPLATE_FORM_PAGE.getSelectedDataTypeByFieldName('employee.name'), this.intl.t('fs.form.data_type.single_line_text'), 'Employee Name dropdown selected option is single line text');

		await selectPlaceholderTypes({'purpose': 'text'});
		assert.ok(DOC_TEMPLATE_FORM_PAGE.placeholderDataTypeChangeModal.isVisible, 'Placeholder data type change modal is displayed again');
		await DOC_TEMPLATE_FORM_PAGE.placeholderDataTypeChangeModal.proceedButton();

		assert.equal(DOC_TEMPLATE_FORM_PAGE.getSelectedDataTypeByFieldName('purpose'), this.intl.t('fs.form.data_type.single_line_text'), 'Purpose dropdown selected option is single line text');

		await click(SELECTORS.submit);
		assert.ok(successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.edit_template_success')), 'Success toast is called');
	});

	test('should update document template with updated placeholder list', async function(assert) {
		assert.expect(4);
		stubCurrentAccount({ ...ESM_TEST_ACCOUNT, temp_features: ['esm_doc_list_view'] });
		let successToastrSpy = spyFlashMessage("success");
		this.page = 'edit';

		setupTemplateData(this.server);

		let template = await this.store.findRecord('document-template', 1);
		let attachment = this.attachment;
		template.set('attachments', [attachment]);
		this.model = template;
		this.model.srLinked = true;

		await renderComponent();

		await DOC_TEMPLATE_FORM_PAGE.removeAttachment();
		await DOC_TEMPLATE_FORM_PAGE.confirmModalPrimaryBtn();

		assert.notOk(DOC_TEMPLATE_FORM_PAGE.isPlaceholderFieldsListVisible, 'Placeholder fields list is not visible');

		this.server.sendUpdatedPlaceholderList = true;
		
		await addAttachment();
		await settled();

		assert.ok(DOC_TEMPLATE_FORM_PAGE.isPlaceholderFieldsListVisible, 'Placeholder fields list is visible');

		await selectPlaceholderTypes({'employee.department': 'text'});

		await click(SELECTORS.submit);

		assert.ok(DOC_TEMPLATE_FORM_PAGE.placeholderChangeModal.isVisible, 'Placeholder change modal is displayed');
		await DOC_TEMPLATE_FORM_PAGE.placeholderChangeModal.confirmButton();

		assert.ok(successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.edit_template_success')), 'Success toast is called');
	});

	// React component event callback tests
	module('Placeholder List Component Methods', function() {
		test('eventLifecycleCallback stores messagePort on componentMounted action', function(assert) {
			const component = createPlaceholderListInstance(this.owner);
			const mockMessagePort = { postMessage: () => {} };

			// Call eventLifecycleCallback with componentMounted action
			component.eventLifecycleCallback({ action: LIFECYCLE_EVENTS.componentMounted }, mockMessagePort);

			assert.strictEqual(component.messagePort, mockMessagePort, 'messagePort is stored');
		});

		test('eventLifecycleCallback does not store messagePort for other actions', function(assert) {
			const component = createPlaceholderListInstance(this.owner);
			const mockMessagePort = { postMessage: () => {} };

			component.eventLifecycleCallback({ action: 'otherAction' }, mockMessagePort);

			assert.strictEqual(component.messagePort, undefined, 'messagePort is not stored for other actions');
		});

		test('getDeletedChoicesIds returns IDs of deleted choices', function(assert) {
			const component = createPlaceholderListInstance(this.owner);
			
			component.currentSelectedDropdown = {
				choices: [
					{ id: 'c1', value: 'Option 1' },
					{ id: 'c2', value: 'Option 2' },
					{ id: 'c3', value: 'Option 3' }
				]
			};
			
			const result = component.getDeletedChoicesIds({
				choices: [{ id: 'c1', value: 'Option 1' }, { id: 'c3', value: 'Option 3' }]
			});
			
			assert.deepEqual(result, ['c2'], 'Returns c2 as deleted');
		});

		test('getDeletedChoicesIds ignores choices without id', function(assert) {
			const component = createPlaceholderListInstance(this.owner);
			
			component.currentSelectedDropdown = {
				choices: [
					{ id: 'c1', value: 'Option 1' },
					{ value: 'No ID Option' }
				]
			};
			
			const result = component.getDeletedChoicesIds({
				choices: [{ value: 'No ID Option' }]
			});
			
			assert.deepEqual(result, ['c1'], 'Only returns c1, ignores choice without id');
		});

		test('onSaveConfigureDropdownChoices saves dropdown choices', function(assert) {
			const modalSchema = { form: { deleted_field_ids: [] } };
			const component = createPlaceholderListInstance(this.owner, { modalSchema });

			component.openConfigureDropdownChoicesPanel = true;
			component.currentSelectedDropdown = {
				_id: '1',
				type: 'dropdown',
				choices: [{ id: 'c1', value: 'Old' }],
				fieldOptions: { old: 'data' }
			};
			component.messagePort = { postMessage: () => {} };
			
			component.onSaveConfigureDropdownChoices({
				type: 'dropdown',
				choices: [{ id: 'c1', value: 'Option 1' }, { value: 'New' }]
			});
			
			assert.strictEqual(component.currentSelectedDropdown.type, 'dropdown', 'Type is dropdown');
			assert.strictEqual(component.currentSelectedDropdown.choices.length, 2, 'Has 2 choices');
			assert.deepEqual(component.currentSelectedDropdown.fieldOptions, {}, 'fieldOptions reset');
			assert.false(component.openConfigureDropdownChoicesPanel, 'Panel closed');
		});

		test('onSaveConfigureDropdownChoices saves lookup configuration', function(assert) {
			const modalSchema = { form: { deleted_field_ids: [] } };
			const component = createPlaceholderListInstance(this.owner, { modalSchema });

			component.openConfigureDropdownChoicesPanel = true;
			component.currentSelectedDropdown = {
				_id: '1',
				type: 'dropdown',
				choices: [],
				fieldOptions: {}
			};
			component.messagePort = { postMessage: () => {} };
			
			component.onSaveConfigureDropdownChoices({
				type: 'lookup',
				selectedDataSource: 'employees',
				selectedDisplayValue: 'name'
			});
			
			assert.strictEqual(component.currentSelectedDropdown.type, 'lookup', 'Type is lookup');
			assert.strictEqual(component.currentSelectedDropdown.fieldOptions.data_source, 'employees', 'Data source set');
			assert.strictEqual(component.currentSelectedDropdown.fieldOptions.display_attribute, 'name', 'Display attribute set');
			assert.deepEqual(component.currentSelectedDropdown.choices, [], 'Choices cleared');
		});

		test('onSaveConfigureDropdownChoices adds field to deleted_field_ids when type changes', function(assert) {
			const modalSchema = { form: { deleted_field_ids: [] } };
			const component = createPlaceholderListInstance(this.owner, { modalSchema });

			component.openConfigureDropdownChoicesPanel = true;
			component.currentSelectedDropdown = {
				_id: 'existing-id',
				type: 'dropdown',
				choices: [],
				fieldOptions: {}
			};
			component.messagePort = { postMessage: () => {} };
			
			component.onSaveConfigureDropdownChoices({
				type: 'lookup',
				selectedDataSource: 'employees',
				selectedDisplayValue: 'name'
			});
			
			assert.ok(modalSchema.form.deleted_field_ids.includes('existing-id'), 'Field ID added to deleted_field_ids');
		});

		test('closeConfigureDropdownChoicesPanel closes panel and updates React props', function(assert) {
			const component = createPlaceholderListInstance(this.owner);

			component.openConfigureDropdownChoicesPanel = true;
			let postMessageCalled = false;
			component.messagePort = { postMessage: () => { postMessageCalled = true; } };
			
			component.closeConfigureDropdownChoicesPanel();
			
			assert.false(component.openConfigureDropdownChoicesPanel, 'Panel closed');
			assert.true(postMessageCalled, 'postMessage called');
		});

		test('updateReactComponentProps sends message via messagePort', function(assert) {
			const component = createPlaceholderListInstance(this.owner);

			component.openConfigureDropdownChoicesPanel = true;
			component.dropdownChoicesData = { label: 'test', choices: [], fieldOptions: {} };
			
			let capturedMessage = null;
			component.messagePort = { postMessage: (msg) => { capturedMessage = msg; } };
			
			component.updateReactComponentProps();
			
			assert.strictEqual(capturedMessage.action, 'updateFieldData', 'Action is correct');
			assert.true(capturedMessage.payload.isOpen, 'isOpen is true');
		});

		test('updateReactComponentProps handles missing messagePort', function(assert) {
			const component = createPlaceholderListInstance(this.owner);

			component.messagePort = null;

			// Should not throw
			component.updateReactComponentProps();

			assert.ok(true, 'Does not throw when messagePort is null');
		});
	});

});

