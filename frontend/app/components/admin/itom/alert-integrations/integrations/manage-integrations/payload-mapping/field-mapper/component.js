import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { run } from '@ember/runloop';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { action, computed, defineProperty } from '@ember/object';
import { A, isArray } from '@ember/array';
import { isEmpty, isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import { and, gt, reads } from 'macro-decorators';
import { FIELD_MAPPING_VALIDATIONS } from 'freshservice/constants/ams/integration';
import { APP_NAME } from 'freshservice/constants/app-constants';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';

export default class AdminItomAlertIntegrationsFieldMapperComponent extends Component {

	appName = APP_NAME;
	additionalInfoMax = FIELD_MAPPING_VALIDATIONS.ADDITIONAL_INFO.MAX;
	mappingData = {};

	@service currentAccount;

	@tracked showFieldMappingModal = false;


	@reads('args.field.allows_multiple') allowsMultiple;
	@reads('args.field.key') fieldKey ;
	@reads('args.payloadMappings.hasErrors') showValidationErrors;
	@gt('validationMessages.length', 0) hasValidationMessage;
	@and('showValidationErrors', 'hasValidationMessage') hasErrors;

	get payloadLabels() {
		return Object.keys(this.args.previewContentHash);
	}

	get validationMaxCount() {
		return FIELD_MAPPING_VALIDATIONS[this.fieldKey.toUpperCase()].MAX;
	}

	get isAdditionInfoField(){
		return this.fieldKey === 'additional_info';
	}

	get showAddButton() {
		return this.allowsMultiple || !this.mappingData.fieldValue;
	}

	constructor() {
		super(...arguments);
		this.mappingData.fieldValue = '';
		this.mappingData.previewContent = '';

		// Form dynamic CP keys
		let mappingFieldKey = `args.payloadMappings.${this.fieldKey}.source`;
		if (['tags', 'additional_info'].indexOf(this.fieldKey) > -1) {
			mappingFieldKey = `args.payloadMappings.${this.fieldKey}.[].source`;  // for tracking array entries
		}
		let validationKey = `args.payloadMappings.validations.attrs.${this.fieldKey}.messages`;

		// Create dynamic CPs
		defineProperty(this, 'mappingData', computed(mappingFieldKey, this.setMappingData.bind(this)));
		defineProperty(this, 'disableAdd', computed(mappingFieldKey, this.canDisableAdd.bind(this)));
		defineProperty(this, 'validationMessages', computed(validationKey, this.setValidationMessage.bind(this)));
	}

	setMappingData() {
		let fieldsMap = this.hasDisabledValue(this.fieldKey) ? {isValid: true} : null;
		return {
			fieldValue    : this.setFieldValue(),
			previewContent: this.setContentPreview(),
			fieldsMap: fieldsMap
		};
	}

	getMandatoryFields(fieldKey){
		return this.args.mandatoryFields?.payload && this.args.mandatoryFields.payload?.[fieldKey];
	}

	hasDisabledValue(fieldKey) {
		let value = this.getMandatoryFields(fieldKey);
		return value && value.length > 0;
	}

	// handle field mapping which supports multiple values
	getMultipleFieldValues(fieldValues) {
		return fieldValues.map((ele) => {
			let isDisabled = this.hasDisabledValue(this.fieldKey) && (this.getMandatoryFields(this.fieldKey) || []).includes(ele.source);
			let tooltipText = isDisabled ? 'fs.components.textfield_multiselect.mandatory_text' : '';
			return { value: ele.source || null, disable: isDisabled, tooltipText: tooltipText, tooltipClass: 'add-field-tooltip' }
		});
	}

	// handle field mapping which supports single values
	getSingleFieldValues(fieldValue) {
		const source = fieldValue?.source || null;
		if (source) {
			let isDisabled = this.hasDisabledValue(this.fieldKey) && (this.getMandatoryFields(this.fieldKey) || []).includes(source);
			let tooltipText = isDisabled ? 'fs.components.textfield_multiselect.mandatory_text' : '';
			return [{ value: source || null, disable: isDisabled, tooltipText: tooltipText, tooltipClass: 'add-field-tooltip' }];
		}
		return null;
	}

	setFieldValue() {
		let value = this.args.payloadMappings && this.args.payloadMappings[this.fieldKey];
		let fieldValues = value || null;
		return this.allowsMultiple ? this.getMultipleFieldValues(fieldValues) : this.getSingleFieldValues(fieldValues);
	}

	setContentPreview() {
		let { key } = this.args.field;
		let fieldValue = this.args.payloadMappings && this.args.payloadMappings[key];
		let getPreviewContent = (key) => this.args.previewContentHash[key];

		// converts array of payload labels into a comma separated content preview string
		let arrayToString = (keys) => keys.map((item) => getPreviewContent(item.source)).join(', ');

		// converts an array of keys into an array with key and value as each item in array
		let arrayToFormattedArray = (arr) =>
			arr.map((key) => {
				const source = key.source || '';
				const keyArr = source.match(/(".*?"|[^".\s]+)/g);
				let _key = keyArr[keyArr.length - 1];
				_key = _key.replace(/^"(.*)"$/, '$1');

				let content = getPreviewContent(source);
				content = JSON.stringify(content == null ? '' : content, null, 2).replace(/[{}]/g, '').trim();

				return unEscapeSpecialChars(`"${_key}": ${content}`);
			});

		if (key === 'tags') {
			return isPresent(fieldValue) ? arrayToString(fieldValue) : null;
		} else if (key === 'additional_info') {
			return isPresent(fieldValue) ? arrayToFormattedArray(fieldValue) : [];
		} else {
			return getPreviewContent(fieldValue.source) || null;
		}
	}

	canDisableAdd() {
		const key = this.fieldKey;
		if (['tags', 'additional_info'].indexOf(key) > -1) {
			const value = this.mappingData.fieldValue || '';
			const maxLength = this.validationMaxCount;

			return value.length >= maxLength;
		}
		return false;
	}

	setValidationMessage() {
		let fieldValidator = this.args.payloadMappings && this.args.payloadMappings.validations.attrs[this.fieldKey];
		return fieldValidator ? fieldValidator.messages : '';
	}

	updateMapping(params) {
		this.args.payloadMappings[params.fieldKey] = params.value;
	}

	@action
	openLabelsModal(event) {

		// Skip showing payload label selection modal when current field's add button is disabled
		if (this.disableAdd) {
			event.preventDefault();
			return false;
		}

		// Remove active class for all rows
		let payloadLabelSelectors = document.querySelectorAll('.payload-mapping .payload-label-selector') || [];
		payloadLabelSelectors.forEach(input => {
			input.classList.remove('active');
		});

		// Set current row as active
		event && event.currentTarget.parentElement.classList.add('active');

		// Show modal for current row
		this.showFieldMappingModal = true;

		// Auto scroll to keep modal within view
		run.later(() => {
			let modal = document.querySelector(`.field-label-selector-${this.fieldKey}`);
			modal && modal.scrollIntoView({ behavior: 'smooth', block: 'center', inline: 'nearest' });
		}, 100);
	}

	@action
	closeLabelsModal(sourceElementClass) {

		// Remove 'active' class for the current row
		let sourceElement = document.querySelector(`.${sourceElementClass}`);
		sourceElement && sourceElement.parentElement.classList.remove('active');

		// Dismiss modal
		this.showFieldMappingModal = false;
	}

	@action
	onAttributeDelete(params) {
		const fieldKey = this.fieldKey;
		const fragments = this.args.payloadMappings[fieldKey];

		if (isEmpty(params)) {
			if (this.allowsMultiple) {
				this.args.payloadMappings[fieldKey].setObjects([]);
			} else {
				this.args.payloadMappings[fieldKey].source = null;
			}
			return;
		}

		if (this.allowsMultiple) {
			// Build map of existing fragments by source
			const existingMap = new Map(fragments.map(f => [f.source, f]));

			// Generate the updated fragments array
			const updatedFragments = params.map(source => {
				const existing = existingMap.get(source);
				return existing ?? this.args.payloadMappings[fieldKey].createFragment({ source });
			});

			fragments.setObjects(updatedFragments);
		} else {
			this.args.payloadMappings[fieldKey].source = params[0];
		}
	}

	@action
	onLabelSelected(selectedLabel) {
		let result;

		if (this.allowsMultiple) {
			let value = this.args.payloadMappings[this.fieldKey];
			const isExisting = this.args.payloadMappings[this.fieldKey].find((item) => item.source === selectedLabel);
			if (!isExisting) {
				const fragment = this.args.payloadMappings[this.fieldKey].createFragment({
					source: selectedLabel
				});
				result = isArray(value) ? value.addObject(fragment) : A([fragment]);
				this.args.payloadMappings[this.fieldKey] = result;
			}

			// Auto close modal in case of values reaching max limit
			run.later(() => {
				this.disableAdd && (this.showFieldMappingModal = false);
			}, 100);

		} else {
			this.args.payloadMappings[this.fieldKey].source = selectedLabel;
			this.showFieldMappingModal = false;
		}
	}

}
