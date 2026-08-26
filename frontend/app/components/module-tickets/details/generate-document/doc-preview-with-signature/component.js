import Component from '@glimmer/component';
import { action } from '@ember/object';
import { A } from '@ember/array';
import { SIGNATURE_PLACEHOLDER } from 'freshservice/constants/admin/document-templates/common';

export default class DocPreviewWithSignature extends Component {
	referencePdfHeight; // Actual PDF height in points (fixed for the document)
	referencePdfWidth; // Actual PDF width in points (fixed for the document)

	get pdfPageClass() {
		return this.args.signatureList?.length > 0 ? 'forced-light-theme' : '';
	}

	extractPdfDimensions() {
		const canvas = document.querySelector('#pdf-page-1 canvas');
		if (!canvas) return;

		const pdfWidth = parseFloat(canvas.dataset.pdfWidth);
		const pdfHeight = parseFloat(canvas.dataset.pdfHeight);

		if (pdfWidth && pdfHeight) {
			// Round to 2 decimal places to eliminate floating-point noise from PDF.js
			// This ensures consistency with standard PDF dimensions (e.g., A4: 841.89 x 595.28)
			this.referencePdfWidth = Math.round(pdfWidth * 100) / 100;
			this.referencePdfHeight = Math.round(pdfHeight * 100) / 100;
		}
	}

	/**
	 * This initializes signature placeholder in the signature preview by caculating the position
	 * of the placeholder to be placed on top of signature images generated and sent in signature-config
	 */
	@action
	initializeSignaturePlaceholder() {
		if (this.args.signatureList?.length > 0) {
			if (!this.referencePdfWidth || !this.referencePdfHeight) {
				this.extractPdfDimensions();
			}

			let signatureInfo = A(this.args.signatureList);
			signatureInfo.forEach((esign) => {
				if (!document.querySelector(`#sign-${esign.id}`)) {
					let signatureNode = document.createElement('div');
					signatureNode.setAttribute('id', `sign-${esign.id}`);
					signatureNode.classList.add('signature-shell');
					signatureNode.innerHTML = SIGNATURE_PLACEHOLDER;
					signatureNode.querySelector('.info .sign-label').innerText = esign.name;
					signatureNode.style.left = `${(esign.x / this.referencePdfWidth) * 100}%`;
					signatureNode.style.top = `${(esign.y / this.referencePdfHeight) * 100}%`;
					signatureNode.style.height = `${(esign.height / this.referencePdfHeight) * 100}%`;
					signatureNode.style.width = `${(esign.width / this.referencePdfWidth) * 100}%`;
					document
						.querySelector(`#pdf-page-${esign.page}`)
						?.appendChild(signatureNode);
				}
			});
		}
	}
}
