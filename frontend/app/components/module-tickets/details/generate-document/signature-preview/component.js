import Component from '@glimmer/component';
import { action } from '@ember/object';
import { A } from '@ember/array';

const SIGNATURE_PLACEHOLDER = `
	<div class="info">
		<img id="shell-img" src="/a/assets/images/document-templates/esign.svg">
		<span class="sign-label"></span>
	</div>
`;

const REFERENCE_PAGE_HEIGHT = 792;
const REFERENCE_PAGE_WIDTH = 612;

export default class SignaturePreview extends Component {
	/**
	 * This initializes signature placeholder in the signature preview by caculating the position
	 * of the placeholder to be placed on top of signature images generated and sent in signature-config
	 */
	@action
	initializeSignaturePlaceholder() {
		let signatureInfo = A(this.args.signatureList);
		signatureInfo.forEach((esign) => {
			if (!document.querySelector(`#sign-${esign.id}`)) {
				let signatureNode = document.createElement('div');
				signatureNode.setAttribute('id', `sign-${esign.id}`);
				signatureNode.classList.add('signature-shell');
				signatureNode.innerHTML = SIGNATURE_PLACEHOLDER;
				signatureNode.querySelector('.info .sign-label').innerText = esign.name;
				signatureNode.style.left = `${(esign.x / REFERENCE_PAGE_WIDTH) * 100}%`;
				signatureNode.style.top = `${(esign.y / REFERENCE_PAGE_HEIGHT) * 100}%`;
				signatureNode.style.height = `${
					(esign.height / REFERENCE_PAGE_HEIGHT) * 100
				}%`;
				signatureNode.style.width = `${
					(esign.width / REFERENCE_PAGE_WIDTH) * 100
				}%`;
				document
					.querySelector(`#page-${esign.page}`)
					?.appendChild(signatureNode);
			}
		});
	}
}
