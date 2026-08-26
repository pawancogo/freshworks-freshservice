import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';

import translatePaths from 'freshservice/utils/translate-path-value';
import { jsonStringify } from "freshservice/utils/common";
import { URLS } from 'freshservice/constants/ams/common';
import { PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class AdminItomIncidentRulesConditionComponent extends Component {

	@service intl;
	@service currentAccount;

	get hasError() {
		return !!(this.args.showError && this.args.model.validations.attrs.value.messages.length);
	}

	get resourceLabelKey() {
		return this.currentAccount.isD42Enabled ? 'fs.common.placeholder.modules.alert.alert_resource' : 'fs.ams.rules.form.resource';
	}

	get dropDownChoices() {
		translatePaths(this.args.operators, this.intl);
		return A(this.args.operators);
	}

	get resourceURL() {
		return '/api/_/' + this.intl.formatMessage(URLS.ALERT_FILTER_SEARCHPROPS, { resource:'resource', context: 'resource', term:'' }).replace('&term=', '') + `&filter=${this.workspaceFilter}`;
	}

	get integrationNameUrl() {
		return URLS.ALERT_RULE_INTEGRATIONS_AUTOCOMPLETE + `?workspace_id=[${this.currentWorkspaceId}]`;
	}

	// Get the selected 'operator' choice from the operator dropDownChoices
	get selectedValue() {
		return this.dropDownChoices.findBy('value', this.args.model.operator);
	}

	get currentWorkspaceId() {
		return this.currentAccount.currentWorkspaceId;
	}

	get workspaceFilter() {
		return jsonStringify([{ condition:"workspace_id", operator:"is_in", value:[this.currentWorkspaceId] }])
	}

	// Update the 'operator' choice
	@action
	onUpdateOperator(choice) {
		this.args.model.operator = choice.value;
	}

	@action
	onUpdateValue(value) {
		this.args.model.value = value;
	}

	@action
	onUpdateResource(object, fieldName, newValue) {
		this.args.model[fieldName] = newValue;
	}
}
