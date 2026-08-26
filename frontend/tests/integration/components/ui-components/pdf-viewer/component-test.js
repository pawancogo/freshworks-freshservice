import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setProperties } from '@ember/object';
import { tick } from 'freshservice/tests/lib/utils';
import pdfViewerUtils from 'freshservice/tests/pages/components/utils/pdf-viewer';
import pdfViewer from 'freshservice/tests/pages/components/ui-components/pdf-viewer/pdf-viewer';

async function renderComponent(_this) {
	setProperties(_this, { pdfUrl: { data: atob(pdfViewerUtils.base64Pdf) } });
	await render(hbs `<UiComponents::PdfViewer @url={{this.pdfUrl}}/>`);
	await waitFor('.all-pages-loaded', { timeout: 3000 });
}

module('Integration | Component | ui-components | pdf-viewer', function(hooks) {

	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	test('Should render all pages in pdf', async function(assert) {
		await renderComponent(this);
		assert.equal(pdfViewer.pdfPageCount, 2, 'Two pages loaded');
	});

	skip('Should jump to user specified page on page number input', async function(assert) {
		await renderComponent(this);
		let mostVisiblePage = pdfViewerUtils.getMostVisiblePage();
		assert.equal(mostVisiblePage.dataset.page, 1, 'Page 1 is visible');
		await pdfViewer.pageNumInput(2);
		await pdfViewer.triggerPageNumInputEnterEvent();
		mostVisiblePage = pdfViewerUtils.getMostVisiblePage();
		assert.equal(mostVisiblePage.dataset.page, 2, 'Page 2 is visible');
	});

	test('Should show most visible page, page number in the page number input field', async function(assert) {
		await renderComponent(this);
		let mostVisiblePage = pdfViewerUtils.getMostVisiblePage();
		assert.equal(mostVisiblePage.dataset.page, pdfViewer.pageNumInputValue, 'Page 1 is shown in page number input field');
		document.getElementById('pdf-page-2').scrollIntoView();
		await settled();
		await tick(500);
		mostVisiblePage = pdfViewerUtils.getMostVisiblePage();
		assert.equal(mostVisiblePage.dataset.page, pdfViewer.pageNumInputValue, 'Page 2 is shown in page number input field');
	});

	test('Should reset to current page number, if the given page number was out of bounds', async function(assert) {
		await renderComponent(this);
		await pdfViewer.pageNumInput(2);
		await pdfViewer.triggerPageNumInputEnterEvent();
		await settled();
		assert.equal(pdfViewer.pageNumInputValue, 2, 'Page number was set to 2');
		await pdfViewer.pageNumInput(100);
		await pdfViewer.triggerPageNumInputEnterEvent();
		await settled();
		assert.equal(pdfViewer.pageNumInputValue, 2, 'Page number has be reset to 2');
	});

	test('Should show and hide page controles on mouseover and mouseleave', async function(assert) {
		await renderComponent(this);
		assert.dom('.pdf-controls').hasClass('show-controls', 'Page controles are shown');
		await pdfViewer.triggerPdfViewerMouseEnter();
		await waitFor('.hide-controls');
		await settled();
		assert.dom('.pdf-controls').hasClass('hide-controls', 'Page controles are hidden');
		await pdfViewer.triggerPdfViewerMouseLeave();
		await settled();
		assert.dom('.pdf-controls').hasClass('show-controls', 'Page controles are shown');
	});

	test('Should hide page controles after page scroll stops', async function(assert) {
		await renderComponent(this);
		await pdfViewer.triggerPdfViewerMouseEnter();
		await settled();
		await waitFor('.hide-controls', { timeout: 3000 });
		assert.dom('.pdf-controls').hasClass('hide-controls', 'Page controles are hidden');
		
		await document.getElementById('pdf-page-2').scrollIntoView();
		await tick(1000);
		await waitFor('.hide-controls', { timeout: 3000 });
		assert.dom('.pdf-controls').hasClass('hide-controls', 'Page controles are hidden');
	});

});
