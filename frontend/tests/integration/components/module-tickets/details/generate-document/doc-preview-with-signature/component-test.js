import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor, find, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setProperties, set } from '@ember/object';
import pdfViewerUtils from 'freshservice/tests/pages/components/utils/pdf-viewer';
import pdfViewer from 'freshservice/tests/pages/components/ui-components/pdf-viewer/pdf-viewer';

async function renderComponent(_this) {
    setProperties(_this, {
        attachmentUrl: {
            data: atob(pdfViewerUtils.base64Pdf),
        },
        signatureList: [{
            "x": 72.37844940867281,
            "y": 622.7451776649746,
            "id": 1,
            "name": "Sign here",
            "page": 1,
            "order": 0,
            "width": 80.42049934296978,
            "height": 16.885279187817257
        }]
    });
    await render(hbs`<ModuleTickets::Details::GenerateDocument::DocPreviewWithSignature @url={{this.attachmentUrl}} @signatureList={{this.signatureList}} />`);
    await waitFor('.all-pages-loaded', { timeout: 3000 });
}

module('Integration | Component | module-tickets/details/generate-document/doc-preview-with-signature', function (hooks) {

    setupRenderingTest(hooks);
    setupSinonSandbox(hooks);
    setupTranslations(hooks);

    hooks.beforeEach(function() {
        set(this, 'sinon', getSinonContext());
    });

    test('Should render all pages in pdf with signature info', async function (assert) {
        await renderComponent(this);
        assert.equal(pdfViewer.pdfPageCount, 2, 'Two pages loaded');
        assert.dom('#sign-1').exists('Signature info is present');
    });

    test('Signature placeholder positioning uses percentage-based values', async function (assert) {
        await renderComponent(this);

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

    test('Should render signature with correct label', async function (assert) {
        await renderComponent(this);

        assert.dom('#sign-1 .info .sign-label').hasText('Sign here', 'Signature label is correctly displayed');
    });

    test('Should not render signature when signatureList is empty', async function (assert) {
        setProperties(this, {
            attachmentUrl: {
                data: atob(pdfViewerUtils.base64Pdf),
            },
            signatureList: []
        });
        await render(hbs`<ModuleTickets::Details::GenerateDocument::DocPreviewWithSignature @url={{this.attachmentUrl}} @signatureList={{this.signatureList}} />`);
        await waitFor('.all-pages-loaded', { timeout: 3000 });

        assert.dom('.signature-shell').doesNotExist('No signature shell is rendered when list is empty');
    });

    test('Should render multiple signatures on same page', async function (assert) {
        setProperties(this, {
            attachmentUrl: {
                data: atob(pdfViewerUtils.base64Pdf),
            },
            signatureList: [
                {
                    "x": 72.37844940867281,
                    "y": 622.7451776649746,
                    "id": 1,
                    "name": "Sign1",
                    "page": 1,
                    "order": 0,
                    "width": 80.42049934296978,
                    "height": 16.885279187817257
                },
                {
                    "x": 200,
                    "y": 400,
                    "id": 2,
                    "name": "Sign2",
                    "page": 1,
                    "order": 1,
                    "width": 100,
                    "height": 20
                }
            ]
        });
        await render(hbs`<ModuleTickets::Details::GenerateDocument::DocPreviewWithSignature @url={{this.attachmentUrl}} @signatureList={{this.signatureList}} />`);
        await waitFor('.all-pages-loaded', { timeout: 3000 });

        assert.dom('#sign-1').exists('First signature is present');
        assert.dom('#sign-2').exists('Second signature is present');
        assert.dom('#sign-1 .info .sign-label').hasText('Sign1', 'First signature has correct label');
        assert.dom('#sign-2 .info .sign-label').hasText('Sign2', 'Second signature has correct label');
    });

    test('extractPdfDimensions handles missing canvas gracefully', async function (assert) {
        setProperties(this, {
            attachmentUrl: {
                data: atob(pdfViewerUtils.base64Pdf),
            },
            signatureList: [{
                "x": 72.37844940867281,
                "y": 622.7451776649746,
                "id": 1,
                "name": "Sign here",
                "page": 1,
                "order": 0,
                "width": 80.42049934296978,
                "height": 16.885279187817257
            }]
        });

        // Stub querySelector to return null for canvas selector to test the guard clause
        const originalQuerySelector = document.querySelector.bind(document);
        this.sinon.stub(document, 'querySelector').callsFake((selector) => {
            if (selector === '#pdf-page-1 canvas') {
                return null;
            }
            return originalQuerySelector(selector);
        });

        await render(hbs`<ModuleTickets::Details::GenerateDocument::DocPreviewWithSignature @url={{this.attachmentUrl}} @signatureList={{this.signatureList}} />`);
        await waitFor('.all-pages-loaded', { timeout: 3000 });
        await settled();

        // The component should handle missing canvas gracefully without throwing errors
        assert.ok(true, 'Component rendered without throwing error when canvas is missing');
    });

});
