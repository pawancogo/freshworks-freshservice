/** this function takes in an array with nested objects and returns an object with 3 arrays containing 3 levels
 example input = [{
			id: 1,
			value: 'Hardware',
			nested_options: [{
				id: 2,
				value: "Computer",
				nested_options: [{
					id: 3,
					value: "Mac"
				}]
			}]
		}]
	output = {
		level1: [{id: 1, value: "Hardware", dependentIds: {choice: [2]}}],
		level2: [{id: 2, value: "Computer", dependentIds: {choice: [3]}}],
		level3: [{id: 3, value: "Mac"]
	}
**/
import { CUSTOM_DROPDOWN_UNASSIGNED } from 'freshservice/constants/filter-fields-options';

const constructNestedFieldChoices = function(choices, {level1, level2, level3}, intl, config) {
	if(config?.unassignedFilter){
		const unassignedChoice = {...CUSTOM_DROPDOWN_UNASSIGNED, dependentIds: {choice: []}};

		unassignedChoice.label = intl.t(unassignedChoice.label);
		level1.push(unassignedChoice);
		level2.push(unassignedChoice);
		level3.push(unassignedChoice);
	}

	let level1ChildIds, level2ChildIds;

	choices.forEach(choice => {
		level1ChildIds = [];
		if(config?.unassignedFilter && choice.nested_options.length){
			level1ChildIds.push('-1');
		}
		choice.nested_options.forEach(ch => {
			level2ChildIds = [];
			level1ChildIds.push(String(ch.id));
			if(config?.unassignedFilter && ch.nested_options.length){
				level2ChildIds.push('-1');
			}
			ch.nested_options.forEach(childChoice => {
				level2ChildIds.push(String(childChoice.id));
				level3.push({
					id: String(childChoice.id),
					value: childChoice.value,
					label: childChoice.label || null,
				})
			})
			level2.push({
				id: String(ch.id),
				value: ch.value,
				label: ch.label || null,
				dependentIds: { choice: level2ChildIds }
			});
		})
		level1.push({
			id: String(choice.id),
			value: choice.value,
			label: choice.label || null,
			dependentIds: { choice: level1ChildIds }
		});
	});
	return {level1, level2, level3};
}

// this function constructs an object which is supported by Ember Dynamic Form - Dependent Field Component
const constructNestedFieldComponentInput = function(options, field) {
	return {
		name: options.level1[0],
		getChoices: options.level1[1],
		inputType: 'power-select-dependent-field',
		fieldOptions: { dependent: true, escapeOptionText: true },
		value: field[options.level1[0]],
		disableCamelize: true,
		editable: true,
		isNested: true,
		fields: [
			{
				name: options.level2[0],
				editable: true,
				getChoices: options.level2[1],
				inputType: 'power-select-dependent-field',
				fieldOptions: { dependent: true, escapeOptionText: true },
				renderInPlace: true,
				optionLabelPath: 'value',
				value: field[options.level2[0]],
				disableCamelize: true,
				isNested: true,
				fields: [
					{
						name: options.level3[0],
						editable: true,
						getChoices: options.level3[1],
						inputType: 'power-select-dependent-field',
						fieldOptions: { dependent: true, escapeOptionText: true },
						optionLabelPath: 'value',
						renderInPlace: true,
						fields: [],
						value: field[options.level3[0]],
						disableCamelize: true,
						isNested: true
					}
				]
			}
		]
	}
}

export default {
	constructNestedFieldChoices,
	constructNestedFieldComponentInput
}
