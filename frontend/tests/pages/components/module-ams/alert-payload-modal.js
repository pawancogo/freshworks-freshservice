import { create, text } from 'ember-cli-page-object';

export default create({
	scope: '.ember-modal-dialog.alert-log-payload-modal',
  payload: text('.alert-log-payload pre'),
	footer: {
		scope: '.alert-log-payload-footer',
		close: {
			scope: '.btn:not(.btn-primary)'
		},
		copy: {
			scope: '.copy-btn'
		}
	}
});
