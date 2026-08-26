import { create, hasClass } from 'ember-cli-page-object';

export default create({
	showModalAction: {
		modal: {
			scope: '.ember-modal-dialog',
			isFullHeight: hasClass('marketplace-side-modal-full-height'),
			header: {
				title: {
					scope: '#modal-title',
				},
			}
		}
	}
});
