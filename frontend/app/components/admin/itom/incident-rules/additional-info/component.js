import Component from '@glimmer/component';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';


export default class AdminItomIncidentRulesAdditionalInfo extends Component {
	@tracked conditionList;
	operatorsKV = {};

	constructor() {
		super(...arguments);
		this.loadOperatorsKV();
		this.conditionList = this.args.model.value;
		this.loadDefaultConditon();
	}

	// Delete button will be disabled
	get disableDeleteCondition() {
		return this.conditionList.length === 1 || this.args.disabled;
	}

	// button will disable when length be more than 5
	get disableAddCondition() {
		return this.conditionList.length >= 5 || this.args.disabled;
	}

	get defaultConditionObj() {
		return {value: [], operator: this.args.condition.defaultValue.operator , property: ""};
	}

	loadOperatorsKV() {
		this.args.operators.forEach((opt) => {
			this.operatorsKV[opt.value] = opt;
		});
	}

	loadDefaultConditon() {
		if(!(this.conditionList && this.conditionList.length)) {
			this.conditionList = [];
			this.addDefaultCondition();
		}
	}

	isErrorProperty(value, index, conditionList, component) {
		let arr = component.getErrorForProperty(value, index, conditionList);
		return arr.length > 0;
	}

	getErrorForProperty(value, index, conditionList){
		if(!value){
			return ["fs.validation.field_required"]
		} else {
			let errArr = [];
			conditionList.forEach((ele, i) => {
				if(errArr.length === 0 && ele.property === value && i < index) {
					errArr.push("fs.validation.already_exist");
				}
			})
			return errArr;
		}
	}

	isErrorValue(value, component) {
		let arr = component.getErrorForValue(value);
		return arr.length > 0;
	}

	getErrorForValue(value){
		if(!(value && value.length)){
			return ["fs.validation.field_required"]
		}
		return []
	}

	addDefaultCondition(){
		this.conditionList.push(this.defaultConditionObj);
		this.updateModel();
	}

  // updating the value in the model
	updateModel() {
		this.conditionList = [...this.conditionList];
		let newModel = {value: this.conditionList, operator: 'nested', property: this.args.condition.value}
		this.args.onUpdate && this.args.onUpdate(newModel, this.args.condition);
	}

	@action
	updateOperator(fieldObject, operator) {
		set(fieldObject, 'operator', operator.value);
		this.updateModel()
	}

	@action
	updateValue(fieldObject, values){
		set(fieldObject, 'value', values);
		this.updateModel()
	}

	@action
	updateFieldName(fieldObject, event){
		set(fieldObject, 'property', event.target.value);
		this.updateModel();
	}

	@action
	addCondition() {
		this.addDefaultCondition()
	}

	@action
	deleteCondition(index) {
		this.conditionList.splice(index, 1);
		this.updateModel()
	}

}
