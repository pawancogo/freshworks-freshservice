import { create, isVisible, count } from 'ember-cli-page-object';

export default create({
	documentPreviewContainerExists: isVisible('[data-test-id="document-preview-wrapper"]'),
	pdfPreviewExists: isVisible('.pdfjs-pdf-viewer.all-pages-loaded'),
	signaturePlaceholderExists: isVisible('.signature-shell'),
	signaturePlaceholderCount: count('.signature-shell')
});
