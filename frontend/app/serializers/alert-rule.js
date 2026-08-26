import ApplicationSerializer from './application';

import { inject as service } from '@ember/service';

export default class AlertRule extends ApplicationSerializer {
	@service currentAccount;
	@service router;

	serialize(snapshot) {
		let json = super.serialize(...arguments);
		// For list page enable/disable, incident create rule, actions are not needed
		if(this.router.currentRoute.name !== 'admin.itom.alert-rules.index'){
			// Incident create rule fragment
			if (json.incident_create_rule === undefined) {
				json.incident_create_rule = snapshot.attributes().incidentCreateRule.map(rule => rule.attributes());
			}
			if (json.incident_create_rule){ // Integration Names object mapped to ids
				json.incident_create_rule.forEach((rule) => {
					if (rule.property === "resource"){
						rule.value = rule.value.map(item => item.value) 
					} else {
						rule.value=rule.value.map(val => val.id || val);
					}
				});
			}

			// Actions fragment
			// Backend expects this mandate default params
			json.actions = json.actions || snapshot.attributes().actions.attributes();

			json.actions.group_id = +json.actions.group?.id || null;
			delete json.actions.group;

			json.actions.department_id = json.actions.department?.id || null;
			delete json.actions.department;

			if(json.actions.mark_as_resolved){
				//Removing ticket_type as it is not needed when action is going to be mark as resolved
				delete json.actions.ticket_type;
			}

			if (json.actions.tags) {
				json.actions.tags = json.actions.tags.map(tag => tag.value);
			}
		}
		return json;
	}

	normalizeResponse(store, ModelClass, payload, id, requestName) {
		let { alert_rule, alert_rules } = payload;

		let normalizeRuleAttrs = (rule) => {
			if (rule.actions) {
				if (rule.actions.tags) {
					rule.actions.tags = rule.actions.tags.map(tag => ({ 'value': tag }));
				}
				if(rule.actions.group_id) {
					rule.actions.group = { id: rule.actions.group_id };
					delete rule.actions.group_id;
				}
				if(rule.actions.group && !rule.actions.group.id){
					rule.actions.group = null;
				}

				if(rule.actions.department_id) {
					rule.actions.department = { id: rule.actions.department_id };
					delete rule.actions.department_id;
				}
				if(rule.actions.department && !rule.actions.department.id){
					rule.actions.department = null;
				}
			}
			if (rule.incident_create_rule){
				rule.incident_create_rule.forEach((rule) => {
					if (rule.property === "resource"){
						rule.value = rule.value.map(item => ({'value': item}))
					}
				});
			}
			
		};

		if (alert_rule) {
			normalizeRuleAttrs(alert_rule);
		} else if (alert_rules) {
			alert_rules.forEach(normalizeRuleAttrs);
		}

		return super.normalizeResponse(store, ModelClass, payload, id, requestName);
	}
}
