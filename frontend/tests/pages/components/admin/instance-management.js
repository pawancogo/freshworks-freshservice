import {
	create, clickable, fillable, text, hasClass,
	isVisible, attribute, collection, is
} from 'ember-cli-page-object';

export default create({

	SANDBOX: {
		createBtn: clickable('#create-sandbox-btn'),
		editBtn: clickable('[data-test-id="edit-sandbox"]'),
		deleteBtn: clickable('[data-test-id="delete-sandbox"]'),
		INLINE_MESSAGE: {
			scope: '.inline-messages.instance-downgrade-warning',
			isVisible: isVisible(),
			changePreferenceButton: {
				scope: '.alert-content > div > button',
				isVisible: isVisible(),
				click: clickable()
			},
			gotoProdLink: {
				scope: '> .alert-content > div > p > a',
				isVisible: isVisible(),
				href: attribute('href')
			}
		},
		CARD: {
			scope: '.instance-card',
			immediateDeleteButton: {
				scope: '> .actions > button.btn',
				isVisible: isVisible(),
				click: clickable()
			}
		},
		DELETE_MODAL: {
			scope: '.delete-instance-modal',
			confirmInstanceName: {
				scope: '[data-test-field-name="deleteInstanceName"]',
				isVisible: isVisible(),
				enterInstanceName: fillable('input')
			},
			submitBtn: {
				scope: '[data-test-id="modal-submit"]',
				disabled: hasClass('disabled'),
				click: clickable()
			},
		},
		DOWNGRADE_PREFERENCE_MODAL: {
			scope: '.instance-downgrade-preference-modal',
			isVisible: isVisible(),
			items: {
				scope: '.selectable-instance-card',
				all: collection('input[type="checkbox"]', {
					isSelected: is(':checked'),
					toggle: clickable()
				}),
				selected: collection('input[type="checkbox"]:checked')
			},
			footer: {
				scope: '.ember-modal-footer',
				submitButton: {
					scope: '[data-test-id="modal-submit"]',
					isDisabled: hasClass('disabled'),
					click: clickable()
				},
				cancelButton: {
					scope: '[data-test-id="modal-cancel"]',
					click: clickable()
				},
				hasErrorMessage: isVisible('.error-text')
			}
		},
		FORM: {
			nameField: fillable('input[name="cloned-instance[name]"]'),
			descField: fillable('textarea[name="cloned-instance[description]"]'),
			submitBtn: clickable('#instance-form-footer button[type="submit"]'),
			closeBtn: clickable('.clone-instance-form .ember-modal-close')
		},
		feedbackBtn: clickable('button[data-test-id="sandbox-feedback-button"]'),
		feebackContent: fillable('.feedback-widget textarea'),
		feedbackSubmitBtn: clickable('.feedback-widget button[type="submit"]')
	},

	CONFIG_SETS: {
		createBtn: clickable('#create-config-btn'),
		deleteConfirmBtn: clickable('.ember-modal-confirm [data-test-id="modal-submit"]'),
		FORM: {
			nameField: fillable('input[name="config-set[name]"]'),
			descField: fillable('textarea[name="config-set[description]"]'),
			targetField: fillable('[data-test-field-name="targetInstanceId"]'),
			submitBtn: clickable('#config-set-footer button[type="submit"]'),
			closeBtn: clickable('.config-set-form .ember-modal-close')
		},
		configTypesNavGroup: clickable('.ui-components-side-nav li.has-group'),
		configTypesNavGroupBtn: clickable('.ui-components-side-nav li.has-group ul ul .side-nav-item'),
		cofigTypessNavFirstItemText: text('.ui-components-side-nav-container > nav > ul > li:first-child'),
		configTypesNavItems: collection('.ui-components-side-nav > ul > li', {
			dataTestId: attribute('data-test-id'),
			navItemBtn: {
				scope: '.side-nav-item',
				click: clickable()
			}
		}),
		configsFilterBtn: clickable('#view-query-form-trigger'),
		configsFilterResetBtn: clickable('#reset-config-filter'),
		configsFilterCancelBtn: clickable('#cancel-config-filter'),
		configsFilterApplyBtn: clickable('#apply-config-filter'),
		configsTableSelectAll: clickable('.configurations-table [data-test-id="table-select-all"] input[type="checkbox"]'),
		configsTableSelectFirstRecord: clickable('.configurations-table tbody input[type="checkbox"]'),
		configsTableSelectSecondRecord: clickable('.configurations-table tbody tr:nth-child(3) input[type="checkbox"]'),
		configsSelectedCount: text('.configuration-footer .ember-badge-count'),
		dependencyModalCloseBtn: clickable('.dependency-modal .ember-modal-close'),
		addDependenciesBtn: clickable('.dependency-modal button[type="submit"]'),
		configsSavebtn: clickable('#save-configs'),
		syncConfigsBtn: clickable('#sync-configs'),
		isJourneysInfoMessageVisible: isVisible('.journeys-info-message'),
		isJourneysMaxLimitWarningMessageVisible: isVisible('.journeys-max-limit-warning-message'),
		configsTableRows: collection('.configurations-table tbody tr', {
			configRowCheckbox: {
				scope: 'td:first-child input[type="checkbox"]',
				click: clickable(),
				isDisabled: attribute('disabled')
			}
		})
	}
});
