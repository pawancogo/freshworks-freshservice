import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { DEFAULT_SEVERITY_VALUE } from 'freshservice/constants/ams/alert-rule';
import translatePaths from 'freshservice/utils/translate-path-value';



export default class AdminItomIncidentRulesSeverityComponent extends Component {

	@service intl;

	// Setting the Child Value Array for the new rule condition
	constructor() {
		super(...arguments);
		let property = this.args.model.value && this.args.model.value[0] && this.args.model.value[0].property;
		if (property != "severity" && property != "severity_conditional") {
			this.args.model.value = A(DEFAULT_SEVERITY_VALUE);
		}
	}

	get severity() {
		return this.args.model.value.find(element => element.property  === "severity" );
	}

	get severityConditional() {
		return this.args.model.value.find(element => element.property  === "severity_conditional" );
	}


	// Dropdown choices
	// Not translating this - as these are exact values expected in Alert APIs
	get severityOptions() {
		let operators = this.args.operators;
		translatePaths(operators, this.intl);
		return A(operators);
	}


	get hasError() {
		return !!(this.args.showError && (this.severityConditionalErr));
	}

	@action
	updateSeverityValue(value) {
		let newSeverity = { property: 'severity', operator: 'is', value: value};
		this.args.model.value = this.args.model.value.map((ele) => {
			if(ele.property === "severity"){
				return newSeverity;
			}
			return ele;
		});
	}



	@action
	updateConditionalVal(severity_conditional, ev) {
		if (ev.target.value >= 1) {
			let newSeverityConditional = { property: 'severity_conditional', operator: severity_conditional.operator, value: ev.target.value }
			this.args.model.value = this.args.model.value.map((ele) => {
				if(ele.property === "severity_conditional"){
					return newSeverityConditional;
				}
				return ele;
			});
		} else {
			ev.target.value = 1;
		}
	}
}
