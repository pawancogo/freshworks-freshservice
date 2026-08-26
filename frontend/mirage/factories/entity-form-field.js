import faker from 'faker';
import { trait } from 'ember-cli-mirage';

const DEFAULT_CATEGORY_FIELD = {
	0: ['category', 'Category'],
	1: ['sub_category', 'Sub-Category'],
	2: ['item_category', 'Item']
}

const generateNestedFieldFactory = (fieldType, fieldName, index) => ({
	id: faker.random.number(),
	created_at: faker.date.recent().toISOString(),
	updated_at: faker.date.recent().toISOString(),
	name: fieldType === 'default_category' ? DEFAULT_CATEGORY_FIELD[index][0] : `${fieldName}_1`,
	label: fieldType === 'default_category' ? DEFAULT_CATEGORY_FIELD[index][1] : `${fieldName}_2`,
	level: index + 1,
	field_id: faker.random.number(),
	column_name: null,
});

const generateChoiceList = (noOfChoices = 4) => {
	const choices = [];
	for (let i = 0; i < noOfChoices; i++) {
		choices.push({ id: i + 1, value: faker.lorem.word(), label: faker.lorem.word() });
	}
	return choices;
}

const generateNestedChoiceList = () => {
	return [1, 1, 'A', 'A', [2, 2, 'B', 'B', [3, 3, 'C', 'C', []]]];
}

const generateNestedFields = (fieldType, fieldName) => {
	const nestedFields = [];
	for (let i = 0; i < 2; i++) {
		nestedFields.push(generateNestedFieldFactory(fieldType, fieldName, i + 1));
	}
	return nestedFields;
}

const generateNestedChoices = (id, displayId, value, label, nestedOptions = []) => {
	if(!nestedOptions.length) return { id, display_id: displayId, value, label };
	return { id, display_id: displayId, value, label, nested_options: [generateNestedChoices(...nestedOptions)] }
};

export default {
	id(i) {
		return i + 1;
	},
	created_at: () => faker.date.recent().toISOString(),
	updated_at: () => faker.date.recent().toISOString(),
	name: faker.lorem.word(),
	withCustomNameTrait: trait({
		name() {
			return this.customName || faker.lorem.word();
		}
	}),
	label: faker.lorem.word(),
	description: () => faker.lorem.word(),
	required: false,
	required_for_closure: false,
	position: () => faker.random.number(),
	default_field: false,
	nested_fields: () => ([]),
	column_name: null,
	field_type: null,
	workspace_id: 1,
	placeholder: null,
	helptext: null,
	hint: null,
	content: null,
	displayed_to_agents: true,
	data_source: null,
	lookup_config: null,
	export_label: null,

	// no choices if none of the traits are passed
	choices: () => ([]),

	// dropdown field - generate random 4 choices
	withChoiceTrait: trait({
		choices() {
			return this.customChoices?.length ? this.customChoices : generateChoiceList();
		}
	}),

	// nested field - generate nested field choices
	withNestedChoiceTrait: trait({
		choices() {
			let choices = this.customChoices?.length ? this.customChoices : generateNestedChoiceList();
			return [generateNestedChoices(...choices)];
		}
	}),

	// nested field - generate nested fields
	withNestedFieldTrait: trait({
		nested_fields() {
			return generateNestedFields(this.field_type, this.name);
		}
	})
};