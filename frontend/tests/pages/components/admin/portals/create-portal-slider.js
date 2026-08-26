import { create, fillable, clickable, text } from 'ember-cli-page-object';

export default create({
	scope: '.create-portal-slider',

	portalNameInput: {
		scope: '[data-test-id="portal-name-input"]',
		fillIn: fillable()
	},

	workspaceMappingTrigger: {
		scope: '[data-test-id="workspace-mapping-select"] .ember-power-select-trigger'
	},

	workspaceMultiSelectTrigger: {
		scope: '[data-test-id="workspace-multi-select"] .ember-power-select-trigger'
	},

	portalNameError: {
		scope: '.create-portal-form .form-group.form-field--has-errors p.form-field--errors',
		text: text()
	},

	workspacesError: {
		scope: '.workspace-select-group.form-field--has-errors p.form-field--errors',
		text: text()
	},

	submitBtn: clickable('[data-test-id="modal-submit"]'),
	cancelBtn: clickable('[data-test-id="modal-cancel"]')
});
