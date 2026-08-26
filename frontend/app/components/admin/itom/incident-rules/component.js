import Component from '@glimmer/component';
import { getOwner } from "@ember/application";
import EmberObject, { set, action } from "@ember/object";
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { task } from "ember-concurrency";
import { tracked } from '@glimmer/tracking';
import translatePaths from 'freshservice/utils/translate-path-value';
import { ALERT_RULE_INCIDENT_FORM, ALERT_RULE_INCIDENT_FORM_D42 } from 'freshservice/constants/ams/alert-rule';
import { ITILDESK_AMS_NAMESPACE } from 'freshservice/constants/ams/common';

export default class AdminItomIncidentRulesComponent extends Component {
	@tracked serviceModel = EmberObject.extend({
		value: null,
		isLoading: true
	}).create(getOwner(this).ownerInjection());

	@service intl;
	@service currentAccount;
	@service currentUser;
	@service services;
	@service('alerts') alertsService;

	arrRule      	= null;
	ruleForm     	= null;
	allowMultiple = false;

	constructor() {
		super(...arguments);
		let alertRuleIncidentForm = this.currentAccount.isD42Enabled ? ALERT_RULE_INCIDENT_FORM_D42 : ALERT_RULE_INCIDENT_FORM;

		if(!this.currentUser.hasAbility('view_ci')) {
			alertRuleIncidentForm.fieldChoices = alertRuleIncidentForm.fieldChoices.filter(choice => (choice.value !== 'service_name'));
		}

		translatePaths(alertRuleIncidentForm, this.intl);

		if(alertRuleIncidentForm.fieldChoices.some((ele) => (ele.value === 'service_name'))) {
			this.getServiceDetails.perform();
		}
		this.ruleForm = alertRuleIncidentForm;
		this.constructRules();
	}

	get disableDelete() {
		return this.args.model.length === 1 || this.isRulesUpdateDisabled;
	}

	get disableAdd() {
		return (!this.allowMultiple) ? this.args.model.length === this.ruleForm.fieldChoices.length : false;
	}

	get isRulesUpdateDisabled(){
		return this.alertsService.isWFAEnabled;
	}

	@(task(function* () {

		let serviceIds = null;
		let serviceProperty = this.args.model.find((ele) => ele.property === 'service_name');

		if(serviceProperty) {
			serviceIds = serviceProperty.value;
			const services = yield this.services.getServiceWithIds.perform(serviceIds, { module_name: ITILDESK_AMS_NAMESPACE, reqType: 'associations' } );
			set(
				this.serviceModel,
				"value",
				services.map(function (service) {
					return {
						id: +service.id,
						display_id: +service.displayId,
						name: service.name,
					};
				})
			);
		}
		set(this.serviceModel, 'isLoading', false);
	}).drop()) getServiceDetails;

	/*
		Creates an array of rule objects
		having the schema, child model,
		render component name and specific choices for each row
	*/
	constructRules() {
		let _arrRule = A([]);

		this.args.model.forEach((rule) => {
			let choices = this.getRemainingChoices(rule);
			let modelCopy = null;
			if(rule.property === 'service_name') {
				modelCopy = this.serviceModel;
			}
			let selectedChoice = choices.findBy('value', rule[this.ruleForm.key]);
			if(selectedChoice) {
				_arrRule.pushObject({
					model         : rule,
					modelCopy  	: modelCopy,
					selectedChoice: selectedChoice,
					fieldChoices  : choices,
					depComponent  : this.ruleForm.dependentComponent[rule[this.ruleForm.key]],
					operators			: selectedChoice['operators'],
					formSchema		: selectedChoice['formSchema']
				});
			}
		});
		set(this, 'arrRule', _arrRule);
	}

	// Get the choices to be displayed on each condition's first value dropdown
	getRemainingChoices(ruleModel) {
		let selectedVal = this.args.model.map((ele) => ele[this.ruleForm.key]);
		let allChoices = this.ruleForm.fieldChoices;

		if (this.allowMultiple) {
			return A(allChoices);
		} else {
			return A(allChoices.filter((ch) => ((selectedVal.indexOf(ch.value) < 0) || (ch.value === ruleModel[this.ruleForm.key]))));
		}
	}

	// Get the default attr values from the object and concat with the key property
	getBaseCondition(newChoice) {
		let baseNewCondition = {};
		let defaultValue = this.ruleForm.fieldChoices.find(ch => ch.value === newChoice)['defaultValue'];

		baseNewCondition[this.ruleForm.key] = newChoice;
		return Object.assign(baseNewCondition, defaultValue);
	}

	// Adds a New Incident Rule Condition row
	@action
	addCondition() {
		let lastRule = this.arrRule.lastObject;
		let lastModel = this.args.model.lastObject;

		let remainingChoices = A(lastRule.fieldChoices.reject((ch) => ch.value === lastModel[this.ruleForm.key]));
		if(remainingChoices.length){
			let newChoice = remainingChoices.firstObject.value;

			this.args.model.addObject(this.getBaseCondition(newChoice));
			this.args.resetValidation();
			this.constructRules();
		}
	}

	// Delete the incident rule and update the same in the model
	@action
	deleteCondition(targetRule) {
		this.args.model.removeObject(targetRule);

		this.constructRules();
	}

	// Rolls back attributes and resets with the selected value
	@action
	onUpdate(rule, selectedChoice) {
		let newAttrs = this.getBaseCondition(selectedChoice.value);

		rule.setProperties(newAttrs);

		this.constructRules();
	}

	//Updateback the new values to model. Glimmer component bahaviour.
	@action
	onUpdateRuleModel(updatedModel, condition) {
		this.args.model.forEach((rule) => {
			if(rule.property === condition.value) {
				rule = Object.assign(rule, updatedModel);
			}
		})
	}

}
