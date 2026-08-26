import { create, collection, fillable, clickable } from 'ember-cli-page-object';

export default create({
	advancedQueryFormSection: {
		scope: '[data-test-id="adv-view-query-form-section"]',
		addAssociationBtn: {
			scope:
				'[data-test-id="add-association-dropdown-container"] .ember-basic-dropdown-trigger',
		},
		addAssociationDropdown: {
			scope: '[data-test-id="associations-dropdown-list"]',
			btnListItems: collection('.btn-list-item'),
		},
		filterSectionContainer: collection('.filter-section-container', {
			addField: {
				scope: '[data-test-id="add-condition"]',
			},
			dropdownList: {
				scope: '[data-test-id="rule-field-dropdown-list"]',
				options: collection('.ember-power-select-option'),
			},
			inputValueField: {
				scope: '[data-test-id="adv-filter-value-field"] input',
			},
			optionsList: {
				scope: '.ember-power-select-multiple-list',
				option: collection('.ember-power-select-option'),
			},
			multipleSelectedValueOptions: {
				scope:
					'.ember-power-select-multiple-trigger .ember-power-select-multiple-options',
			},
			itaminputValueField: {
				scope: '[data-test-id="adv-filter-value-field"] .ember-basic-dropdown-trigger--in-place',
			},
			itamoptionsList: {
				scope: '.ember-power-select-single-list',
				option: collection('.ember-power-select-option'),
			},

		}),
		itamAssociatedInvenotryFilterSectionContainer: collection('[id="query-filter-section-associated_inventory"] .add-associated_inventory-filter-conditions', {
			addField: {
				scope: '[data-test-id="add-condition"]',
			},
			dropdownList: {
				scope: '[data-test-id="rule-field-dropdown-list"]',
				options: collection('.ember-power-select-option'),
			},
			inputValueField: {
				scope: '[data-test-id="adv-filter-value-field"] .ember-basic-dropdown-trigger--in-place',
			},
			optionsList: {
				scope: '.ember-power-select-single-list',
				option: collection('.ember-power-select-option')
			}
		}),
		enhancedNestedFilterContainer: collection('.nested-filter-row', {
			dropdown: {
				scope: '[data-test-id="key-dropdown"] input'
			},
			dropdownField: {
				scope: '.ember-basic-dropdown-content-wormhole-origin',
				options: collection('.ember-power-select-option'),
			},
			conditionList: {
				scope: '[data-test-id="condition-dropdown"] input'
			},
			inputValueField: {
				scope: '[data-test-id="adv-filter-value-field"] input',
			},
			autocomplete: {
				scope: '[data-test-id="adv-filter-value-field"]',
				fillIn: fillable('input[type="search"]'),
			},
			optionsList: {
				scope: '.ember-power-select-multiple-list',
				option: collection('.ember-power-select-option'),
			}
		}),
		itamImpactedServicesFilterSectionContainer: collection('[id="query-filter-section-impacted_itam_services"] .add-impacted_itam_services-filter-conditions', {
			addField: {
				scope: '[data-test-id="add-condition"]',
			},
			dropdownList: {
				scope: '[data-test-id="rule-field-dropdown-list"]',
				options: collection('.ember-power-select-option'),
			},
			inputValueField: {
				scope: '[data-test-id="adv-filter-value-field"] input[type="search"]',
			},
			autocomplete: {
				scope: '[data-test-id="adv-filter-value-field"]',
				fillIn: fillable('input[type="search"]'),
			},
		}),
		wsDropdown: {
			scope: '#adv-filter-ws',
			dropdownTrigger: {
				scope: '.ember-basic-dropdown-trigger',
			},
			options: {
				scope: '.ember-power-select-single-list',
				option: collection('.ember-power-select-option'),
			},
		},
		/** Ticket entity rows in advanced filter (field / operator / value) */
		ticketFilterSection: {
			filterRows: collection('.filter-row', {
				fieldKeyDropdown: clickable('[data-test-id="key-dropdown"] input'),
				conditionDropdown: clickable('[data-test-id="condition-dropdown"] input'),
			}),
			xlaScoreValueField: {
				scope: '#query-filter-section-ticket .condition-field-row-xla_score [data-test-id="adv-filter-value-field"]',
				fillIn: fillable('input'),
			},
			valueFieldPowerSelectSelector(fieldName) {
				return `#query-filter-section-ticket [data-test-field-name="${fieldName}"]`;
			},
			ruleFieldDropdownOptionSelector: '#query-filter-section-ticket [data-test-id="rule-field-dropdown-list"] .ember-power-select-option',
		},
	},
	resetBtn: {
		scope: '#adv-view-query-form-reset',
	},
	formFooter: {
		scope: '.module-adv-view-query-form-footer',
		applyFilterBtn: {
			scope: '[data-test-id="module-adv-view-query-form-submit"]',
			isDisabled: ('.disabled'),
		},
	},
	multiSelectWorkspaceField: {
		scope: '[data-test-field-name="selectedWorkspaces"]',
		selectedOptions: collection('.ember-power-select-multiple-options .ember-power-select-multiple-option'),
	}
});
