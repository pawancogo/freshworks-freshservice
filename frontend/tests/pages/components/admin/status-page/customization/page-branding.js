import {
	create,
	count
} from "ember-cli-page-object";

export default create({
	content: {
		scope: '.page-branding-section',
		title: {
			scope: '.title-section h2'
		},
		form: {
			scope: 'form',
			fieldsCount: count('.form-field.branding-content'),
			bodyBgColor: {
				scope: '[data-test-id="body_bg_color"]',
				label: {
					scope: 'label'
				},
				colorPicker: {
					scope: '.color-container input'
				},
				input: {
					scope: '[data-test-field-name="body_bg_color"] input'
				},
				error: {
					scope: '[data-test-field-name="body_bg_color"] .form-field--errors'
				}
			},
			buttonBgColor: {
				scope: '[data-test-id="button_bg_color"]',
				label: {
					scope: 'label'
				},
				colorPicker: {
					scope: '.color-container input'
				},
				input: {
					scope: '[data-test-field-name="button_bg_color"] input'
				},
				error: {
					scope: '[data-test-field-name="button_bg_color"] .form-field--errors'
				}
			},
			linkColor: {
				scope: '[data-test-id="link_color"]',
				label: {
					scope: 'label'
				},
				colorPicker: {
					scope: '.color-container input'
				},
				input: {
					scope: '[data-test-field-name="link_color"] input'
				},
				error: {
					scope: '[data-test-field-name="link_color"] .form-field--errors'
				}
			},
			headingFont: {
				scope: '[data-test-id="heading_font"]',
				dropdown: {
					scope: '.ember-power-select-trigger'
				},
				firstOption: {
					scope: '.ember-power-select-option[data-option-index="0"]'
				},
				systemFontOption: {
					scope: '.ember-power-select-option[data-option-index="18"]'
				},
				selectedItem: {
					scope: '.ember-power-select-selected-item span'
				},
				optionsCount: count('.ember-power-select-option')
			}
		}
	},
	footer: {
		scope: '#status-page-customization-footer',
		cancel: {
			scope: '.form-button--reset'
		},
		submit: {
			scope: '.form-button--submit'
		}
	},
	discardPopup: {
		scope: '.cancel-confirmation-modal',
		title: {
			scope: '.title'
		},
		footer: {
			scope: '.ember-modal-footer',
			submit: {
				scope: '[data-test-id="modal-submit"]'
			},
			cancel: {
				scope: '[data-test-id="modal-cancel"]'
			}
		}
	}
});