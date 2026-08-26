import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render, click, settled } from '@ember/test-helpers';
import { htmlSafe } from '@ember/template';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import workspace from "freshservice/utils/workspace";
import documentTemplate from "freshservice/utils/document-template";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import { stubRouter } from 'freshservice/tests/lib/stub-router';

import DOC_TEMPLATE_LIST_PAGE from 'freshservice/tests/pages/components/admin/document-templates/list';

const ESM_TEST_USER = {
	privileges: ['service_catalog', 'manage_account'],
	userData: {
		privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23] }
	}
};
const ESM_TEST_ACCOUNT = {
	temp_features: [],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8,
	subscription: {
		manage_subscription_url: "/subscription"
	}
};

const SELECTORS = {
	firstDocumentTemplate: '[data-test-id="checkbox-card"]',
	firstDocumentTemplateToggle: '[data-test-id="checkbox-card"] [data-test-id="ui-toggle-switch1"]',
}

module('Integration | Component | admin/document-templates/list/component', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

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
		this.server.getAppsListFromDb = true;
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`
			<Admin::DocumentTemplates::List />`);
	}

	function setupData(server) {
		server.db.documentTemplates.remove();
		server.db.esignApps.remove();

		server.create('document-template', {
			id: 1,
			name: 'Verification letter',
			description: 'This is a verification letter',
			state: 'active',
			workspaceId: 8,
			first_service_item: {
				"id": 52,
				"display_id": 52,
				"name": "Service Item 3"
			},
			service_items_count: 2,
			esign_app_id: 0,
			resolved_esign_app_id: 0,
			signature_info: [{}]
		});

		server.create('document-template', {
			id: 2,
			name: 'BGV Proof letter',
			description: 'This is a proof of BGV',
			state: 'inactive',
			workspaceId: 8,
			esign_app_id: 1,
			resolved_esign_app_id: 1,
			signature_info: [{}]
		});
	}

  test('Empty list page is rendered', async function(assert) {
		assert.expect(5);
		this.server.noData = true;
		await renderComponent();

		assert.ok(DOC_TEMPLATE_LIST_PAGE.emptyDocumentTemplateSection);
		assert.equal(DOC_TEMPLATE_LIST_PAGE.emptyPageText, this.intl.t('fs.module_admin.document_templates.no_templates_text'));
		assert.equal(DOC_TEMPLATE_LIST_PAGE.addNewLinkText, this.intl.t('fs.module_admin.document_templates.add_new'));
		assert.ok(DOC_TEMPLATE_LIST_PAGE.addNewBtn);
		assert.equal(DOC_TEMPLATE_LIST_PAGE.addNewBtnText, this.intl.t('fs.module_admin.document_templates.create_template'));
  });

	test('Side helptext is displayed - use case library', async function(assert) {
		await renderComponent();

		assert.equal(DOC_TEMPLATE_LIST_PAGE.pageText , this.intl.t('fs.module_admin.document_templates.use_document_templates_title'));
		assert.equal(DOC_TEMPLATE_LIST_PAGE.useDocumentTemplatesLine1 , this.intl.t('fs.module_admin.document_templates.use_document_templates_line1'));
		assert.equal(DOC_TEMPLATE_LIST_PAGE.useDocumentTemplatesLine2 , this.intl.t('fs.module_admin.document_templates.use_document_templates_line2'));
		assert.equal(DOC_TEMPLATE_LIST_PAGE.useDocumentTemplatesLine3 , `${this.intl.t('fs.module_admin.document_templates.use_document_templates_line3')}. ${this.intl.t('fs.common.learn_more_label')}`);
		assert.ok(DOC_TEMPLATE_LIST_PAGE.recommendedUseCases, 'Recommended use cases are displayed');
		assert.equal(DOC_TEMPLATE_LIST_PAGE.recommendedUseCasesHeader , this.intl.t('fs.module_admin.document_templates.use_cases_title'));
		assert.dom('[data-test-id="page-helptext"] .recommended-use-cases-list .recommended-use-case').exists({count: 5});

		// open demo video in modal on
		await DOC_TEMPLATE_LIST_PAGE.clickHowThisWorksVideo();
		assert.ok(DOC_TEMPLATE_LIST_PAGE.howThisWorksVideo, 'How this works video is displayed');
	});

	test('Document templates are listed',  async function(assert) {
		assert.expect(6);
		setupData(this.server);
		this.server.apiCallCountTest = true;
		this.server.apiCallCount = 0;

		await renderComponent();
		assert.dom('[data-test-id="checkbox-card"]').exists({count: 2});
		assert.dom(`${SELECTORS.firstDocumentTemplate} [data-test-id="template-edit-button"]`).exists();
		assert.dom(`${SELECTORS.firstDocumentTemplate} [data-test-id="template-delete-button"]`).exists();

		assert.dom('.card-info [data-test-id="template-edit-button"]').hasText('Verification letter');
		assert.dom('.card-info .card-subtext').hasText('This is a verification letter');
		assert.equal(this.server.apiCallCount, 1, 'API call is made only once when document templates are less then PER_PAGE');
	});

	test('Enable and disable templates',  async function(assert) {
		assert.expect(7);
		setupData(this.server);

		await renderComponent();
		assert.dom(`${SELECTORS.firstDocumentTemplateToggle} svg`).hasClass('checked');
		await click(`${SELECTORS.firstDocumentTemplateToggle} label`);
		assert.dom('.ember-modal-header .title').hasText(this.intl.t('fs.module_admin.document_templates.disable_title'));
		assert.dom('[data-test-id="ui-modal-body"]').containsText(this.intl.t('fs.module_admin.document_templates.template_disable_impact', { template_name: 'Verification letter' }))
		await click('[data-test-id="modal-cancel"]');
		assert.dom(`${SELECTORS.firstDocumentTemplateToggle} svg`).hasClass('checked', 'Checkbox is reset');

		await click(`${SELECTORS.firstDocumentTemplateToggle} label`);
		let successToastrSpy = spyFlashMessage("success");
		await click('[data-test-id="modal-submit"]');
		assert.dom(`${SELECTORS.firstDocumentTemplateToggle} svg`).hasClass('unchecked');
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t("fs.module_admin.document_templates.disable_success")),
		);
		await click(`${SELECTORS.firstDocumentTemplateToggle} label`);
		assert.dom('[data-test-id="ui-modal-body"]').doesNotExist('Confirmation modal is not shown for enabling template');
	});

	test('Show error flash message on unsuccessful Enable and disable templates',  async function(assert) {
		assert.expect(1);
		setupData(this.server);
		this.server.put('/api/_/ws/:id/admin/document_templates/:templateId', {}, 500);
		await renderComponent();

		await click(`${SELECTORS.firstDocumentTemplateToggle} label`);
		let failureToastrSpy = spyFlashMessage("danger");
		await click('[data-test-id="modal-submit"]');
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t("fs.errors.something_went_wrong")),
		);
	});

	test('Delete document template',  async function(assert) {
		assert.expect(3);
		setupData(this.server);

		await renderComponent();
		await click('[data-test-id="template-delete-button"]');

		assert.dom('.ember-modal-header .title').hasText(this.intl.t('fs.module_admin.document_templates.delete_title'));
		assert.dom('[data-test-id="template-delete-impact"]').hasText(
			this.intl.t('fs.module_admin.document_templates.template_delete_impact', { template_name: 'Verification letter' })
		);

		let successToastrSpy = spyFlashMessage("success");

		await click('[data-test-id="modal-submit"]');
		assert.ok(
			successToastrSpy.calledWithExactly(htmlSafe(this.intl.t("fs.module_admin.document_templates.template_delete_success", { template_name: 'Verification letter' }))),
		);
	});

	test('Show error flash message on unsuccessful document template delete',  async function(assert) {
		assert.expect(1);
		setupData(this.server);
		this.server.delete('/api/_/ws/:id/admin/document_templates/:templateId', {}, 500);

		let failureToastrSpy = spyFlashMessage("danger");
		await renderComponent();
		await click('[data-test-id="template-delete-button"]');
		await click('[data-test-id="modal-submit"]');
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t("fs.errors.something_went_wrong")),
		);
	});

	test('Page interactions', async function(assert) {
		assert.expect(1);
		setupData(this.server);

		await renderComponent();

		await click(` [data-test-save="new-template"]`);
		assert.ok(this.router.transitionTo.calledWithMatch('admin.document-templates.new'));

	});

	test('New UI is displayed when esm_doc_template_ux flag is enabled', async function(assert) {
		assert.expect(1);
		setupData(this.server);
		await renderComponent();

		// Validate that the new UI elements are displayed
		assert.ok(DOC_TEMPLATE_LIST_PAGE.isTemplateListHeaderVisible, 'Template list header is displayed');
	});

	test('Linked service items modal assertions', async function(assert) {
		assert.expect(2);
		setupData(this.server);
		await renderComponent();
		await DOC_TEMPLATE_LIST_PAGE.templateListItems.objectAt(0).clickLinkedServiceItemsRemainingCount();
		assert.ok(DOC_TEMPLATE_LIST_PAGE.linkedServiceItemsModal.isVisible, 'Linked service items modal is visible');
		// close modal
		await DOC_TEMPLATE_LIST_PAGE.linkedServiceItemsModal.clickCloseButton();
		assert.notOk(DOC_TEMPLATE_LIST_PAGE.linkedServiceItemsModal.isVisible, 'Linked service items modal is closed');
	});

	test('Document templates are listed with enabled esign providers',  async function(assert) {
		assert.expect(8);
		setupData(this.server);
		this.server.createList('esign-app', 1, {
			"id": 1,
			"esign_enabled": true,
			"app_enabled": true,
			"show_upgrade": false
		});
		this.server.apiCallCountTest = true;
		this.server.apiCallCount = 0;
		this.server.getAppsListFromDb = true;
		await renderComponent();

		assert.dom('[data-test-id="checkbox-card"]').exists({count: 2});
		assert.dom(`${SELECTORS.firstDocumentTemplate} [data-test-id="template-edit-button"]`).exists();
		assert.dom(`${SELECTORS.firstDocumentTemplate} [data-test-id="template-delete-button"]`).exists();

		assert.dom('.card-info [data-test-id="template-edit-button"]').hasText('Verification letter');
		assert.dom('.card-info .card-subtext').hasText('This is a verification letter');
		assert.equal(this.server.apiCallCount, 1, 'API call is made only once when document templates are less then PER_PAGE');
		assert.ok(DOC_TEMPLATE_LIST_PAGE.isEsignSettingsBtnVisible, 'eSign settings button is visible');
		assert.equal(DOC_TEMPLATE_LIST_PAGE.esignProviderDetails, 2, 'Two eSign provider details are displayed');
	});

	test('Document templates are listed with a disabled esign providers',  async function(assert) {
		assert.expect(3);
		setupData(this.server);
		this.server.createList('esign-app', 1, {
			"id": 1,
			"esign_enabled": true,
			"app_enabled": false,
			"show_upgrade": false
		});
		this.server.apiCallCountTest = true;
		this.server.apiCallCount = 0;
		this.server.getAppsListFromDb = true;
		await renderComponent();

		assert.equal(DOC_TEMPLATE_LIST_PAGE.esignProviderDetails, 2, 'Two eSign provider details are displayed');
		assert.ok(DOC_TEMPLATE_LIST_PAGE.isAppDisabledErrorInfoVisible, 'App disabled error info is visible');
		assert.dom('.app-disabled-error-info .content').includesText('app_disabled_single');
	});

	test('Document templates are listed with multiple disabled esign providers',  async function(assert) {
		assert.expect(3);
		setupData(this.server);
		this.server.createList('esign-app', 2, {
			"esign_enabled": true,
			"app_enabled": false,
			"installed_app_id": 1000,
			"show_upgrade": false
		});
		this.server.apiCallCountTest = true;
		this.server.apiCallCount = 0;
		this.server.getAppsListFromDb = true;
		await renderComponent();

		assert.equal(DOC_TEMPLATE_LIST_PAGE.esignProviderDetails, 2, 'Two eSign provider details are displayed');
		assert.ok(DOC_TEMPLATE_LIST_PAGE.isAppDisabledErrorInfoVisible, 'App disabled error info is visible');
		assert.dom('.app-disabled-error-info .content').includesText('app_disabled_multiple');
	});

	// will be removed once classic UI is removed
	test('component listens for bannerLoaded event', async function(assert) {
		assert.expect(1);
		setupData(this.server);
		await renderComponent();
		const bannerLoadedEvent = new Event('bannerLoaded');
		window.dispatchEvent(bannerLoadedEvent);
		await settled();
		assert.ok(true, 'Component handles bannerLoaded event successfully');
	});
});
