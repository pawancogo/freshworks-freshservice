import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import sinon from 'sinon';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import documentTemplate from "freshservice/utils/document-template";
import DOC_TEMPLATE_LIST_PAGE from 'freshservice/tests/pages/components/admin/document-templates/list';

module('Integration | Component | admin/document-templates/list/linked-service-items-modal/component', function (hooks) {
	const DOCUMENT_TEMPLATE = { id: 1, name: 'Test Template' };
	const WORKSPACE_ID = 2;
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		const ESM_TEST_ACCOUNT = {
			temp_features: [],
			currentWorkspaceId: WORKSPACE_ID,
		};
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubRouter();

		this.intl = this.owner.lookup('service:intl');
		set(this, 'currentAccount', this.owner.lookup('service:current-account'));
		this.router = this.owner.lookup('service:router');
		this.documentTemplate = DOCUMENT_TEMPLATE;
		const closeActionSpy = sinon.spy();
		this.set('closeActionSpy', closeActionSpy);
		set(this, 'sinon', getSinonContext());
		this.sinon.stub(documentTemplate, 'workspaceIdFromUrl').returns('8');

		this.server.linkedServiceItemsTotalEntries = 100;
	});

	async function renderComponent() {
		await render(hbs`
			<Admin::DocumentTemplates::List::LinkedServiceItemsModal
				@showLinkedServiceItemsModal = {{true}}
				@documentTemplate            = {{this.documentTemplate}}
				@modalTriggerId              = "modal-trigger-id"
				@closeAction                 = {{this.closeActionSpy}}
			/>
		`);
	}

	test('it renders the linked service items modal', async function (assert) {
		assert.expect(3);

		await renderComponent();
		assert.ok(DOC_TEMPLATE_LIST_PAGE.linkedServiceItemsModal.isVisible, 'The linked service items modal is visible');
		assert.equal(DOC_TEMPLATE_LIST_PAGE.linkedServiceItemsModal.serviceItems.length, 2, 'The linked service items are rendered');
		assert.equal(DOC_TEMPLATE_LIST_PAGE.linkedServiceItemsModal.pages.length, 4, 'Pagination is rendered');
	});

	test('throws error when api call fails', async function (assert) {
		assert.expect(1);
		const failureToastrSpy = spyFlashMessage("danger");
		this.server.get(`/api/_/ws/:workspace_id/admin/document_templates/:template_id/catalog_items`, () => {
			return new Response(500, {}, {});
		});

		await renderComponent();
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')),
			"API failed and error toast shown"
		);
	});

	test('pagination works correctly', async function (assert) {
		assert.expect(2);

		await renderComponent();
		assert.equal(DOC_TEMPLATE_LIST_PAGE.linkedServiceItemsModal.pages.objectAt(0).selectedPage, 1, 'The first page is selected by default');
		await DOC_TEMPLATE_LIST_PAGE.linkedServiceItemsModal.pages.objectAt(1).click();
		assert.equal(DOC_TEMPLATE_LIST_PAGE.linkedServiceItemsModal.pages.objectAt(1).selectedPage, 2, 'The second page is selected after clicking');
	});

	test('closeAction function should be called when closing the modal', async function (assert) {
		assert.expect(2);

		await renderComponent();
		assert.ok(DOC_TEMPLATE_LIST_PAGE.linkedServiceItemsModal.isVisible, 'The linked service items modal is visible');

		await DOC_TEMPLATE_LIST_PAGE.linkedServiceItemsModal.clickCloseButton();
		assert.ok(this.closeActionSpy.calledOnce, 'The closeAction function is called once');
	});
});
