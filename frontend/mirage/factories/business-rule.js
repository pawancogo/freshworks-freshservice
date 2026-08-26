import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

const capitalize = (str) => str.charAt(0).toUpperCase() + str.slice(1);

/**
 	* Sample invocation for a BR creation :
	* --------------------------------------
	*		1. this.server.create('business-rule', 'asReversible' , 'forChangeModule', {
	*					workspace_id: 1,
	*					condition_data: { all: [{ name: '', value: '', operator: '', evaluate_on: 'change' }, {}, ...], any: [...]},
 	*					action_data: { action: [{ name: [], property: '', values: [] }, {}, ...] },
	*				});
	*
	*		2. With proper workspace association, we can use this :
	*				let ws = server.create('workspace', asPrimaryWs, { name: 'Test WS' });
	*				let br = server.create('business-rule', { workspace_id: ws.id, condition_data: {...}, action_data: {...}  });
 	*/
export default Factory.extend({
	id(i) {
		return ++i + 100000;
	},
	created_at() {
		return faker.date.past().toISOString();
	},
	updated_at() {
		return faker.date.past().toISOString();
	},
	name(i) {
		return `[${capitalize(this.module_type)}][${capitalize(this.form_type)}] : BR ${++i}`; // Ex: `[Change][Edit_form] : BR 1`
	},
	description(i) {
		return `BR ${++i}: ${faker.lorem.sentence()}`;
	},

	// Defaults
	rule_type: 'client_side',
	state: 'active',
	is_reversible: false,
	is_validation: false,
	module_type: 'ticket',
	form_type: 'new_form',
	user_type: 'agent',
	item_id: null,
	workspace_id: null,

	// Since condition_data & action_data will be dynamic & nested, not added support for trait here.
	// To be passed during creation of the record
	condition_data: null,
	action_data: null,

	// Traits
	asReversible: trait({ is_reversible: true }),
	asNonReversible: trait({ is_reversible: false }),
	asValidationRule: trait({ is_validation: true }),
	asInactive: trait({ state: 'inactive' }),

	forChangeModule: trait({ module_type: 'change' }),
	forProblemModule: trait({ module_type: 'problem' }),
	forSrModule: trait({ module_type: 'service_request' }),
	forTicketTaskModule: trait({ module_type: 'ticket_task' }),
	forChangeTaskModule: trait({ module_type: 'change_task' }),
	forProblemTaskModule: trait({ module_type: 'problem_task' }),

	forEditForm: trait({ form_type: 'edit_form' }),
	forNewAndEditForm: trait({ form_type: 'both' }),
});
