import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { run } from '@ember/runloop';
import { A, isArray } from '@ember/array';
import { isEmpty } from '@ember/utils';
import { ALERT_AGGREGATION_EMAIL_FIELDS, ALERT_AGGREGATION_FIELDS, ALERT_AGGREGATION_FIELDS_D42, CUSTOM_SOURCE_NAMES, FIELD_MAPPING_VALIDATIONS } from 'freshservice/constants/ams/integration';

export default class AlertIntegrationAlertAggregationComponent extends Component {
	aggregationMaxValue = FIELD_MAPPING_VALIDATIONS.ALERT_AGGREGATION_FIELDS.MAX;
	fieldName = 'alertAggregationFields';
	aggregationSelectedList = A([]);

	@service intl;
	@service currentAccount;

	@tracked showAggregationModal = false;
	@tracked aggregationValues;

	get alertAggregationFieldsFromPayload(){
		// change this getter into private function
		// eslint-disable-next-line ember/no-side-effects
		this.aggregationSelectedList = this.aggregationList.filter(item => this.args.model.alertAggregationFields.includes(item.key));
		return this.aggregationSelectedList.map(listItem => ({ value: listItem.name, disable: this.args.readOnly }));
	}

	constructor() {
		super(...arguments);
		const alertFields = this.currentAccount.isD42Enabled 
			? ALERT_AGGREGATION_FIELDS_D42(this.intl)
			: ALERT_AGGREGATION_FIELDS(this.intl);
		
		if(this.args.source.name === CUSTOM_SOURCE_NAMES.email){
			this.aggregationList = [...ALERT_AGGREGATION_EMAIL_FIELDS(this.intl), ...alertFields];
		} else {
			this.aggregationList = alertFields;
		}
		this.aggregationValues = this.alertAggregationFieldsFromPayload;
	}

	@action
	isDisabled() {
		return (this.args.model.alertAggregationFields?.length >= FIELD_MAPPING_VALIDATIONS.ALERT_AGGREGATION_FIELDS.MAX) || this.args.readOnly;
	}

	@action
	validationMessage() {
		return this.args.model.validations.attrs['alertAggregationFields'].messages?.[0];
	}

	@action
	onAttributeDelete(params) {
		let value;
		value = isEmpty(params) ? [] : params;
		this.aggregationValues = value;
		this.aggregationSelectedList = this.aggregationSelectedList.filter(selectedItem => params.includes(selectedItem.name));
		this.args.model.alertAggregationFields = this.aggregationSelectedList.map(item => item.key);
	}

	@action
	openLabelsModal() {
		this.showAggregationModal = true;
	}

	@action
	closeLabelsModal() {
		this.showAggregationModal = false;
	}

	@action
	onItemSelected(item) {
		let result;
		result = (isArray(this.aggregationSelectedList)) ? A([...this.aggregationSelectedList, {...item}]).uniqBy('key') : [item];
		this.aggregationSelectedList = result;
		this.aggregationValues = result.map(item => item.name);
		this.args.model.alertAggregationFields = result.map(item => item.key);
		run.later(() => {
			this.isDisabled() && (this.showAggregationModal = false);
		}, 100);
	}
}
