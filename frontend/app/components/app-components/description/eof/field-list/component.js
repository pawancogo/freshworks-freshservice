import Component from '@glimmer/component';
import { camelize } from '@ember/string';
import { action, set } from '@ember/object';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';
import htmlSanitize from 'freshservice/utils/html-sanitize';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';

const ATTACHMENT_FIELD_TYPE = 1014;
const LOOKUP_FIELD_TYPES = [501, 502];
const CUSTOM_URL_FIELD_TYPE = 1009;

export default class FieldsList extends Component {
	@service intl;
	@tracked formatedEntityData;

	constructor() {
		super(...arguments);
		this.formatEntityData();
	}

	/**
	 * This property will return the entity header info based on the entity type
	 */
	get entityHeaderInfo() {
		let isAsset = this.args.type === 'asset';
		return {
			title: isAsset ? 'fs.common.asset' : 'fs.purchase_orders.software',
			key: isAsset ? 'asset_name' : 'software_name'
		};
	}

	get custom_url_type(){
		return CUSTOM_URL_FIELD_TYPE;
	}

	/**
	 * This method will format the entity data to be displayed in the description section
	 */
	formatEntityData() {
		this.formatedEntityData = A([]);
		let commonFieldsData = { fieldsData: [] };
		let entityData, commonFields;

		/**
		 * entityData: {
		 * 	assets_form_data : [ { asset_id: { form_data: [] } } ],
		 * 	common_fields    : [ {...} ]
		 * }
		 */
		if (this.args.type === 'asset') {
			entityData = this.args.entityData?.assets_form_data || [];
			commonFields = this.args.entityData?.common_fields || [];
		}

		/**
		 * entityData: {
		 * 	software_id : { form_data: [] },
		 * 	common_fields: [ {...} ]
		 * }
		 */
		if (this.args.type === 'software') {
			entityData = this.args.entityData || {};
			commonFields = entityData.common_fields || [];
			delete entityData.common_fields;
			entityData = Object.values(entityData);
		}

		entityData.forEach((entity) => {
			if (this.args.type === 'asset') {
				entity = Object.values(entity)[0];
			}
			let fieldsData = [];
			if (entity?.form_data?.length) {
				entity.form_data.forEach((field) => {
					this.transformAndFlattenFieldArray(field, fieldsData);
				});
			}
			
			entity = {
				...entity,
				title     : this.intl.t(this.entityHeaderInfo.title),
				name      : entity && entity[this.entityHeaderInfo.key],
				fieldsData: fieldsData,
				style     : this.eofFieldRowStyle(fieldsData)
			};
			this.formatedEntityData.push(entity);
		});

		if (commonFields?.length) {
			commonFields.forEach((field) => {
				this.transformAndFlattenFieldArray(field, commonFieldsData.fieldsData);
			});

			let title = this.intl.t('fs.tickets.details.offboarding.common_section_title', {
				type: this.intl.t(this.entityHeaderInfo.title).toLowerCase()
			});

			commonFieldsData = {
				...commonFieldsData,
				title,
				style: this.eofFieldRowStyle(commonFieldsData.fieldsData)
			};

			this.formatedEntityData.push(commonFieldsData);
		}
	}

	/**
	 * This method will transform the field data and flatten the nested fields
	 * The target array will contain the flattened fields
	 * @param {Object} field 
	 * @param {Array} targetArray 
	 */
	transformAndFlattenFieldArray(field, targetArray) {
		this.transformFieldData(field);
		// Donot show attachment fields in print view
		if (!this.args.isPrintView || (this.args.isPrintView && field.type !== ATTACHMENT_FIELD_TYPE)) {
			targetArray.push(field);
		}

		// Nested fields will be added to the fieldsData array
		if (field.options_meta?.length) {
			field.options_meta.forEach((nestedField) => {
				// For the existing tickets the transfer_owner field will have value in the text field
				// So, we need to set the value to the text field, For new tickets the value will be in the value field
				if (nestedField?.name === 'cf_transfer_ownership_to') {
					nestedField.value = nestedField.text || nestedField.value;
				}
				this.transformFieldData(nestedField);
				// Donot show attachment fields in print view
				if (!this.args.isPrintView || (this.args.isPrintView && nestedField.type !== ATTACHMENT_FIELD_TYPE)) {
					targetArray.push(nestedField);
				}
			});
		}
	}

	/**
	 * This method will transform the field data based on the field type
	 * @param {Object} field 
	 */
	transformFieldData(field) {
		if (field.type === ATTACHMENT_FIELD_TYPE) {
			field['attachments'] = field.value.map((attachment) => this.camelizeKeys(attachment));
			field['truncatedAttachments'] = [];
			if (field['attachments'].length > 3) {
				field['truncatedAttachments'] = field['attachments'].slice(0, 3);
				field['showMoreCount'] = field['attachments'].length - 3;
			}
		} else if (field.type == CUSTOM_URL_FIELD_TYPE) {
			field.value = htmlSanitize(field.value, {noTags: true})
		} else if (!LOOKUP_FIELD_TYPES.includes(field.type)) {
			if(typeof field.value === 'string') {
				field.value = unEscapeSpecialChars(field.value);
			} else if(Array.isArray(field.value)) {
				field.value = field.value.map((value) => unEscapeSpecialChars(value));
			}
		}
	}

	camelizeKeys(object) {
		return Object.keys(object).reduce((acc, key) => {
			acc[camelize(key)] = object[key];
			return acc;
		}, {});
	}

    eofFieldRowStyle(fieldsData = []) {
		const rowNum = Math.round(fieldsData.length / 2);
		return `grid-template-rows: repeat(${rowNum}, 0fr);`
	}

	@action
	loadMoreAttachments(field) {
		if (field.showMoreCount > 0) {
			set(field, 'showMoreCount', 0);
		} else {
			set(field, 'showMoreCount', field['attachments'].length - 3);
		}
	}
}
