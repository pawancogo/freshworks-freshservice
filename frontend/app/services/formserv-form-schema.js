import Service from '@ember/service';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { DEFAULT_FIELD_CONFIG_FOR_ANY_TYPE } from 'freshservice/constants/common/form-field-configs/default';
import fieldsBuilder from 'freshservice/utils/fields-builder';
export default class FormSchemaService extends Service {
	@service intl;
	@service store;
	@service currentAccount;
	@service currentUser;

	FIELD_MAP = {
		text: 'text-field',
		paragraph: 'textarea-field',
		checkbox: 'checkbox-field',
		number: 'number-field',
		dropdown_blank: 'power-select-field',
		dropdown: 'power-select-field',
		phone_number: 'text-field',
		url: 'url-field',
		date_time: 'date-time-field',
		decimal: 'number-field',
		auto_complete: 'auto-complete',
		date: 'date-field',
		'multi-select-dropdown-field': 'multi-select-dropdown-field',
		'dependent-date-range-field': 'dependent-date-range-field'
	};

	fieldCallback(options, fields, intl, fieldMap, currentAccount) {
		let formSchema = A([]);

		fields.map((field) => {
			if (field.dom_type in options.defaultFieldMap) {
				let fieldConfig;
				let processArgs = {
					fieldType: options.defaultFieldMap[field.dom_type],
					_options: {
						...DEFAULT_FIELD_CONFIG_FOR_ANY_TYPE,
						removeDefaultPrefixForCustomFields: true,
						appendPrefixForCustomFields: 'customFields.',
						...options,
						disableCamelize: !field.default,
					},
				};

				if (options?.fieldConfig?.[field.name]) {
					processArgs._options = {
						...processArgs._options,
						...options.fieldConfig[field.name],
					};
				}

				if ((field.dom_type === 'dropdown_blank' || field.dom_type === 'dropdown') && field.choices.length) {
					processArgs._options.getChoices = field.choices.toArray();
					processArgs._options.optionValuePath = 'id';
				}

				if (field.placeholder) {
					processArgs._options.placeholder = field.placeholder;
				}

				options.callbacks.onBeforeFieldMap &&
					options.callbacks.onBeforeFieldMap(field, processArgs);
				fieldConfig = fieldMap[processArgs.fieldType](
					field,
					intl,
					processArgs._options,
					currentAccount,
					field.fields
				);
				options.callbacks.onAfterFieldMap &&
					options.callbacks.onAfterFieldMap(field, fieldConfig);

				formSchema.pushObject(fieldConfig);
			}
		});

		return formSchema;
	}

	async generateFormSchema(modelName, callbacks, fieldConfig = {}, formFields = null) {
		try {
			let fields = formFields?.fields;
			if(!fields) {
				fields = await this.store.findAll(modelName);
			}

			const options = {
				defaultFieldMap: this.FIELD_MAP,
				isEdit: false,
				callbacks,
				fieldConfig,
			};

			return fieldsBuilder(
				fields,
				this.intl,
				this.currentAccount,
				this.currentUser,
				null,
				null,
				this.fieldCallback.bind(this, options)
			);
		} catch (error) {
			console.error(`Error fetching fields for model ${modelName}:`, error);
			throw error;
		}
	}
}
