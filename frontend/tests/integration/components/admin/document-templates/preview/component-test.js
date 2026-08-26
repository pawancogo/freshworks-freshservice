import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { A } from '@ember/array';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import workspace from "freshservice/utils/workspace";
import pdfViewerUtils from 'freshservice/tests/pages/components/utils/pdf-viewer';
import documentPreview from 'freshservice/tests/pages/components/admin/document-templates/preview';

module('Integration | Component | admin/document-templates/preview/component', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		stubCurrentUser();
		stubCurrentAccount();

		set(this, 'store', this.owner.lookup('service:store'));
		this.intl = this.owner.lookup('service:intl');
		set(this, 'currentAccount', this.owner.lookup('service:current-account'));
		set(this, 'currentUser', this.owner.lookup('service:current-user'));
		set(this, 'sinon', getSinonContext());
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8/');
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`
			<Admin::DocumentTemplates::Preview @model={{this.model}} />`);
	}

	test('Should render the pdf attachment in the model and without signature', async function(assert) {
		assert.expect(3);
		
		set(this, 'model', {
			id: '1',
			pdfAttachment: {
				attachment_url: { data: atob(pdfViewerUtils.base64Pdf) }
			},
			configs: null
		});
		await renderComponent();
		assert.ok(documentPreview.documentPreviewContainerExists, 'Document preview container is rendered');
		await waitFor('.pdfjs-pdf-viewer.all-pages-loaded');
		assert.ok(documentPreview.pdfPreviewExists, 'PDF preview is rendered');
		assert.notOk(documentPreview.signaturePlaceholderExists, 'Signature placeholder is not rendered');
	});

	test('Should render the pdf attachment from api and with signature', async function(assert) {
		assert.expect(3);
		
		set(this, 'model', {
			id: '1',
			attachments: A([ { id: '1', name: 'document.docx' } ]),
			signatureInfo: [{
				'x': 77.248,
				'y': 628.2692307692307,
				'id': 1,
				'name': 'Sign1',
				'page': 1,
				'order': 0,
				'width': 108.8,
				'height': 22.846153846153847
			}]
		});
		await renderComponent();
		assert.ok(documentPreview.documentPreviewContainerExists, 'Document preview container is rendered');
		await waitFor('.signature-shell');
		assert.ok(documentPreview.pdfPreviewExists, 'PDF preview is rendered');
		assert.equal(documentPreview.signaturePlaceholderCount, 1, 'Signature placeholder count is correct');
	});

	test('Should throw error while fetching the pdf attachment from api', async function(assert) {
		assert.expect(2);
		
		set(this, 'model', {
			id: '1',
			attachments: A([ { id: '1', name: 'document.docx' } ]),
			configs: null
		});
		this.server.pdfProgressError = true;
		let errorToastrSpy = spyFlashMessage("danger");
		await renderComponent();
		assert.notOk(documentPreview.pdfPreviewExists, 'PDF preview is not rendered');
		assert.ok(errorToastrSpy.calledOnce, 'Error toaster is shown');
	});

});
