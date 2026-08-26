// Utils
import { MOVE_FORM_PREFIX } from 'freshservice/constants/business-rule-executor';

/**
 * Normalizes business rules response by adding appropriate prefixes to field names
 * based on the form type and execution context
 * @param {Object} response - The business rules response object
 * @returns {Array} - Normalized array of business rules
 */
export function normalizeResponse(response) {
	const PREFIX_MAP = {
		move: MOVE_FORM_PREFIX,
		default: ''
	};

	/**
	 * Example:
	 * input condition:
	 * {
				"name": "workspace_id",
				"value": [
						"2"
				],
				"operator": "includes",
				"evaluate_on": "entity_to_move"
		}
	  output when PREFIX_MAP.move = 'move_form_' :
	 * {
				"name": "move_form_workspace_id",
				"value": [
						"2"
				],
				"operator": "includes",
				"evaluate_on": "entity_to_move"
		}

	 * @param {Obj} condition 
	 * @returns Object
	 */
	const normalizeCondition = (condition, moduleType) => {
		if (condition && condition.evaluate_on === 'entity_to_move' && condition.name) {
			condition.name = `${PREFIX_MAP.move}${condition.name}`
			condition.evaluate_on = moduleType;
		}
		return condition;
	}

	/**
	 * Example:
	 * input action:
	 * {
				"name": [
						"group_id"
				],
				"property": "disable",
				"execute_on": {
						"group_id": [
								"move",
								"default"
						]
				}
		}
		output when PREFIX_MAP.move = 'move_form--' :
		{
				"name": [
						"group_id",
						"move_form--group_id"
				],
				"property": "disable",
				
		}
	 * @param {Object} action 
	 * @returns Object
	 */
	const normalizeAction = (action) => {
		if (!action || !action.execute_on || !Array.isArray(action.name)) {
			return action;
		}

		let names = action.name;
		let executeOn = action.execute_on;

		Object.keys(executeOn).forEach((fieldName) => {
			const fieldIndex = names.indexOf(fieldName);
			if (fieldIndex !== -1) {
				names.splice(fieldIndex, 1);
			}
			if (Array.isArray(executeOn[fieldName])) {
				executeOn[fieldName].forEach((formType) => {
					names.push(`${PREFIX_MAP[formType]}${fieldName}`);
				});
			}
		});
		delete action?.execute_on;
		return action;
	};

	const rules = response?.business_rules || [];
	return rules.map((rule) => {
		if (rule.action_data && Array.isArray(rule.action_data.action)) {
			rule.action_data.action = rule.action_data.action.map((action) => normalizeAction(action));
		}
		
		if (rule.condition_data && typeof rule.condition_data === 'object') {
			Object.keys(rule.condition_data).forEach(operator => {
				let conditions = rule.condition_data[operator] || null;
				if (Array.isArray(conditions)) {
					rule.condition_data[operator] = conditions.map(condition => normalizeCondition(condition, rule.module_type));
				}
			});
		}
		return rule;
	});
}


