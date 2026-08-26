import Component from "@glimmer/component";
import  { set, action } from "@ember/object";
import { inject as service } from "@ember/service";
import { A } from "@ember/array";
import { ITILDESK_AMS_NAMESPACE } from "freshservice/constants/ams/common";

export default class AdminItomIncidentRulesServiceComponentComponent extends Component {
	@service fetch;

	get serviceUrl() {
		return `${this.fetch.host}${ITILDESK_AMS_NAMESPACE}/services?include=type_fields`;
	}

	get hasError() {
		return this.args.showError && this.args.model.validations.attrs.value.isInvalid;
	}

	get dropDownChoices() {
		return A(this.args.operators);
	}

	// Get the selected 'operator' choice from the operator dropDownChoices
	get selectedValue() {
		return this.dropDownChoices.findBy("value", this.args.model.operator);
	}

	// Update the 'operator' choice
	@action
	onUpdateOperator(choice) {
		this.args.model.operator = choice.value;
	}

	@action
	updateServiceName(object, formField, newValue) {
		set(this.args.modelCopy, 'value', newValue);
		const values = newValue.map((service) => service.display_id);
		set(this.args.model, 'value', values);
	}
}
