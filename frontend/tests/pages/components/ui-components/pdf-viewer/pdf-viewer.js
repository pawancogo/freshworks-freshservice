import {
	create,
	count,
	fillable,
	triggerable,
	value
} from 'ember-cli-page-object';

let SELECTORS = {
	pdfViewerContainer: '.pdfjs-pdf-viewer-container',
	pdfViewer: '.pdfjs-pdf-viewer',
	pdfPage: '.pdf-page-container canvas',
	pageNumInput: '[data-test-id="page-num"]',
	pageControles: '.pdf-controls',
};

export default create({
	pdfPageCount: count(SELECTORS.pdfPage),
	pageNumInput: fillable(SELECTORS.pageNumInput),
	pageNumInputValue: value(SELECTORS.pageNumInput),
	triggerPageNumInputEnterEvent: triggerable('keyup', SELECTORS.pageNumInput, { eventProperties: { keyCode: 13, key: 'Enter' } }),
	triggerPdfViewerMouseEnter: triggerable('mouseenter', SELECTORS.pdfViewer),
	triggerPdfViewerMouseLeave: triggerable('mouseleave', SELECTORS.pdfViewer)
});
