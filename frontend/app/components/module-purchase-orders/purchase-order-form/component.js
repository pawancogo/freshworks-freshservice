import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { get, set, setProperties, computed } from '@ember/object';
import { camelize, capitalize } from '@ember/string';
import { validator, buildValidations } from 'ember-cp-validations';
import poUtil from 'freshservice/utils/po-utils';
import { openUrl } from 'freshservice/utils/common';
import { sortWorkspaces } from 'freshservice/utils/workspace';
import { reads, bool } from '@ember/object/computed';
import {PO_PREFIX, SERVICE_REQUEST_TICKET_PREFIX} from "freshservice/constants/app-constants";
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import {
	DEPARTMENT_FORM_FIELD,
	CURRENCY_CODE,
	CUSTOM_FIELD_VALIDATION_MAP
} from 'freshservice/constants/purchase-orders/new';
import { WORKSPACE_FIELD_ADDITIONAL_CONFIG } from 'freshservice/constants/common/form-field-configs/default';

export default class PurchaseOrderForm extends Component {
	@service store;
	@service fetch;
	@service router;
	@service currentAccount;
	@service currentUser;
	@service intl;
	@service flashMessages;
	@service currentUser;

	@tracked formSchema = null;
	@tracked validatePurchaseItems = true;
	@tracked showDetailErrors;

	@reads('purchaseOrder.poCurrency.symbol') currencySymbol;
	@reads('currentAccount.currencySymbol') helpdeskCurrency;

	serviceRequestTicketPrefix = SERVICE_REQUEST_TICKET_PREFIX;

	get purchaseOrder() {
		return this.args.model.purchaseOrder;
	}

	get purchaseOrderFields() {
		return this.args.model.purchaseOrderFields;
	}

	get editAction() {
		return this.args.editAction;
	}

	get isCloned() {
		return this.args.model.isCloned;
	}

	@computed('currencySymbol', 'helpdeskCurrency')
	get showHelpdeskCurrencyCost() {
		return (this.currencySymbol === this.helpdeskCurrency) ? false : true;
	}

	@computed('purchaseOrder.purchaseItems.@each.total_cost')
	get subTotal() {
		let purchaseItems = this.purchaseOrder.purchaseItems;
		let subTotal = purchaseItems.reduce((pV, cV) => {
			return pV + cV.total_cost;
		}, 0)
		return subTotal.toFixed(2);
	}

	@computed('purchaseOrder.status')
	get disableDetailsInput() {
		return this.purchaseOrder.status == 25;
	}

		@computed('subTotal', 'purchaseOrder.{taxPercentage,discountPercentage,shippingCost}')
	get totalPOCost() {
		let subTotal = this.subTotal;
		let tax = poUtil.parseValue(this.purchaseOrder.taxPercentage);
		let shipping = poUtil.parseValue(this.purchaseOrder.shippingCost);
		let discount = poUtil.parseValue(this.purchaseOrder.discountPercentage);
		let discountedPrice = subTotal - (subTotal * discount / 100)
		let priceAfterTax = discountedPrice + (discountedPrice * tax / 100)
		return poUtil.roundFloat(priceAfterTax + shipping, 2).toFixed(2);
	}

		@computed('totalPOCost', 'purchaseOrder.poConversionRate')
	get helpdeskCurrencyCost() {
		let totalPOCost = this.totalPOCost;
		let convRate = this.purchaseOrder.poConversionRate;
		return poUtil.roundFloat(totalPOCost / (convRate ? convRate : 1), 2);
	}

	constructor() {
		super(...arguments);

		if(!this.purchaseOrder.isDeleted) {
			this.loadFormDependecies.perform();
			this.formSchema = this.populateFormSchema();
			this.setValidations();
		}
	}


	setValidations() {
		let validationsJson = this.populateValidations(this.formSchema.fields);
		let Validations = buildValidations(validationsJson);
		this.purchaseOrder.reopen(Validations);
	}

	populateFormSchema() {
		let fields = this.purchaseOrderFields.toArray();
		let formFields = [];
		let customField = {};

		fields.forEach((item) => {
			//If it is new PO form we need put the custom fields in model.customField
			if (!this.editAction && item.custom && !this.isCloned) {
				customField[item.name] = '';
			}
			if (item.name === 'vendor_id') {
				set(item, 'fieldOptions.customType', 'vendor-field');
				set(item, 'inputType', 'textarea-field')
			}

			if (item.name === 'shipping_address') {
				set(item, 'fieldOptions.customType', 'address-field');
				set(item, 'inputType', 'textarea-field')
			}
			//TODO: Improve the rendering mechanism here as well as for above fields.
			if (item.name === 'currency_code') {
				set(item, 'fieldOptions.customType', 'currency-field');
				set(item, 'inputType', 'textarea-field');
			}

			if(item.name === 'department_id') {
				setProperties(item, DEPARTMENT_FORM_FIELD);
			}

			if (item.domType == 'date') {
				setProperties(item.fieldOptions,  {
					"dateFormat" : this.currentAccount.accountDateFormat,
					"allowClear":  true
				});
			}

			if (item.inputType == 'power-select-field') {
				set(item, 'placeholder', this.intl.t('fs.form.dropdown.select') + ' ' + get(item, 'label'));
				set(item, 'fieldOptions.allowClear', true);
			}
			if (item.custom && item.domType == 'dropdown_blank') {
				set(item, 'fieldOptions.allowClear', true);
				set(item, 'fieldOptions.optionValuePath', '_id');

			}
			if (item.name === "workspace_id") {
				const workspaces = this.currentUser.getPrivilegedWorkspaces('create_and_edit_purchase_orders', false, false);
        sortWorkspaces(workspaces, this.currentAccount.workspaceOrderedIds);
				set(item, 'getChoices', workspaces);
				Object.keys(WORKSPACE_FIELD_ADDITIONAL_CONFIG).forEach(key => {
					set(item, key, WORKSPACE_FIELD_ADDITIONAL_CONFIG[key]);
				});
				if (this.editAction && !this.isCloned) {
					set(item, 'editable', false);
				} else if (workspaces.length === 1) {
					set(this, 'purchaseOrder.workspaceId', workspaces[0].id);
					set(item, 'editable', false);
				}
				set(item, 'hidden', !this.currentAccount.isMultiWorkspaceMode);
			}
			formFields.push(item);
		})

		if (!this.editAction && !this.isCloned) {
			set(this, 'purchaseOrder.customField', customField);
		}
		return {
			name: 'new-po',
			formOptions: { class: 'ember-form' },
			fields: formFields,
		}
	}
	setValidationForCustomField(key, validationsJson, validation) {
		if (!validation) { return }
		return validationsJson[key] = validationsJson[key] ? [validationsJson[key], validation] : validation;
	}
	/* A recursive function to populate required validation for all fields */
	populateValidations(fields) {
		let validationsJson = {};
		if (fields && fields.length > 0) {
			fields.forEach((field) => {
				let key = '';
				key = get(field, 'name');
				if (get(field, 'custom'))
					key = 'customField.' + key;
				else
					key = camelize(key);
				if (get(field, 'required')) {
					validationsJson[key] = validator('presence', { presence: true, ignoreBlank: true });
				}
				if (get(field, 'required') && get(field, 'inputType') === 'checkbox-field') {
					validationsJson[key] = validator('inclusion', {
						messageKey: 'fs.validation.required',
						allowBlank: false,
						in: [true]
					});
				}
				this.setValidationForCustomField(key, validationsJson, CUSTOM_FIELD_VALIDATION_MAP[field.inputType]);
				this.populateValidations(field.fields, validationsJson);
			})
			//deleting validation for default fields that are overridden below
			delete validationsJson.shipping_address;
			delete validationsJson.name;
			delete validationsJson.poNumber;
			delete validationsJson.currencyCode;
			//Populating validations for special fields vendor and shipping/billing address
			validationsJson["name"] = [validator('presence', { presence: true, ignoreBlank: true }),
			validator('length', {
				min: 1,
				max: 255
			})]
			validationsJson["poNumber"] = [validator('presence', { presence: true, ignoreBlank: true }),
			validator('length', {
				min: 1,
				max: 50
			})];
			validationsJson['shippingAddress'] = [
				validator('presence', { presence: true, ignoreBlank: true }),
				validator('length', { max: 1024 })
			];
			validationsJson['billingAddress'] = [
				validator('presence', { presence: true, ignoreBlank: true }),
				validator('length', { max: 1024 })
			];
			validationsJson['purchaseItems'] = validator('has-many');
			validationsJson['discountPercentage'] = validator('number', { allowString: true, gte: 0, lte: 999999999 });
			validationsJson['taxPercentage'] = validator('number', { allowString: true, gte: 0, lte: 999999999 });
			validationsJson['shippingCost'] = validator('number', { allowString: true, gte: 0, lte: 999999999 });
			validationsJson['poConversionRate'] = validator('number', { allowString: true, gt: 0, lte: 999999999 });
			validationsJson['currencyCountry'] = validator('presence', { presence: true, ignoreBlank: true });
			//Dynamically Add or remove validation base on the currency selected
			validationsJson['currencyCountry'].options.disabled = computed(`model.poConversionRate`, function() {
				return get(this, 'model.poCurrency.id') !== CURRENCY_CODE.EURO;
			});
		}
		return validationsJson;
	}

	willDestroy() {
		this.purchaseOrder.rollbackAttributes();
		if (this.editAction) {
			set(this, 'purchaseOrder.customField', get(this, 'purchaseOrder.savedCustomFields'));
		}
	}

	//Fetch po_number before rendering form
	@(task(function* () {
		if(this.editAction) return;
		let response,
			isPublicUrl = false,
			url = 'purchase_orders?per_page=1&page=1&order_by=desc',
			options = {
				method: 'GET',
			};

		response = yield this.fetch.request(url, options, isPublicUrl);
		let next_po_number = (response.purchase_orders[0] || {id:0}).id + 1;
		set(this, 'purchaseOrder.poNumber', `${PO_PREFIX}${next_po_number}`);
	}).drop())
	loadFormDependecies

		@(task(function* (model) {
		let { validations } = yield model.validate();
		this.validatePurchaseItems = false;
		if (validations.isValid) {
			this.showDetailErrors = false;
			let billingSameAsShipping = get(this, 'purchaseOrder.billingSameAsShipping');

			if (get(this, 'purchaseOrder.poCurrency.id') !== CURRENCY_CODE.EURO) {
				set(this, 'purchaseOrder.currencyCountry', null);
				set(this, 'purchaseOrder.currencySeparator', null);
			}
			set(this, 'purchaseOrder.billingSameAsShipping', !!billingSameAsShipping);
			this.validatePurchaseItems = true;

			yield this.purchaseOrder.save().then(async (po) => {
				let ticketId = this.args.model.ticketId;
				let ticketDisplayId = this.args.model.ticketDisplayId

				if(ticketId || ticketDisplayId){
					await po.assosiateSRTickets({ticket_ids:[ticketDisplayId]});
					let flashText = this.intl.t(`fs.purchase_orders.associated`);
					this.flashMessages.success(flashText);
					setTimeout(()=>{
						this.router.transitionTo('tickets.show.index', ticketDisplayId, {
							queryParams: { current_tab: 'associations' }
						});
					},2000)
				} else {
					let flashText = this.intl.t(`fs.purchase_orders.${this.editAction ? 'updated' : 'created'}`);
					this.flashMessages.success(flashText);
					this.router.transitionTo('purchase_orders.show', get(po, 'id'));
				}
			}).catch((e) => {
				this.validatePurchaseItems = false;
				this.showDetailErrors = false;
				if (e.errors.length && e.errors[0].status === '403') {
					this.flashMessages.warning(this.intl.t('fs.errors.not_allowed'));
				}
				else if (e.errors.length && e.errors[0].status === '500') {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				}
				else if (e.errors.length && e.errors[0].title) {
					let errorTitle = e.errors[0].title;
					let field = e.errors[0].detail.field;
					let fieldDisplayValue = capitalize(field.split('_').join(' '));
					let message = e.errors[0].detail.message;
					this.flashMessages.danger(errorTitle + ' : ' + fieldDisplayValue + '-' + message);
				}
				else {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				}
			});
		} else {
			this.showDetailErrors = true;
		}
	}).drop())
	dispatchAction

	@action
	updateProductCost(product, poItem) {
		let { vendorId, poConversionRate } = this.purchaseOrder;
		let productId = product.id;
		let costUrl = `product_vendors?vendor_id=${vendorId}&&product_id=${productId}`;
		let options = { method: 'GET' }

		this.fetch.request(costUrl, options).then((res) => {
			if (res.product_vendors.length) {
				let productCost = poUtil.parseValue(res.product_vendors[0].price);
				let convertedCost = poUtil.roundFloat(poUtil.parseValue(poConversionRate) * productCost, 2);

				set(poItem, 'cost', convertedCost);
			}
		});
	}

	@action
	updateShippingCost(cost) {
		set(this, 'purchaseOrder.shippingCost', cost);
	}
}
