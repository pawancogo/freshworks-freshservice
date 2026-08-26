import {
	create,
	fillable,
	isVisible,
	clickable,
	collection,
	attribute,
	text,
	value,
	is,
	triggerable,
} from 'ember-cli-page-object';
import { click } from '@ember/test-helpers';
import { clickTrigger as basicDropdownClickTrigger } from 'ember-basic-dropdown/test-support/helpers';

export default create({
	scope: '[data-test-id=po-form]',
	isNameDisabled: is(':disabled', '[data-test-field-name=name] input'),
	fillName: fillable('[data-test-field-name=name] input'),
	isOrderNumberDisabled: is(':disabled', '[data-test-field-name=poNumber] input'),
	fillOrderNumber: fillable('[data-test-field-name=poNumber] input'),
	vendorDetails: value('[data-test-field-name=vendorDetails] textarea'),
	vendorFieldAriaDisabled: attribute('aria-disabled', '[data-test-field-name=vendorId] .ember-basic-dropdown-trigger'),
	vendorField: attribute('[data-test-field-name=vendorId]'),
	vendorOptions: collection('[data-test-field-name=vendorId] .ember-power-select-option'),
	currencyFieldAriaDisabled: attribute('aria-disabled', '[data-test-field-name=poCurrencyId] .ember-basic-dropdown-trigger'),
	workspaceFieldAriaDisabled: attribute('aria-disabled', '[data-test-field-name="customField.workspace_id"] .ember-basic-dropdown-trigger'),
	workspaceField: clickable('[data-test-field-name="customField.workspace_id"] .ember-basic-dropdown-trigger'),
	workspaceOptions: collection('[data-test-field-name="customField.workspace_id"] .ember-power-select-option .ws-name'),
	fillShippingAddress: fillable('[data-test-field-name=shippingAddress] textarea'),
	billingAddressValue: value('[data-test-field-name=billingAddress] textarea'),
	fillBillingAddress: fillable('[data-test-field-name=billingAddress] textarea'),
	markSameAddressChecked: clickable('[data-test-id=same-address] label'),
	
	// Address dropdown interactions
	shippingAddressDropdown: {
		trigger: clickable('.address-field .flex-column:first-child .address-location-trigger'),
		placeholder: text('.address-field .flex-column:first-child .address-location-trigger .address-trigger'),
		options: collection('.address-location-dropdown .ember-power-select-option'),
		selectOption: async (index) => await click(`.address-location-dropdown .ember-power-select-option:nth-child(${index + 1})`),
	},
	billingAddressDropdown: {
		trigger: clickable('.address-field .flex-column:nth-child(2) .billing-address-trigger'),
		placeholder: text('.address-field .flex-column:nth-child(2) .billing-address-trigger .address-trigger'),
		options: collection('.address-location-dropdown .ember-power-select-option'),
		selectOption: async (index) => await click(`.address-location-dropdown .ember-power-select-option:nth-child(${index + 1})`),
	},
	fillTermsAndConditions: fillable('[data-test-field-name="customField.terms_and_conditions"] textarea'),
	fillCount: fillable('[data-test-field-name="customField.count"] input'),
	itemTableHeaders: collection('[data-test-id=po-items-table] .lt-head .lt-column'),
	itemTableRows: collection('[data-test-id=po-items-table] .lt-row', {
		cells: collection('.lt-cell', {
			openProductSoftwareDropdown: async (row) =>
				await basicDropdownClickTrigger(`[data-test-id=po-items-table] .lt-row:nth-child(${row}) .po-product-software-dd`),
			fillText: fillable('input'),
			inputValue: value('input'),
			triggerSearch: triggerable('keyup', 'input'),
		}),
	}),
	isAddNewItemBtnVisible: isVisible('[data-test-id=po-new-item]'),
	addNewItemRow: clickable('[data-test-id=po-new-item]'),
	addNewItem: clickable('[data-test-id=po-new-item]'),
	productSoftwareAccordionItems: collection('[data-test-id="product-software-collapsible"] .ui-accordion-item', {
		options: collection('.basic-dropdown-item'),
		toggleCollapse: clickable('[data-test-id="ui-accordion-trigger"]'),
	}),
	subTotalAmount: text('[data-test-id=po-items-subtotal]'),
	totalAmount: text('[data-test-id=po-items-total]'),
	helpdeskCost: text('[data-test-id=po-items-helpdesk-cost]'),
	isDiscountDisabled: is(':disabled', '[data-test-id=po-discount-input] input'),
	fillDiscount: fillable('[data-test-id=po-discount-input] input'),
	isTaxRateDisabled: is(':disabled', '[data-test-id=po-tax-rate-input] input'),
	fillTaxRate: fillable('[data-test-id=po-tax-rate-input] input'),
	isShippingCostDisabled: is(':disabled', '[data-test-id=po-shipping-cost-input] input'),
	fillShippingCost: fillable('[data-test-id=po-shipping-cost-input] input'),
	saveForm: clickable('[data-test-id=po-submit-btn]'),
	currencyChangeModal: {
		scope: '.change-currency-modal',
		title: text('#modal-title'),
		body: text('[data-test-id=ui-modal-body]'),
		isProceedBtnVisible: isVisible('[data-test-id=modal-submit]'),
		clickProceed: clickable('[data-test-id=modal-submit]'),
		resetScope: true
	}
});
