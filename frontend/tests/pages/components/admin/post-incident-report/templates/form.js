import { create } from 'ember-cli-page-object';
import { fillInFroalaEditor } from 'ember-froala-editor/test-support';

const EDITOR_SELECTOR = '.fr-box';

export default create({
	templateContainer: {
		scope: '.post-incident-report-template-container',
		pageSubheader: {
			scope: '.page-subheader',
			title: {
				scope: '.sub-header-title-section',
				editBtn: {
					scope: '.edit-btn'
				}
			},
			editorToolbar: {
				scope: '.pir-template-editor-toolbar',
				insertPlaceholder: {
					scope: '.insert-placeholder-container',
				},
			},
		},
		loader: {
			scope: '.loader',
			loaderText: {
				scope: '.loader-text',
			},
		},
		editorContainer: {
			scope: '.template-editor-container',
			form: {
				scope: '.post-incident-report-template-form',
				templateContent: {
					scope: '.fr-element',
				},
				templateContentError: {
					scope: '.form-field--errors',
				},
			},
		},
		footer: {
			scope: '.post-incident-report-template-footer',
			save: {
				scope: '[data-test-id="save-pir-template-btn"]',
			},
			cancel: {
				scope: '[data-test-id="cancel-pir-template-btn"]',
			},
		},
	},
	cancelPirTemplateModal: {
		scope: '.dirty-route-cancel-confirmation-modal',
		cancelModal: {
			scope: '[data-test-id="modal-cancel"]',
		},
		submitModal: {
			scope: '[data-test-id="modal-submit"]',
		},
	},
	editTitleModal: {
		scope: '.title-form-modal',
		title: {
			scope: '.title',
		},
		form: {
			scope: '.title-modal-form',
			editField: {
				scope: '.text-field',
				input: {
					scope: 'input',
				},
			},
		},
		footer: {
			scope: '.title-modal-form-footer',
			cancelBtn: {
				scope: '[data-test-id="cancel-btn"]',
			},
			saveBtn: {
				scope: '[data-test-id="save-btn"]',
			},
		}
	},
	fillInEditor(content) {
		return fillInFroalaEditor(EDITOR_SELECTOR, content);
	}
});
