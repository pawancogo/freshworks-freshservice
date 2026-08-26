import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render, click, settled, waitFor, fillIn,findAll } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { tick } from 'freshservice/tests/lib/utils';
import workspace from "freshservice/utils/workspace";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import Response from "ember-cli-mirage/response";
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import EMAIL_CONFIGS from "freshservice/mirage/fixtures/email-configs";
import tickets from "freshservice/mirage/fixtures/tickets";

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

/** Always returned by reply-template Mirage; ticket link uses it only when multi-portal flags match. */
const REPLY_TEMPLATE_RESOLVED_PORTAL_URL = 'https://portal.example.test';
const EXPECTED_PORTAL_TICKET_LINK = `${REPLY_TEMPLATE_RESOLVED_PORTAL_URL}/a/tickets/13`;
const REPLY_BODY_SELECTOR = '[data-test-field-name="body"] .fr-element';

const SELECTORS = {
	sendDocBtn: '.ember-modal-footer [data-test-id="send-doc-btn"]',
	previewBtn: '.ember-modal-footer [data-test-id="preview-btn"]',
	backToEditBtn: '[data-test-id="back-to-edit"]',
	sendDocumentImmediately: '.ember-modal-footer [data-test-id="send-document"]',
	sendDocumentWithCustomEmail: '.ember-modal-footer [data-test-id="send-custom-email"]',
	sendDocumentScreen: '[data-test-id="send-doc-wrapper"]',
	sendDropdownTrigger: '.send-dropdown-trigger',
	tabsContainer: '.gen-doc-modal .tabs-container',
	tabs: '.gen-doc-modal .tabs-container .tab',
	pdfPreviewContainer: '.document-preview .pdfjs-pdf-viewer-container'
};

module('Integration | Component | module-tickets/details/generate-document/component', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(async function(assert) {
		this.server.loadFixtures('tickets', 'requested-items', 'requesters');
		this.server.allEmailConfigs = true;
		this.server.get('/api/_/tickets/:id/reply-template', () => {
			return new Response(200, {}, {
				reply_template: {
					cc_emails: [],
					bcc_emails: [
						'bcc01@yopmail.com',
						'test@gmail.com'
					],
					quoted_text: '',
					template: '<p>Hi new agent,<br><br>Ticket: https://esmnew19.freshesm.com/a/tickets/207<br></p>',
					show_survey_monkey: false,
					show_satisfaction_survey: false,
					resolved_portal_url: REPLY_TEMPLATE_RESOLVED_PORTAL_URL,
				},
				meta: {
					signature: '<p>Aaru Samy</p><p>Deputy Commissioner of Police</p><p>Tirunalveli City</p>\n'
				}
			});
		})

		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubRouter();

		set(this, 'store', this.owner.lookup('service:store'));
		this.intl = this.owner.lookup('service:intl');
		set(this, 'currentAccount', this.owner.lookup('service:current-account'));
		set(this, 'currentUser', this.owner.lookup('service:current-user'));
		this.router = this.owner.lookup('service:router');

		set(this, 'sinon', getSinonContext());
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');

		this.store.pushPayload(workspaceListData);
		await this.store.findAll('workspace');
		let wsRecord = this.store.peekRecord('workspace', 8);
		this.server.create('workspace', { id: 8, name: wsRecord.name });
		this.serviceRequest = await this.store.findRecord('ticket', 13);
		this.requester = await this.store.findRecord('requester', 1);
		this.serviceRequest.set('requester', this.requester);
		this.serviceRequest.set('workspaceId', 8);
		this.reqItem = await this.store.findRecord('requested-item', 11);
		this.reqItem.set('ticket', this.serviceRequest);
		this.openGenerateDocumentModal = true;
		this.canUpdateStage = true;

		this.closeGenerateDocumentModal = () => {
			assert.ok('Close generate document modal is called');
		}
		this.viewMode = false;
		this.refreshSignatureStatus = () => {
			assert.ok('The refresh status method is invoked to display the signature status');
		}
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleTickets::Details::GenerateDocument
				@showGenerateDocumentModal = {{this.openGenerateDocumentModal}}
				@reqItem                   = {{this.reqItem}}
				@serviceRequest            = {{this.serviceRequest}}
				@closeAction               = {{this.closeGenerateDocumentModal}}
				@canUpdateStage            = {{this.canUpdateStage}}
				@isSignedDocRequest        = {{this.isSignedDocRequest}}
				@viewMode                  = {{this.viewMode}}
				@refreshSignatureStatus    = {{this.refreshSignatureStatus}}
				@activeRequestedDocument   = {{this.activeRequestedDocument}}
				@esignProvider             = {{this.esignProvider}}
			/>
		`);
	}

	module('reply template ticket link url', function () {
		async function openSendCustomEmailReplyEditor() {
			await renderComponent();
			await click(SELECTORS.previewBtn);
			await click(SELECTORS.sendDropdownTrigger);
			await click(SELECTORS.sendDocumentWithCustomEmail);
			await waitFor(REPLY_BODY_SELECTOR);
		}

		test('uses origin ticket link when multiple_portals_itsm, esm_multiple_portals_itsm, and msp_plugin are all off', async function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				...ESM_TEST_ACCOUNT,
				features: [],
				temp_features: [],
			});

			await openSendCustomEmailReplyEditor();
			assert
				.dom(REPLY_BODY_SELECTOR)
				.hasTextContaining(
					`${window.location.origin}/a/tickets/13`,
					'reply body contains origin ticket link when portal flags and msp are off'
				);
			this.server.allEmailConfigs = false;
		});

		test('uses origin ticket link when multiple_portals_itsm is false', async function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				...ESM_TEST_ACCOUNT,
				features: [],
				temp_features: ['esm_multiple_portals_itsm'],
			});

			await openSendCustomEmailReplyEditor();
			assert
				.dom(REPLY_BODY_SELECTOR)
				.hasTextContaining(
					`${window.location.origin}/a/tickets/13`,
					'reply body contains origin ticket link when multiple_portals_itsm is off'
				);
			this.server.allEmailConfigs = false;
		});

		test('uses origin ticket link when esm_multiple_portals_itsm temp feature is false', async function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				...ESM_TEST_ACCOUNT,
				features: ['multiple_portals_itsm'],
				temp_features: [],
			});

			await openSendCustomEmailReplyEditor();
			assert
				.dom(REPLY_BODY_SELECTOR)
				.hasTextContaining(
					`${window.location.origin}/a/tickets/13`,
					'reply body contains origin ticket link when esm_multiple_portals_itsm is off'
				);
			this.server.allEmailConfigs = false;
		});

		test('uses origin ticket link when msp_plugin is true', async function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				...ESM_TEST_ACCOUNT,
				features: ['multiple_portals_itsm', 'msp_plugin'],
				temp_features: ['esm_multiple_portals_itsm'],
			});

			await openSendCustomEmailReplyEditor();
			assert
				.dom(REPLY_BODY_SELECTOR)
				.hasTextContaining(
					`${window.location.origin}/a/tickets/13`,
					'reply body contains origin ticket link when msp_plugin is on'
				);
			this.server.allEmailConfigs = false;
		});

		test('uses resolved portal ticket link when multiple_portals_itsm, esm_multiple_portals_itsm, and not msp_plugin', async function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				...ESM_TEST_ACCOUNT,
				features: ['multiple_portals_itsm'],
				temp_features: ['esm_multiple_portals_itsm'],
			});

			await openSendCustomEmailReplyEditor();
			assert
				.dom(REPLY_BODY_SELECTOR)
				.hasTextContaining(
					EXPECTED_PORTAL_TICKET_LINK,
					'reply body contains portal ticket link'
				);
			this.server.allEmailConfigs = false;
		});
	});

	test('Placeholder mapping and document generation flow', async function(assert) {
		await renderComponent();
		assert.dom('[data-test-id="page-title"]').hasText(this.intl.t('fs.module_admin.document_templates.generate_document'));
		assert.dom('[data-test-id="mapping-form"] [formserv-field-name]').exists({count: 6}, '6 form fields are displayed');
		assert.dom('[data-test-id="document-preview"]').exists('Document preview is shown');

		assert.dom('[data-test-id="mapping-form"] [labeltext="{{list_of_assets}}"]').hasAttribute('disabled', '', 'Table type palceholder is disabled in preview');
		assert.dom('[data-test-id="mapping-form"] [labeltext="{{list_of_assets}}"]').hasValue('Assigned assets table data', 'display_lable is shown');
		assert.dom('[data-test-id="mapping-form"] [labeltext="{{list_of_assets}}"] ~ [data-test-id="form-hint"]').hasText(this.intl.t('fs.module_admin.document_templates.table_placeholder_not_editable'), 'Disabled hint is shown');

		assert.dom('.ember-modal-footer [data-test-id="cancel-btn"]').hasText(this.intl.t('fs.common.cancel'));
		assert.dom(SELECTORS.previewBtn).hasText(this.intl.t('fs.module_admin.document_templates.update_preview'));

		await click(SELECTORS.previewBtn);

		assert.dom(SELECTORS.sendDocumentImmediately).hasNoAttribute('disabled', 'Generate button is enabled');
		await click(SELECTORS.sendDropdownTrigger);
		await click(SELECTORS.sendDocumentWithCustomEmail);
		assert.dom('[data-test-id="send-doc-wrapper"] .title').hasText(this.intl.t('fs.form.button.send_custom_email'));

		assert.dom('[data-test-id="generated-doc-section"] svg').hasClass('pdf-icon')
		assert.dom('[data-test-id="file-title"]').hasText('sample.pdf')
		assert.dom('[data-test-id="reply-editor-label"]').hasText(this.intl.t('fs.module_admin.document_templates.customize_email'))
		await waitFor('[data-test-field-name="body"] .fr-element');
		assert.dom('[data-test-field-name="body"] .fr-element').hasTextContaining(this.intl.t('fs.module_admin.document_templates.reply_template', {
			requesterName: this.requester.name,
			signature: 'Aaru SamyDeputy Commissioner of PoliceTirunalveli City\n',
			ticketLink: `${window.location.origin}/a/tickets/13`
		}), 'Placeholder msg is shown');

		assert.dom(SELECTORS.backToEditBtn).hasText(this.intl.t('fs.common.back'));
		assert.dom('.ember-modal-footer [data-test-id="cancel-btn"]').hasText(this.intl.t('fs.common.cancel'));
		assert.dom(SELECTORS.sendDocBtn).hasText(this.intl.t('fs.form.button.send'));

		await click(SELECTORS.backToEditBtn);
		assert.dom('.gen-doc-form').exists('The page is navigated to the form view');

		await fillIn('[labeltext="{{purpose}}"]', '');
		await click(SELECTORS.previewBtn);
		assert.dom('[labeltext="{{purpose}}"] ~ div > .form-field--errors').hasText('This field can\'t be blank');
		await fillIn('[labeltext="{{purpose}}"]', 'this is a test');

		await click(SELECTORS.previewBtn);

		await click(SELECTORS.sendDropdownTrigger);
		await click(SELECTORS.sendDocumentWithCustomEmail);

		await click('[data-test-id="show-cc-btn"]');
		assert.dom('[data-test-id="cc-field"]').exists('CC field is shown');

		await click('[data-test-id="clear-cc-btn"]');
		assert.dom('[data-test-id="cc-field"]').doesNotExist('CC field is not shown');

		await click('[data-test-id="show-cc-btn"]');
		await FormFields.autocompleteSelectMultiple('ccEmails', 'fs', '0');
		await settled();

		assert.dom('[data-test-id="bcc-field"]').exists('BCC field is shown');

		await click('[data-test-id="clear-bcc-btn"]');
		assert.dom('[data-test-id="bcc-field"]').doesNotExist('BCC field is hidden');

		await click('[data-test-id="show-bcc-btn"]');
		await FormFields.autocompleteSelectMultiple('bccEmails', 'fs', '0');
		await settled();

		await fillIn('.fr-element.fr-view', '');
		let errorToastrSpy = spyFlashMessage("danger");

		await click(SELECTORS.sendDocBtn)
		assert.ok(
			errorToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.reply_mandatory')),
			'Error toaster is shown'
		);

		await fillIn('.fr-element.fr-view', 'This is a sample message');

		let successToastrSpy = spyFlashMessage("success");
		await click(SELECTORS.sendDocBtn);
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.document_generated_and_sent'))
		);
		this.server.allEmailConfigs = false;
	});


	test('Esign flow with document and signature placeholder mapping',  async function(assert) {
		assert.expect(22);
		this.server.isEsignConfigured = true;
		this.isSignedDocRequest       = true;
		this.server.post('/api/_/catalog/requested_items/11/signature-requests', (schema, request) => {
			const parsedRequest = JSON.parse(request.requestBody);
			const expectedEmailMeta = {
				"title": "t:fs.module_admin.document_templates.signing_email_title_subject:()",
				"subject": "t:fs.module_admin.document_templates.signing_email_title_subject:()",
				"message": "t:fs.module_admin.document_templates.signing_mail_content:(\"name\":\"Support\")"
			}
			assert.deepEqual(parsedRequest.email_meta, expectedEmailMeta, 'Email meta is right');
			assert.equal(parsedRequest.reqItemId, '11', 'requester id is correct');
			const expectedSignatureMeta = [
				{
					"name": "Name 1",
					"email_address": "fs.automation77@gmail.com",
					"label": "Sign1",
					"order": 0
				},
				{
					"name": "Name 2",
					"email_address": "fsautomation2@freshservice.com",
					"label": "Sign2",
					"order": 1
				}
			];
			assert.deepEqual(parsedRequest.signature_meta, expectedSignatureMeta, 'Signature meta is correct');
			const requesterNote = parsedRequest.requester_note_meta;
			assert.equal(requesterNote.body, `t:fs.module_admin.document_templates.reply_template:("requesterName":"Support","signature":"<p>Aaru Samy</p><p>Deputy Commissioner of Police</p><p>Tirunalveli City</p>\\n","ticketLink":"${window.location.origin}/a/tickets/13")`, 'Template body is right');
			assert.deepEqual(requesterNote.bcc_emails, ["bcc01@yopmail.com", "test@gmail.com"], "BCC Emails is right");
			return new Response(200, {}, {}); // Mock a 200 OK response
		});
		await renderComponent();

		assert.dom('[data-test-id="page-title"]').hasText(this.intl.t('fs.module_admin.document_templates.generate_document'));
		assert.dom('[data-test-id="signature-fields-form"]').exists('Signature fields form section is shown');
		assert.dom('[data-test-id="signature-fields-form"] [data-test-id="signature-banner"]:nth-of-type(1)').hasText('Sign1');
		assert.dom('[data-test-field-name="sign1SigneeName"]').containsText(this.intl.t('fs.module_admin.document_templates.signee_name'));
		assert.dom('[data-test-field-name="sign1SigneeEmail"]').containsText(this.intl.t('fs.module_admin.document_templates.signee_email'));

		assert.dom('[data-test-id="signature-fields-form"] [data-test-id="signature-banner"]:nth-of-type(3)').hasText('Sign2')
		assert.dom('[data-test-field-name="sign2SigneeName"]').containsText(this.intl.t('fs.module_admin.document_templates.signee_name'));
		assert.dom('[data-test-field-name="sign2SigneeEmail"]').containsText(this.intl.t('fs.module_admin.document_templates.signee_email'));

		assert.dom(SELECTORS.sendDocumentImmediately).hasText(this.intl.t('fs.module_admin.document_templates.generate_and_send_for_esign'));

		await waitFor('.pdfjs-pdf-viewer.all-pages-loaded', {timeout: 5000});
		assert.dom('.pdfjs-pdf-viewer.all-pages-loaded').exists('Signature preview is displayed');

		await click(SELECTORS.previewBtn);

		await click(SELECTORS.sendDropdownTrigger);
		await click(SELECTORS.sendDocumentWithCustomEmail);

		assert.dom('[data-test-id="email-editor-title"]').containsText(this.intl.t('fs.module_admin.document_templates.email_content_title'));
		assert.dom('[data-test-id="email-editor-desc"]').containsText(this.intl.t('fs.module_admin.document_templates.esign_provider_email_content'));
		assert.dom('[data-test-id="email-editor"] [data-test-field-name="emailReplyModel"] textarea').hasValue(this.intl.t('fs.module_admin.document_templates.signing_mail_content',  {name : "Support" }));

		assert.dom('[data-test-id="note-title"]').containsText(this.intl.t('fs.module_admin.document_templates.customize_email'));
		assert.dom('[data-test-id="note-desc"]').containsText(this.intl.t('fs.module_admin.document_templates.requester_note_desc'));

		let successToastrSpy = spyFlashMessage("success");
		await click(SELECTORS.sendDocBtn);
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.document_generated_and_sent_esign'))
		);

	});

	test('Esign Duplicate email validation',  async function(assert) {
		this.server.isEsignConfigured = true;
		this.server.useDuplicateEmail = true;
		this.isSignedDocRequest       = true;
		this.server.post('/api/_/catalog/requested_items/11/signature-requests', () => {
			return new Response(400, {}, {
				"description": "Validation failed",
				"errors": [
					{
						"field": "signature_requests",
						"message": "fs.automation77@gmail.com : Email has already been taken",
						"code": "invalid_value"
					}
				]
			}); // Mock a 400 error response
		});
		await renderComponent();

		await click(SELECTORS.previewBtn);

		await click(SELECTORS.sendDocumentImmediately);

		let errorToastrSpy = spyFlashMessage("danger");
		await click(SELECTORS.sendDocBtn);
		assert.ok(
			errorToastrSpy.calledWithExactly('fs.automation77@gmail.com : Email has already been taken')
		);

	});

	test('Placeholder mapping and document generation flow for non multiwork space account', async function (assert) {
		assert.expect(3);
		const NON_MULTI_WORKSPACE_ACCOUNT = {
			temp_features: [],
			isMultiWorkspaceMode: false,
			currentWorkspaceId: 8
		};
		stubCurrentAccount(NON_MULTI_WORKSPACE_ACCOUNT);
		await renderComponent();

		assert.dom('[data-test-id="document-preview"]').exists('Document preview is shown');

		await click(SELECTORS.previewBtn);

		assert.dom(SELECTORS.sendDocumentImmediately).hasNoAttribute('disabled', 'Generate button is enabled');
		await click(SELECTORS.sendDropdownTrigger);
		await click(SELECTORS.sendDocumentWithCustomEmail);
		await waitFor('[data-test-field-name="body"] .fr-element');
		assert.dom('[data-test-field-name="from-field"]').containsText(EMAIL_CONFIGS[1].reply_email);
		this.server.allEmailConfigs = false;
	});

	test('Check whether the loading of email config fails', async function(assert) {
		assert.expect(2);
		const NON_MULTIWORKSPACE_ACCOUNT = {
			temp_features: [],
			isMultiWorkspaceMode: false,
			currentWorkspaceId: 8
		};
		stubCurrentAccount(NON_MULTIWORKSPACE_ACCOUNT);
		this.server.serverError = true;
		let errorToastrSpy = spyFlashMessage("danger");
		await renderComponent();
		assert.dom('[data-test-id="document-preview"]').exists('Document preview is shown');

		assert.ok(
			errorToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong'))
		);
		this.server.serverError = false;
		this.server.allEmailConfigs = false;
	});

	test('Preloaded email config and generate document payload is sent properly', async function(assert) {
		assert.expect(13);
		const NON_MULTIWORKSPACE_ACCOUNT = {
			temp_features: [],
			isMultiWorkspaceMode: false,
			currentWorkspaceId: 8
		};
		stubCurrentAccount(NON_MULTIWORKSPACE_ACCOUNT);
		this.serviceRequest = await this.store.findRecord('ticket', 34);
		this.server.post('/api/_/tickets/34/reply-document', (schema, request) => {
			const parsedRequest = JSON.parse(request.requestBody);
			assert.equal(parsedRequest.body, `t:fs.module_admin.document_templates.reply_template:("requesterName":"req2 last","signature":"<p>Aaru Samy</p><p>Deputy Commissioner of Police</p><p>Tirunalveli City</p>\\n","ticketLink":"${window.location.origin}/a/tickets/34")`, "Template body is right");
			assert.deepEqual(parsedRequest.bcc_emails, ["bcc01@yopmail.com","test@gmail.com"], "BCC Emails is right");
			assert.deepEqual(parsedRequest.attachments, ["3"], "Attachment is right");
			assert.equal(parsedRequest.from_email, "\"Test Account\" <helpdesk@localhost.freshservice-dev.com>", 'From email is right');
			const docAttr = parsedRequest.requested_document_attributes
			assert.equal(docAttr.active, 1 , 'Doc active is right');
			assert.equal(docAttr.requested_item_id, "11" , 'Doc id is right');
			assert.equal(docAttr.template_id, "1" , 'Doc template id is right');
			return new Response(200, {}, {}); // Mock a 200 OK response
		});
		await this.store.pushPayload({ 'email_configs': [EMAIL_CONFIGS[1]] });
		await renderComponent();
		assert.dom('[data-test-id="document-preview"]').exists('Document preview is shown');

		await click(SELECTORS.previewBtn);

		assert.dom(SELECTORS.sendDocumentImmediately).hasNoAttribute('disabled', 'Generate button is enabled');
		await click(SELECTORS.sendDropdownTrigger);
		await click(SELECTORS.sendDocumentWithCustomEmail);
		await waitFor('[data-test-field-name="body"] .fr-element');
		assert.dom('[data-test-field-name="from-field"]').containsText(EMAIL_CONFIGS[1].reply_email);
		assert.dom('.to-field').containsText(tickets[30].from_email);
		const addBCCInput = findAll('[data-test-field-name="bccEmails"] .ember-power-select-multiple-option').map(e=> e.innerText.trim());
		assert.deepEqual(addBCCInput, [
			'bcc01@yopmail.com',
			'test@gmail.com'
		], 'bcc emails retrieved');
		await click(SELECTORS.sendDocBtn);
		this.server.allEmailConfigs = false;
	});

	test('Update stage failure catch', async function(assert) {
		assert.expect(4);
		let errorToastrSpy = spyFlashMessage("danger");

		await renderComponent();

		assert.dom('[data-test-id="document-preview"]').exists('Document preview is shown');

		await click(SELECTORS.previewBtn);

		assert.dom(SELECTORS.sendDocumentImmediately).hasNoAttribute('disabled', 'Generate button is enabled');
		await click(SELECTORS.sendDropdownTrigger);
		await click(SELECTORS.sendDocumentWithCustomEmail);
		await waitFor('[data-test-field-name="body"] .fr-element');
		this.server.serverError = true;
		await click(SELECTORS.sendDocBtn);
		assert.ok(
			errorToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong'))
		);
		this.server.serverError = false;
		this.server.allEmailConfigs = false;
	});

	test('should fetch preview on clicking back to edit', async function(assert) {
		this.server.sendPreviewCode = true;
		await renderComponent();
		await click(SELECTORS.previewBtn);
		await click(SELECTORS.sendDropdownTrigger);
		await click(SELECTORS.sendDocumentWithCustomEmail);
		assert.dom(SELECTORS.sendDocBtn).hasText(this.intl.t('fs.form.button.send'));
		this.server.get('/api/_/tickets/:ticketId/requested_items/:requestedItemId/fetch-update-preview', () => {
			// check update preview button is disabled
			assert.dom(SELECTORS.previewBtn).isDisabled('Update Preview button is disabled');
			// check generate button is disabled
			assert.dom(SELECTORS.sendDocumentImmediately).isDisabled('Generate button is disabled');
			return {
				'id': 2,
				'content': 'data:application/vnd.openxmlformats-officedocument.wordprocessingml.document;base64,c2FtcGxlLmRvY3g=',
				'content_updated_at': 1687241474,
				'content_file_name': 'sample.docx',
				'content_file_size': 11,
				'attachmentUrl': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf',
				'content_content_type': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
			};
		});
		await click(SELECTORS.backToEditBtn);
		// Update Preview and Generate buttons should be enabled after api success
		assert.dom(SELECTORS.previewBtn).isNotDisabled('Update Preview button is enabled');
		assert.dom(SELECTORS.sendDocumentImmediately).isNotDisabled('Generate button is enabled');
	});

	test('non esign flow - should skip send screen', async function(assert) {
		const successToastrSpy = spyFlashMessage("success");
		await renderComponent();
		assert.dom(SELECTORS.sendDocumentScreen).isNotVisible('Send document screen is not shown initially');
		await click(SELECTORS.previewBtn);
		await click(SELECTORS.sendDocumentImmediately);
		assert.dom(SELECTORS.sendDocumentScreen).isNotVisible('Send document screen is not shown after clicking send document');
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.document_generated_and_sent'))
		);
	});

	test('esign flow - should skip send screen', async function(assert) {
		this.server.isEsignConfigured = true;
		this.isSignedDocRequest = true;
		const successToastrSpy = spyFlashMessage("success");
		await renderComponent();
		assert.dom(SELECTORS.sendDocumentScreen).isNotVisible('Send document screen is not shown initially');
		await click(SELECTORS.previewBtn);
		await click(SELECTORS.sendDocumentImmediately);
		assert.dom(SELECTORS.sendDocumentScreen).isNotVisible('Send document screen is not shown after clicking send document');
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.document_generated_and_sent_esign'))
		);
	});

	test('esign flow with non-native provider triggers sendDocumentForEsignMkp and covers signer dedup path', async function(assert) {
		assert.expect(5);
		this.server.isEsignConfigured = true;
		this.isSignedDocRequest = true;
		this.esignProvider = { id: 10151, esignProviderName: 'DocuSign' };

		const requestedDocId = 123;
		const signaturesWithDuplicateOrder = [
			{ id: 1, order: 0, signer: { email: 'a@test.com', name: 'Signer A' }, x: 0, y: 0, page: 1, width: 100, height: 20 },
			{ id: 2, order: 1, signer: { email: 'b@test.com', name: 'Signer B' }, x: 0, y: 0, page: 1, width: 100, height: 20 },
			{ id: 3, order: 0, signer: { email: 'dup@test.com', name: 'Dup' }, x: 10, y: 10, page: 2, width: 100, height: 20 }
		];

		this.server.get(`/api/_/requested_documents/:documentId`, (schema, request) => {
			assert.equal(request.params.documentId, String(requestedDocId), 'GET requested_documents is called with active document id');
			return {
				id: requestedDocId,
				presigned_url: 'presigned_url',
				version_id: 1,
				resolved_properties: {
					signatures: signaturesWithDuplicateOrder
				}
			};
		});
		this.server.patch(`/api/_/requested_documents/:documentId`, () => new Response(200, {}, {}));

		const publishEventStub = this.sinon.stub(this.owner.lookup('service:marketplace-adapter'), 'publishEvent');

		let successToastrSpy = spyFlashMessage("success");
		await renderComponent();
		await click(SELECTORS.previewBtn);
		await click(SELECTORS.sendDocumentImmediately);

		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.document_generated_and_sent_esign')),
			'success toast is shown'
		);
		assert.ok(publishEventStub.calledOnce, 'marketplace publishEvent is called once');
		assert.equal(
			publishEventStub.firstCall.args[0]?.data?.payload?.document_signers?.length,
			2,
			'marketplace event published with signers deduplicated by order (2 unique orders)'
		);
	});

	test('should render pdf preview on clicking view document', async function(assert) {
		this.server.get('/api/_/requested_documents/:documentId', () => {
			return { id: 1, esign_app_id: 10151, status: 'signature_awaiting', presigned_url: '/api/_/pdf_data' };
		});
		this.viewMode = true;
		this.activeRequestedDocument = { id: 1, status: 'signature_awaiting' };
		await renderComponent();
		await settled();
		await tick(1000);
		assert.dom(SELECTORS.pdfPreviewContainer).exists('PDF preview is shown');
	});

	test('should render cloned signature preview in esign flow', async function(assert) {
		assert.expect(4);
		this.server.isEsignConfigured = true;
		this.server.clonedSignature = true;
		this.isSignedDocRequest = true;
		this.server.post('/api/_/catalog/requested_items/11/signature-requests', (schema, request) => {
			const parsedRequest = JSON.parse(request.requestBody);
			const expectedSignatureMeta = [
				{
					"name": "Name 1",
					"email_address": "fs.automation77@gmail.com",
					"order": 0,
					"label": "Sign1"
				},
				{
					"name": "Name 2",
					"email_address": "fsautomation2@freshservice.com",
					"order": 1,
					"label": "Sign2"
				},
				{
					"name": "Name 1",
					"email_address": "fs.automation77@gmail.com",
					"order": 0,
					"label": "Sign1"
				}
			];
			assert.deepEqual(parsedRequest.signature_meta, expectedSignatureMeta, 'Cloned signature meta is correct');
			return new Response(200, {}, {}); // Mock a 200 OK response
		});
		await renderComponent();

		await click(SELECTORS.previewBtn);

		await click(SELECTORS.sendDocumentImmediately);
		await click(SELECTORS.sendDocBtn);
	});

	test('Placeholder mapping and document generation flow with placeholder fields', async function (assert) {
		assert.expect(3);
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			temp_features: ['esm_doc_list_view']
		});
		let successToastrSpy = spyFlashMessage("success");
		this.server.usePlaceholderFields = true;
		await renderComponent();

		await click(SELECTORS.previewBtn);

		assert.dom(SELECTORS.sendDocumentImmediately).hasNoAttribute('disabled', 'Generate button is enabled');
		
		await click(SELECTORS.sendDocBtn);
		
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.module_admin.document_templates.document_generated_and_sent'))
		)
	});

	test('should show specific error message when another generation is in progress (error_code)', async function(assert) {
		assert.expect(1);
		this.server.sendPreviewCode = true;
		let errorToastrSpy = spyFlashMessage("danger");

		// Mock the fetch-draft-document endpoint to return error with error_code
		this.server.get('/api/_/tickets/:id/requested_items/:reqId/fetch-draft-document', () => {
			return new Response(422, {}, {
				error_code: 'another_generation_in_progress',
			});
		});

		await renderComponent();

		assert.ok(
			errorToastrSpy.calledWithExactly(this.intl.t("fs.module_admin.document_templates.another_generation_in_progress")),
			'Shows specific error message for another generation in progress'
		);
	});

	test('should show generic error message when polling fails with other error', async function(assert) {
		assert.expect(1);
		this.server.sendPreviewCode = true;
		let errorToastrSpy = spyFlashMessage("danger");

		// Mock the fetch-draft-document endpoint to return a generic error
		this.server.get('/api/_/tickets/:id/requested_items/:reqId/fetch-draft-document', () => {
			return new Response(422, {}, {
				error_code: 'generic_error',
			});
		});

		await renderComponent();

		assert.ok(
			errorToastrSpy.calledWithExactly(this.intl.t("fs.errors.something_went_wrong")),
			'Shows generic error message for other errors'
		);
	});
});
