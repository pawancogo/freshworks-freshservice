import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { get, computed } from '@ember/object';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import {task} from "ember-concurrency";
import { isObjectEmpty } from 'freshservice/utils/common';
import { isCustomLookupField } from 'freshservice/constants/assets/asset-filter-view';

export default class AssetList extends Component {
	@service intl;
	@service store;
	@service flashMessages;

	@tracked validateList = false;
	@tracked showApiErrorMessage = false;
	@tracked hasDuplicateField = [];

	get model() {
		return this.args.modelSchema;
	}

	get numberOfItems() {
		return this.args.numberOfItems
	}

	get purchaseOrder() {
		return this.args.purchaseOrder;
	}

	get assetRequiredField() {
		return this.args.assetRequiredField;
	}

	@computed('showApiErrorMessage', 'model.assets.[]')
	get assets() {
		return this.model.assets;
	}

	showInlineError(error) {
		let assets = this.model.assets;

		assets.forEach((item) => {
			item.set('customValidationAttrs', []);
		});

		let errors = error.errors.filter((err) => {
			return (typeof err.detail == "object") ? true : false;
		});

		this._setCustomValidation(assets, errors);

		this._validateDuplicateRequestFields(assets);

		this.validateList = false;
		this.showApiErrorMessage = true;
	}

	_setCustomValidation(assets, errors) {
		let previndex = null;

		errors.forEach((data) => {
			let name_arr = data.detail.field.split('-');

			if(name_arr[0] == "duplicate") {
				this.hasDuplicateField.push(name_arr[1]);

			} else if (name_arr[0] == "asset") {
				this.flashMessages.danger(this.intl.t('fs.purchase_orders.details.ati_tab.flash_message.should_not_exceed'));
			} else {
				let index = parseInt(name_arr[1]);
				let field = name_arr[2];

				let custValidator = assets.objectAt(index).get('customValidationAttrs')

				let customValidationAttrs = []
				if(index == previndex) {
					custValidator.push(field);
					assets.objectAt(index).set('customValidationAttrs', custValidator);
				} else {
					customValidationAttrs.push(field);
					assets.objectAt(index).set('customValidationAttrs', customValidationAttrs);
				}

				previndex = index;
			}
		});
	}

	_validateDuplicateRequestFields(assets) {
		let name = [], asset_tag = [], serial_num = [];

		let fields = this.hasDuplicateField;

		if(fields.length > 0) {
			assets.forEach(function(item) {
				name.push(item.name);
				asset_tag.push(item.asset_tag);
				serial_num.push(item.serial_number)
			});

			var findDuplicates = (arr, type) => arr.map((item, index) => {
				if(arr.indexOf(item) != index) {
					return {
						index,
						detail: {
							code: "invalid_value",
							field: `purchase_order_asset-${index}-${type}`
						}
					}
				}
			});

			let duplicate = [];

			fields.forEach((type) => {
				switch (type) {
					case 'name':
						duplicate.push(...findDuplicates(name, type).filter((str) => str != undefined));

						break;
					case 'asset_tag':
						duplicate.push(...findDuplicates(asset_tag, type).filter((str) => str != undefined));

						break;
					case 'serial_number':
						duplicate.push(...findDuplicates(serial_num, type).filter((str) => str != undefined));

						break;
					default:
				}
			});

			duplicate = A(duplicate).sortBy('index');

			this._setCustomValidation(assets, duplicate);
		}
	}

	willDestroy() {
		this.model && this.model.set('assets', A([]))

		super.willDestroy(...arguments);
	}

	constructor() {
		super(...arguments);

		let assetArray = this.model.get('assets');

		for(let i = 0; i < this.numberOfItems; i++) {
			assetArray.createFragment({
				name: `${this.model.get('name')}_${i + 1}`,
				serial_number: '',
				asset_tag: '',

				assetRequiredField: this.assetRequiredField //This prop is only referance for the validation.
			});
		}
	}

	@(task(function*() {
		this.validateList = true;
		this.showApiErrorMessage = false;
		this.hasDuplicateField = [];

		let errorsCount = 0;

		this.assets.forEach((item) => {
			errorsCount = errorsCount + item.validations.errors.length;
			item.set('customValidationAttrs', undefined);
		});

		let { validations } = yield this.model.validate();
		let customFieldsMap = {};
		this.args.fields.type_fields.forEach((el) => {
			customFieldsMap[`${el.name}`] = el;
		});

		if(validations.isValid && errorsCount == 0) {
			this.validateList = false;

			let data = this.model.serialize();
			delete data.asset.name;

			if(!isObjectEmpty(data.asset.type_fields)) {
				Object.entries(data.asset.type_fields).forEach(([key, value]) => {
					const customFieldConfig = customFieldsMap[`${key}`];
					if(customFieldConfig && isCustomLookupField(customFieldConfig)) {
						if(!isObjectEmpty(value)) {
							data.asset.type_fields[`${key}`] = value.id
						}
					}
				});
			}		

			yield this.purchaseOrder.addHardwareAssets(data).then(data => {
				this.args.closeModal();


				let po = this.store.peekRecord('purchase-order',this.purchaseOrder.id);
				po.allowedActions = data.meta.actions;

				let successText = this.intl.t('fs.purchase_orders.details.flash_success_message');
				this.flashMessages.success(successText);

			}).catch((error) => {
				if (error.errors.length && error.errors[0].status === '403') {
					get(this, 'flashMessages').warning(get(this, 'intl').t('fs.errors.not_allowed'));

				} else if (error.errors.length && error.errors[0].status === '500') {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));

				} else if (error.errors.length && error.errors[0].detail.code == "invalid_value") {
					this.showInlineError(error);

				} else {

					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				}
			});
		}
	}).drop()) addToInventory;
}
