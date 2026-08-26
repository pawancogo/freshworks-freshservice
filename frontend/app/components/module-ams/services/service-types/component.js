import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { MAX_VIEW_COUNT } from 'freshservice/constants/services/common';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';
import { isCustomLookupField } from 'freshservice/constants/assets/asset-filter-view';
export default class ModuleAmsServicesServiceTypesComponent extends Component {

	@service store;
	@service services;

	@tracked customFields = A([]);

	count = MAX_VIEW_COUNT;

	@(task(function* () {
		this.customFields = A([]);
		let assetTypesFields = yield this.services.getServiceTypeFields.perform(this.args.model.assetTypeId);
		assetTypesFields = assetTypesFields.toArray();

		for (let index = 2; index < assetTypesFields.length; index++) {
			this.getServiceType(this.customFields, assetTypesFields[index]);
		}
	}).drop()) loadTypeFieldsData;

	constructor() {
		super(...arguments);
		this.loadTypeFieldsData.perform();
	}

	setCustomFields(customFields, field) {
		let typeFieldName = this.args.model.typeFields[field.name];
		if(isCustomLookupField(field)) {
			typeFieldName = typeFieldName?.value;
		}
		typeFieldName = typeof typeFieldName === 'string' ? unEscapeSpecialChars(typeFieldName) : typeFieldName;
		customFields.fields.push({
			label: unEscapeSpecialChars(field.label),
			value: typeFieldName
		});
	}

	getServiceType(assetTypeFields, typeField) {
		if(typeField.fields.length) {
			const customFields = {
				name: typeField.fieldHeader,
				fields: [],
				data: [],
			};
			typeField.fields.forEach((field) => {
				this.setCustomFields(customFields, field);
				if(field.field_type === 'nested_field') {
					field.levels.forEach((level) => {
						this.setCustomFields(customFields, level);
					});
				}
			});
			customFields.data =
				customFields.fields.length > MAX_VIEW_COUNT
					? customFields.fields.slice(0, MAX_VIEW_COUNT)
					: customFields.fields;
			if(customFields.fields.length) {
				assetTypeFields.pushObject(customFields);
			}
		}
	}

	@action
	viewMoreServices(customField) {
		const fields = customField.fields;
		set(
			customField,
			'data',
			customField.data.length === fields.length ? fields.slice(0, 3) : fields
		);
	}
}
