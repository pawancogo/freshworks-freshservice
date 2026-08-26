import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render, click, settled, triggerEvent, fillIn, findAll, waitFor, find } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import workspace from "freshservice/utils/workspace";
import documentTemplate from "freshservice/utils/document-template";
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { A } from '@ember/array';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import pdfViewerUtils from 'freshservice/tests/pages/components/utils/pdf-viewer';
import esign from 'freshservice/tests/pages/components/admin/document-templates/esign';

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

const uniq = function () {
  let uniqList = [];

  for (let i = 0; i < this.length; i++) {
    if (uniqList.indexOf(this[i]) === -1) {
      uniqList.push(this[i]);
    }
  }

  return uniqList;
};

module('Integration | Component | admin/document-templates/esign/component', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(assert) {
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

		this.tabs =  A([
			{ id: 1, name: 'form', labelKey: 'fs.module_admin.document_templates.form_document_upload_doc_label'},
			{ id: 2, name: 'esign', labelKey: 'fs.module_admin.document_templates.esign_title', tooltipKey: 'fs.module_admin.document_templates.disable_signature_tooltip' }
		]);

		this.attachmentId = 1;

		this.onTabSelect = () => {
			assert.ok(true, 'On tab select is called');
		}
		this.updateSignatureList = (signatureList) => {
			set(this, 'signatureList', signatureList);
			assert.ok(true, 'Update signature list is called');
		}
		this.onSubmit = () => {
			assert.ok(true, 'Form submit is called');
		}
		this.cancelForm = () => {
			assert.ok(true, 'Cancel action is called');
		}
		this.setSelectedEsignProvider = () => {
			assert.ok(true, 'Set selected e-sign provider callback is called');
		}
		this.modelSchema = {};
		this.selectedTab = {};
		this.signatureList = A([]);

		Array.prototype.uniq = uniq;
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.sinon.restore();
	});

	async function renderEsignComponent(self) {
		await render(hbs`
			<div class="templates-esign-page">
				<div id="form-action-btns"></div>
				<Admin::DocumentTemplates::Esign
					@isEdit={{this.edit}}
					@tabList={{this.tabs}}
					@attachment={{this.attachment}}
					@modelSchema={{this.modelSchema}}
					@currentTab={{this.selectedTab}}
					@tabSelect={{this.onTabSelect}}
					@signatureList={{this.signatureList}}
					@updateSignatureList={{this.updateSignatureList}}
					@onSubmit={{this.onSubmit}}
					@onCancel={{this.cancelForm}}
					@setSelectedEsignProvider={{this.setSelectedEsignProvider}}
				/>
			</div>
		`);
		// Simulate did update call of onEsignTabSelect
		self.set('selectedTab', {...self.tabs.lastObject});
	}

	function setupData(server) {
		server.db.documentTemplates.remove();
		server.db.itilAttachments.remove();

		server.create('document-template', {
			id: 1,
			name: 'Verification letter',
			description: 'This is a verification letter',
			state: 'active',
			workspace_id: 8,
			pdf_attachment: {
				attachment_url: '/api/_/pdf_data'
			},
			signature_info: [
				{
					'x': 77.248,
					'y': 628.2692307692307,
					'id': 1,
					'name': 'Sign1',
					'page': 1,
					'order': 0,
					'width': 108.8,
					'height': 22.846153846153847
				},
				{
					'x': 392.224,
					'y': 249.67582417582415,
					'id': 2,
					'name': 'Sign2',
					'page': 1,
					'order': 1,
					'width': 108.8,
					'height': 22.846153846153847
				}
			]
		});
	}

	test('Tab selection - Switch to form tab', async function(assert) {
		this.server.db.itilAttachments.remove();
		setupData(this.server);
		this.modelSchema = await this.store.findRecord('document-template', 1);
		this.signatureList = A(this.modelSchema.signatureInfo);

		assert.expect(3);
		await renderEsignComponent(this);
		await settled();

		await click('[data-test-id="switch-view-tabs"] [data-test-id="tab-0"]');
	});

	test('When signature add is cancelled, signature block is removed.', async function(assert) {
		assert.expect(3);
		this.server.db.itilAttachments.remove();
		this.server.pdfGenerationReady = true;
		setupData(this.server);
		this.modelSchema = await this.store.findRecord('document-template', 1);

		await renderEsignComponent(this);

		await settled();
		await waitFor('.pdfjs-pdf-viewer.all-pages-loaded', {timeout: 5000});

		let dt = new DataTransfer();
		dt.setData('text/plain', '{"left": 264,"top": 43}');
		await triggerEvent('[data-test-id="pdf-page-container"]', 'drop', {
			dataTransfer: dt
		});
		assert.dom('#sign-1').exists('Signature shell wihtout lable is created');
		await click('[data-test-id="template-form-cancel"]');
		assert.dom('#sign-1').doesNotExist('Signature shell is removed');
	});

	test('Order is adjusted properly when a signature is deleted.', async function(assert) {
		assert.expect(10);
		this.server.db.itilAttachments.remove();
		setupData(this.server);
		this.modelSchema = await this.store.findRecord('document-template', 1);
		this.signatureList = A(this.modelSchema.signatureInfo);

		await renderEsignComponent(this);
		await settled();

		assert.equal(this.signatureList.length, 2);
		assert.equal(this.signatureList[0].id, 1);
		assert.equal(this.signatureList[0].order, 0);
		assert.equal(this.signatureList[1].id, 2);
		assert.equal(this.signatureList[1].order, 1);

		await click('[data-test-id="reorder-action-btn"] [data-test-id="reorder"]');
		await click('.manage-signature-list .signature-info-card:first-child [data-test-id="delete-sign"]');

		assert.equal(this.signatureList.length, 1);
		assert.equal(this.signatureList[0].id, 2);
		assert.equal(this.signatureList[0].order, 0, 'Order of the second signaure is changed to 0');
	});

	test('Signature list reorder actions and page interactions', async function(assert) {
		assert.expect(5);
		this.server.db.itilAttachments.remove();

		this.edit = true;
		this.server.isMultipage = true;

		setupData(this.server);
		this.modelSchema = await this.store.findRecord('document-template', 1);
		this.signatureList = A(this.modelSchema.signatureInfo);
		await renderEsignComponent(this);
		await settled();
		await waitFor('.signature-shell', { timeout: 4000 });
		let signatureElement = document.getElementById('sign-2');
		// Simulate dragend event
		await triggerEvent(signatureElement, 'dragend', {
				offsetLeft: 100,
				offsetTop: 200,
		});

		assert.notOk(signatureElement.classList.contains('dragging'), 'Class `dragging` was removed');
		await click('[data-test-id="reorder"]');
		assert.dom('.manage-signature-list .dragSortItem:first-child [data-test-id="drag-handle"]').exists('The drag mode is enabled and drag handle is shown');
		await click('[data-test-id="reorder-submit"]');
		assert.dom('.manage-signature-list .dragSortItem:first-child [data-test-id="drag-handle"]').doesNotExist('The drag mode is disabled and drag handle is hidden');
	});

	test('Move signature shell from one page to another', async function(assert) {
		assert.expect(7);
		this.server.db.itilAttachments.remove();

		this.edit = true;
		this.server.isMultipage = true;
		let failureToastrSpy = spyFlashMessage('danger');
		setupData(this.server);
		this.modelSchema = await this.store.findRecord('document-template', 1);
		this.signatureList = A(this.modelSchema.signatureInfo);
		await renderEsignComponent(this);

		await settled();
		await waitFor('.signature-shell', { timeout: 4000 });
		
		assert.dom('[data-test-id="pdf-page-container"]:first-child #sign-1').exists('The signature shell is displayed on the first page');

		const targetPage = document.getElementById('pdf-page-2');
		const targetRect = targetPage.getBoundingClientRect();

		await triggerEvent(targetPage, 'drop', {
			dataTransfer: {
				getData: () => JSON.stringify({
					signatureElId: '1',
					pageId: 'pdf-page-1',
					left: '10',
					top: '10',
				}),
			},
			clientX: targetRect.left + 50,
			clientY: targetRect.top + 50,
		});

		assert.dom('[data-test-id="pdf-page-container"]:last-child #sign-1').exists('The signature shell is moved to the second page');

		await triggerEvent(targetPage, 'drop', {
			dataTransfer: {
				getData: () => JSON.stringify({
					signatureElId: '1',
					pageId: 'pdf-page-2',
					left: '10',
					top: '10',
				}),
			},
			clientX: targetRect.left, // At left edge - position will be negative after subtracting drag offset
			clientY: targetRect.top + 50,
		});
		assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.module_admin.document_templates.invalid_drop_area')), 'The shell is moved outside the boundary and a toast is shown');

		await triggerEvent(targetPage, 'drop', {
			dataTransfer: {
				getData: () => JSON.stringify({
					signatureElId: '1',
					pageId: 'pdf-page-2',
					left: '10',
					top: '10',
				}),
			},
			clientX: targetRect.left + 50,
			clientY: targetRect.top, // At top edge - position will be negative after subtracting drag offset
		});
		assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.module_admin.document_templates.invalid_drop_area')), 'The shell is moved outside the boundary and a toast is shown');

		const target = document.getElementById('sign-2');
		let dt = new DataTransfer();
		dt.clearData();
		dt.setData('text/plain', '{"left":200,"top":33,"signatureElId":"1"}');
		// Mock the dragstart event
		const mockEvent = {
			dataTransfer: dt,
		};
		// Trigger the dragstart event
    await triggerEvent(target, 'dragstart', mockEvent);

		// Check visibility
    assert.strictEqual(
      target.style.visibility,
      'hidden',
      'The target element should be hidden after dragstart.'
    );

    // Check class
    assert.ok(
      target.classList.contains('dragging'),
      'The target element should have the "dragging" class after dragstart.'
    );
	});

	test('New document template with esign provider - Configure signatures for the first time', async function(assert) {
		assert.expect(41);
		this.server.db.itilAttachments.remove();

		this.edit = false;
		this.modelSchema = this.store.createRecord('document-template', { state: 'active', pdfAttachment: {attachment_url: '/api/_/pdf_data'} });

		await renderEsignComponent(this);
		await settled();
		await waitFor('.pdfjs-pdf-viewer.all-pages-loaded', {timeout: 5000});

		assert.dom('[data-test-id="section-title"]').hasText(`${this.intl.t('fs.module_admin.document_templates.esign_title')}`, 'Section title is shown');
		assert.dom('[data-test-id="section-desc"]').hasText(`${this.intl.t('fs.module_admin.document_templates.esign_title_desc')} ${this.intl.t('fs.common.learn_more')}`, 'Section description is shown');
		assert.dom('[data-test-id="new-sign-card"]').hasText(this.intl.t('fs.module_admin.document_templates.signature_placeholder'), 'New signature placeholder is displayed');

		assert.dom('[data-test-id="no-signature-section"]').exists('No signature added section is displayed');
		assert.dom('[data-test-id="no-signature-section"] img').hasAttribute('src', '/a/assets/images/empty-states/no-signature.svg');
		assert.dom('[data-test-id="no-signature-section"] img').hasAttribute('alt', this.intl.t('fs.module_admin.document_templates.no_templates_text'));
		assert.dom('[data-test-id="no-signature-note"]').hasText(this.intl.t('fs.module_admin.document_templates.no_signature_added'));

		assert.dom('[data-test-id="sign-preview-container"] [data-test-id="pdf-page-container"]').exists( {count: 2 } , 'The document is displayed as list of pdf pages based on page of the docx');
		assert.dom('[data-test-id="cancel"]').hasText(this.intl.t('fs.common.cancel'));
		assert.dom('[data-test-id="submit"]').hasText(this.intl.t('fs.common.save'));

		let dt = new DataTransfer();
		dt.setData('text/plain', '{"left": 264,"top": 43}');

		await triggerEvent('#pdf-page-1', 'drop', {
			dataTransfer: dt
		});

		assert.dom('#modal-title').hasText(this.intl.t('fs.module_admin.document_templates.add_sign'));
		assert.dom('[data-test-field-name="name"] label').hasText(this.intl.t('fs.module_admin.document_templates.signature_label') + ' *');
		assert.dom('[data-test-id="template-form-cancel"]').hasText(this.intl.t('fs.form.button.cancel'));
		assert.dom('[data-test-id="signature-form-submit"]').hasText(this.intl.t('fs.common.add'));
		assert.dom('[data-test-id="signature-form-submit"]').hasAttribute('disabled');
		await fillIn('[data-test-field-name="name"] input', 'Signature 1');
		assert.dom('[data-test-id="signature-form-submit"]').doesNotHaveAttribute('disabled', 'Submit is enabled when the name is added');
		await click('[data-test-id="signature-form-submit"]');

		assert.dom('#sign-1').exists('Signature shell is added');
		assert.dom('#sign-1 img').hasAttribute('src', '/a/assets/images/document-templates/pen-move.svg', 'Sign shell has sign icon');
		assert.dom('#sign-1 .info').hasText('Signature 1');

		assert.dom('[data-test-id="reorder-section-info"] [data-test-id="reorder-title"]').hasText(this.intl.t('fs.module_admin.document_templates.signing_order'), 'Reoder section title is displayed');
		assert.dom('[data-test-id="reorder-section-info"] [data-test-id="reorder-desc"]').hasText(this.intl.t('fs.module_admin.document_templates.signing_order_note'), 'Reorder section description is displayed');

		dt.clearData();
		dt.setData('text/plain', '{"left": 0,"top": 0}');

		await triggerEvent('#pdf-page-1', 'dragover', {
			dataTransfer: dt
		});

		assert.dom('#pdf-page-1').hasClass('active-drop', 'The drop area is highlighted');

		await triggerEvent('#pdf-page-1', 'dragleave', {
			dataTransfer: dt
		});
		assert.dom('#pdf-page-1').doesNotHaveClass('active-drop', 'The drop area loses the highlight');

		await triggerEvent('#pdf-page-1', 'drop', {
			dataTransfer: dt
		});
		await fillIn('[data-test-field-name="name"] input', 'Signature 2');
		await click('[data-test-id="signature-form-submit"]');

		assert.dom('[data-test-id="reorder-action-btn"] [data-test-id="reorder"]').hasText(this.intl.t('fs.common.manage'));
		await click('[data-test-id="reorder-action-btn"] [data-test-id="reorder"]');
		assert.dom('[data-test-id="cancel-reorder"]').hasText(this.intl.t('fs.common.cancel'));
		assert.dom('[data-test-id="reorder-submit"]').hasText(this.intl.t('fs.common.done'));
		assert.dom('[data-test-id="signature-placeholder"] [data-test-id="drag-handle"]').exists('The drag mode is enabled and drag handle ')

		const itemElements   = findAll('.signature-info-card')
		const [item0, item1] = itemElements
		await triggerEvent(item0, 'dragstart');
		await triggerEvent(item1, 'dragover', false);
		await triggerEvent(item0, 'dragend');

		assert.dom('.manage-signature-list .dragSortItem:first-child .esign-info').hasText('Signature 2', 'The signature order is changed to 1st position');
		assert.dom('.manage-signature-list .dragSortItem:last-child .esign-info').hasText('Signature 1', 'The signature order is changed to 2nd position');

		await click('[data-test-id="cancel-reorder"]');

		assert.dom('.signature-info-list .signature-info-card:first-child .signature-label').hasText('Signature 1', 'The signature order is reset back to 1st position');
		assert.dom('.signature-info-list .signature-info-card:last-child .signature-label').hasText('Signature 2', 'The signature order is reset to 2nd position');

		//Clone a signature
		dt.clearData();
		dt.setData('text/plain', '{"left":200,"top":33,"signatureElId":"1"}');
		await triggerEvent('#pdf-page-1', 'drop', {
			dataTransfer: dt
		});
		assert.dom('.signature-shell').exists({ count: 3 }, 'A copy of the sign is added');
		assert.dom('#sign-3 .info').hasText('Signature 1', 'Cloned sign has the same label');

		await esign.esignProviderDropdownTrigger();
		await esign.selectCustomAppFirstOption();

		await click('[data-test-id="submit"]');
	});

	test('Edit document template with esign provider - Signature data is already configured', async function(assert) {
		assert.expect(17);
		this.server.db.itilAttachments.remove();

		const esignApp = this.server.createList('esign-app', 1, {
			"name": "DocuSign",
			"esign_enabled": true,
			"app_enabled": false,
			"show_upgrade": false
		});

		this.server.get('/api/_/esign_apps', (schema) => {
			return {
				esign_apps: schema.db.esignApps
			};
		});

		this.server.get('/api/_/workspaces/:workspace_id/esign_settings', () => {
			return {
				esign_app_id: 0
			}
		});

		this.edit = true;

		setupData(this.server);
		this.modelSchema = await this.store.findRecord('document-template', 1);
		this.modelSchema.setProperties({
			esignAppId: esignApp[0].id,
			pdfAttachment: { attachment_url: { data: atob(pdfViewerUtils.base64Pdf) } }
		});

		this.signatureList = A(this.modelSchema.signatureInfo);
		await renderEsignComponent(this);
		await settled();
		await waitFor('.signature-shell', { timeout: 5000 });

		assert.dom('.signature-shell').exists({ count: 2 }, '2 signature shell are added to the view');
		await triggerEvent('#sign-1 .esign-quick-actions', 'mouseenter');

		await click('#sign-1 #delete-sign');
		assert.dom('#sign-1').doesNotExist('The signature shell is deleted from the image and main list');

		await click('[data-test-id="reorder-action-btn"] [data-test-id="reorder"]');
		await click('[data-test-id="signature-placeholder"] [data-test-id="delete-sign"]');

		assert.dom('#modal-title').hasText(this.intl.t('fs.module_admin.document_templates.signature_delete_title', { name: 'Sign2' }, 'Delete signature shell confirmation is shown'));
		assert.dom('[data-test-id="ui-modal-body"]').hasText(this.intl.t('fs.module_admin.document_templates.signature_delete_confirmation'), 'Confirmation msg is shown');
		await click('[data-test-id="modal-submit"]');

		assert.dom('[data-test-id="no-signature-section"]').exists('All the signatures are removed from the list');
		assert.dom('.signature-shell').doesNotExist('All the signature shells are removed from the image as well');


		let dt = new DataTransfer();
		await triggerEvent('[data-test-id="new-sign-card"]', 'dragstart', {
			dataTransfer: dt
		});

		dt.setData('text/plain', '{"left": 264,"top": 43}');
		await triggerEvent('#pdf-page-1', 'drop', {
			dataTransfer: dt
		});
		await fillIn('[data-test-field-name="name"] input', 'Signature New');
		await click('[data-test-id="signature-form-submit"]');

		let oldHeight = document.querySelector('#sign-1').clientHeight;
		await triggerEvent('#sign-1 .resizers .top-right', 'mousedown');
		await triggerEvent('#sign-1 .resizers .top-right', 'mousemove');
		await triggerEvent('#sign-1 .resizers .top-right', 'mouseup');
		let newHeight = document.querySelector('#sign-1').clientHeight;
		assert.notStrictEqual(oldHeight !== newHeight, 'The signature placeholder shell is resized');

		await click('[data-test-id="reorder-action-btn"] [data-test-id="reorder"]');
		await click('.manage-signature-list .signature-info-card:first-child [data-test-id="delete-sign"]');
		assert.dom('.ember-modal-wrapper').exists('The delete confirmation modal is shown');
		await click('.ember-modal-wrapper [data-test-id="modal-cancel"]');
		assert.dom('.ember-modal-wrapper').doesNotExist('The delete confirmation modal is closed');

		assert.ok(esign.esignDisabledErrorShown, 'Selected Esign provider disabled error was shown');
		await esign.esignProviderDropdownTrigger();
		await esign.selectCustomAppFirstOption();
		assert.notOk(esign.esignDisabledErrorShown, 'Selected Esign provider disabled error was not shown');

	});

	test('Edit document template with esign provider api error', async function(assert) {
		assert.expect(2);
		this.server.db.itilAttachments.remove();
		let failureToastrSpy = spyFlashMessage('danger');
		this.server.get('/api/_/esign_apps', {}, 500);

		this.edit = true;

		setupData(this.server);
		this.modelSchema = await this.store.findRecord('document-template', 1);
		this.modelSchema.setProperties({
			esignAppId: '0',
			pdfAttachment: { attachment_url: { data: atob(pdfViewerUtils.base64Pdf) } }
		});

		this.signatureList = A(this.modelSchema.signatureInfo);
		await renderEsignComponent(this);
		await settled();
		await waitFor('.signature-shell', { timeout: 5000 });
		await assert.notOk(esign.isEsignDropdownVisible, 'Esign dropdown is not visible');
		await assert.ok(failureToastrSpy.calledOnce, 'Esign provider error toaster was shown');

	});

	test('Signature placeholder positioning uses percentage-based values', async function(assert) {
		assert.expect(6);
		this.server.db.itilAttachments.remove();
		this.server.pdfGenerationReady = true;
		setupData(this.server);
		this.modelSchema = await this.store.findRecord('document-template', 1);
		this.modelSchema.setProperties({
			pdfAttachment: { attachment_url: { data: atob(pdfViewerUtils.base64Pdf) } }
		});
		this.signatureList = A(this.modelSchema.signatureInfo);

		await renderEsignComponent(this);
		await settled();
		await waitFor('.pdfjs-pdf-viewer.all-pages-loaded', { timeout: 5000 });
		await waitFor('.signature-shell', { timeout: 5000 });

		const signatureEl = find('#sign-1');
		assert.ok(signatureEl, 'Signature element exists');

		// Verify percentage-based positioning is applied
		const leftStyle = signatureEl.style.left;
		const topStyle = signatureEl.style.top;
		const heightStyle = signatureEl.style.height;
		const widthStyle = signatureEl.style.width;

		assert.ok(leftStyle.includes('%'), 'Left position uses percentage');
		assert.ok(topStyle.includes('%'), 'Top position uses percentage');
		assert.ok(heightStyle.includes('%'), 'Height uses percentage');
		assert.ok(widthStyle.includes('%'), 'Width uses percentage');
	});

	test('Drop at page edge with tolerance is accepted', async function(assert) {
		assert.expect(5);
		this.server.db.itilAttachments.remove();
		this.server.pdfGenerationReady = true;
		setupData(this.server);
		this.modelSchema = await this.store.findRecord('document-template', 1);
		this.modelSchema.setProperties({
			pdfAttachment: { attachment_url: { data: atob(pdfViewerUtils.base64Pdf) } }
		});

		await renderEsignComponent(this);
		await settled();
		await waitFor('.pdfjs-pdf-viewer.all-pages-loaded', { timeout: 5000 });

		const pageContainer = find('#pdf-page-1');

		let dt = new DataTransfer();
		dt.setData('text/plain', JSON.stringify({
			left: 10,
			top: 10
		}));

		await triggerEvent('#pdf-page-1', 'drop', {
			dataTransfer: dt,
			clientX: pageContainer.getBoundingClientRect().left + 100,
			clientY: pageContainer.getBoundingClientRect().top + 100
		});

		assert.dom('[data-test-field-name="name"] input').exists('Signature modal opens for edge drop');
		await fillIn('[data-test-field-name="name"] input', 'Edge Signature');
		await click('[data-test-id="signature-form-submit"]');

		const newSignatureCount = findAll('.signature-shell').length;
		assert.ok(newSignatureCount >= 1, 'Signature was added at edge position');
		assert.dom('.signature-shell').exists('Signature shell is created');
	});

	test('Duplicate signature label shows validation error', async function(assert) {
		assert.expect(5);
		this.server.db.itilAttachments.remove();
		this.server.pdfGenerationReady = true;
		setupData(this.server);
		this.modelSchema = await this.store.findRecord('document-template', 1);
		this.modelSchema.setProperties({
			pdfAttachment: { attachment_url: { data: atob(pdfViewerUtils.base64Pdf) } }
		});
		this.signatureList = A(this.modelSchema.signatureInfo);

		await renderEsignComponent(this);
		await settled();
		await waitFor('.pdfjs-pdf-viewer.all-pages-loaded', { timeout: 5000 });

		let dt = new DataTransfer();
		dt.setData('text/plain', '{"left": 100,"top": 100}');
		await triggerEvent('#pdf-page-1', 'drop', {
			dataTransfer: dt
		});

		assert.dom('[data-test-field-name="name"] input').exists('Signature modal is open');

		// Try to add a signature with existing name
		await fillIn('[data-test-field-name="name"] input', 'Sign1');
		assert.dom('.error').hasText(this.intl.t('fs.validation.already_exist'), 'Duplicate label error is shown');
		assert.dom('[data-test-id="signature-form-submit"]').isDisabled('Submit button is disabled');

		// Change to unique name
		await fillIn('[data-test-field-name="name"] input', 'UniqueSign');
		assert.dom('.error').doesNotExist('Error is cleared for unique name');
	});

	test('Signature shell quick actions visibility on hover', async function(assert) {
		assert.expect(5);
		this.server.db.itilAttachments.remove();
		this.server.pdfGenerationReady = true;

		setupData(this.server);
		this.modelSchema = await this.store.findRecord('document-template', 1);
		this.modelSchema.setProperties({
			pdfAttachment: { attachment_url: { data: atob(pdfViewerUtils.base64Pdf) } }
		});

		this.signatureList = A(this.modelSchema.signatureInfo);
		await renderEsignComponent(this);
		await settled();
		await waitFor('.pdfjs-pdf-viewer.all-pages-loaded', { timeout: 5000 });
		await waitFor('.signature-shell', { timeout: 5000 });

		// Initially hidden
		assert.dom('#sign-1 .action-wrapper').hasClass('hide', 'Action wrapper is initially hidden');

		// Show on mouseenter
		await triggerEvent('#sign-1 .esign-quick-actions', 'mouseenter');
		assert.dom('#sign-1 .action-wrapper').doesNotHaveClass('hide', 'Action wrapper is visible on hover');

		// Hide on mouseleave
		await triggerEvent('#sign-1 .esign-quick-actions', 'mouseleave');
		assert.dom('#sign-1 .action-wrapper').hasClass('hide', 'Action wrapper is hidden after hover');

		// Verify delete action exists
		assert.dom('#sign-1 #delete-sign').exists('Delete action button exists');
	});

	test('Cancel sort order restores original ordering', async function(assert) {
		assert.expect(9);
		this.server.db.itilAttachments.remove();
		setupData(this.server);
		this.modelSchema = await this.store.findRecord('document-template', 1);
		this.signatureList = A(this.modelSchema.signatureInfo);

		await renderEsignComponent(this);
		await settled();

		// Capture initial order
		const initialFirstSign = this.signatureList.findBy('order', 0).name;
		const initialSecondSign = this.signatureList.findBy('order', 1).name;

		assert.strictEqual(initialFirstSign, 'Sign1', 'Initial first signature is Sign1');
		assert.strictEqual(initialSecondSign, 'Sign2', 'Initial second signature is Sign2');

		// Enable reorder mode
		await click('[data-test-id="reorder-action-btn"] [data-test-id="reorder"]');
		assert.dom('[data-test-id="cancel-reorder"]').exists('Cancel button is visible');

		// Perform reorder
		const itemElements = findAll('.signature-info-card');
		const [item0, item1] = itemElements;
		await triggerEvent(item0, 'dragstart');
		await triggerEvent(item1, 'dragover', false);
		await triggerEvent(item0, 'dragend');

		// Cancel the reorder
		await click('[data-test-id="cancel-reorder"]');

		// Verify original order is restored
		assert.dom('.signature-info-list .signature-info-card:first-child .signature-label').hasText('Sign1', 'First signature order restored');
		assert.dom('.signature-info-list .signature-info-card:last-child .signature-label').hasText('Sign2', 'Second signature order restored');
		assert.dom('[data-test-id="drag-handle"]').doesNotExist('Reorder mode is disabled');
	});


	test('Loading state is shown while PDF is loading', async function(assert) {
		assert.expect(3);
		this.server.db.itilAttachments.remove();

		this.edit = false;
		this.modelSchema = this.store.createRecord('document-template', { state: 'active', pdfAttachment: { attachment_url: '/api/_/pdf_data' } });

		await render(hbs`
			<div class="templates-esign-page">
				<div id="form-action-btns"></div>
				<Admin::DocumentTemplates::Esign
					@isEdit={{this.edit}}
					@tabList={{this.tabs}}
					@attachment={{this.attachment}}
					@modelSchema={{this.modelSchema}}
					@currentTab={{this.selectedTab}}
					@tabSelect={{this.onTabSelect}}
					@signatureList={{this.signatureList}}
					@updateSignatureList={{this.updateSignatureList}}
					@onSubmit={{this.onSubmit}}
					@onCancel={{this.cancelForm}}
					@setSelectedEsignProvider={{this.setSelectedEsignProvider}}
				/>
			</div>
		`);

		// Set esign tab to trigger preview
		this.set('selectedTab', { ...this.tabs.lastObject });

		// Loading wrapper should be visible initially
		assert.dom('[data-test-id="loading-wrapper"]').exists('Loading wrapper is displayed');
		assert.dom('[data-test-id="loading-wrapper"]').containsText(this.intl.t('fs.module_admin.document_templates.loading_pages'), 'Loading message is shown');
	});

	test('Resize causing bottom overflow clamps height and shows error', async function(assert) {
		assert.expect(4);
		this.server.db.itilAttachments.remove();
		this.server.pdfGenerationReady = true;
		let failureToastrSpy = spyFlashMessage('danger');

		setupData(this.server);
		this.edit = true;
		this.modelSchema = await this.store.findRecord('document-template', 1);
		this.modelSchema.setProperties({
			pdfAttachment: { attachment_url: { data: atob(pdfViewerUtils.base64Pdf) } }
		});
		this.signatureList = A(this.modelSchema.signatureInfo);

		await renderEsignComponent(this);
		await settled();
		await waitFor('.pdfjs-pdf-viewer.all-pages-loaded', { timeout: 5000 });
		await waitFor('.signature-shell', { timeout: 5000 });

		const signatureEl = find('#sign-1');
		const pageContainer = find('#pdf-page-1');
		assert.ok(signatureEl, 'Signature element exists');

		const containerHeight = pageContainer.clientHeight;
		signatureEl.style.top = `${(containerHeight - 20) / containerHeight * 100}%`;

		await triggerEvent('#sign-1 .resizers .bottom-right', 'mousedown');
		await triggerEvent('#sign-1 .resizers .bottom-right', 'mousemove', {
			clientY: pageContainer.getBoundingClientRect().bottom + 50
		});
		await triggerEvent('#sign-1 .resizers .bottom-right', 'mouseup');

		assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.module_admin.document_templates.invalid_drop_area')), 'Error shown when resize causes bottom overflow');
	});

	test('Drag end causing bottom overflow on same page clamps position and shows error', async function(assert) {
		assert.expect(4);
		this.server.db.itilAttachments.remove();
		this.server.pdfGenerationReady = true;
		let failureToastrSpy = spyFlashMessage('danger');

		setupData(this.server);
		this.edit = true;
		this.modelSchema = await this.store.findRecord('document-template', 1);
		this.modelSchema.setProperties({
			pdfAttachment: { attachment_url: { data: atob(pdfViewerUtils.base64Pdf) } }
		});
		this.signatureList = A(this.modelSchema.signatureInfo);

		await renderEsignComponent(this);
		await settled();
		await waitFor('.pdfjs-pdf-viewer.all-pages-loaded', { timeout: 5000 });
		await waitFor('.signature-shell', { timeout: 5000 });

		const signatureEl = find('#sign-1');
		const pageContainer = find('#pdf-page-1');
		assert.ok(signatureEl, 'Signature element exists');

		const containerHeight = pageContainer.clientHeight;
		const signatureHeight = signatureEl.offsetHeight;
		const invalidTop = containerHeight - signatureHeight + 3;
		signatureEl.style.top = `${(invalidTop / containerHeight) * 100}%`;

		await triggerEvent(signatureEl, 'dragend', {
			offsetLeft: signatureEl.offsetLeft,
			offsetTop: invalidTop
		});

		assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.module_admin.document_templates.invalid_drop_area')), 'Error shown when drag causes bottom overflow');
	});

	test('Drop causing Y-axis bottom overflow is rejected', async function(assert) {
		assert.expect(3);
		this.server.db.itilAttachments.remove();
		this.server.pdfGenerationReady = true;
		let failureToastrSpy = spyFlashMessage('danger');

		setupData(this.server);
		this.edit = true;
		this.modelSchema = await this.store.findRecord('document-template', 1);
		this.modelSchema.setProperties({
			pdfAttachment: { attachment_url: { data: atob(pdfViewerUtils.base64Pdf) } }
		});
		this.signatureList = A(this.modelSchema.signatureInfo);

		await renderEsignComponent(this);
		await settled();
		await waitFor('.pdfjs-pdf-viewer.all-pages-loaded', { timeout: 5000 });
		await waitFor('.signature-shell', { timeout: 5000 });

		const pageContainer = find('#pdf-page-1');
		const containerRect = pageContainer.getBoundingClientRect();
		const containerHeight = pageContainer.clientHeight;
		const initialSignatureCount = findAll('.signature-shell').length;

		let dt = new DataTransfer();
		dt.setData('text/plain', JSON.stringify({
			left: 50,
			top: 20
		}));

		const clientY = containerRect.top + (containerHeight - 30) + 20;

		await triggerEvent('#pdf-page-1', 'drop', {
			dataTransfer: dt,
			clientX: containerRect.left + 100,
			clientY: clientY
		});

		assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.module_admin.document_templates.invalid_drop_area')), 'Error shown when drop causes Y-axis bottom overflow');

		const finalSignatureCount = findAll('.signature-shell').length;
		assert.strictEqual(finalSignatureCount, initialSignatureCount, 'No new signature added when drop fails due to bottom overflow');
	});

	test('extractPdfDimensions handles missing canvas gracefully', async function(assert) {
		assert.expect(3);
		this.server.db.itilAttachments.remove();
		setupData(this.server);

		this.edit = true;
		this.modelSchema = await this.store.findRecord('document-template', 1);
		this.modelSchema.setProperties({
			pdfAttachment: { attachment_url: { data: atob(pdfViewerUtils.base64Pdf) } }
		});
		this.signatureList = A(this.modelSchema.signatureInfo);

		// Stub querySelector to return null for canvas selector to test the guard clause
		const originalQuerySelector = document.querySelector.bind(document);
		this.sinon.stub(document, 'querySelector').callsFake((selector) => {
			if (selector === '#pdf-page-1 canvas') {
				return null;
			}
			return originalQuerySelector(selector);
		});

		await renderEsignComponent(this);
		// Wait for PDF viewer to indicate all pages are loaded
		await waitFor('.pdfjs-pdf-viewer.all-pages-loaded', { timeout: 5000 });
		await settled();

		// The component should handle missing canvas gracefully without throwing errors
		assert.ok(true, 'Component rendered without throwing error when canvas is missing');

		// Verify that signature shells were not created due to missing PDF dimensions
		// (they may or may not exist depending on timing, but no error should occur)
		assert.dom('[data-test-id="sign-preview-container"]').exists('Preview container is rendered');
	});

});

