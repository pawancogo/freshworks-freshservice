import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import nestedBuilder from 'freshservice/utils/construct-nested-field-choices';

const CHOICES = [
	{
		id: 1,
		value: 'Hardware',
		nested_options: [
			{
				id: 2,
				value: "Computer",
				nested_options: [
					{
						id: 3,
						value: "Mac"
					}
				]
			}
		]
	},
	{
		id: 4,
		value: 'Software',
		nested_options: [
			{
				id: 5,
				value: "Microsoft",
				nested_options: [
					{
						id: 6,
						value: "MS Word"
					},
					{
						id: 7,
						value: "MS Excel"
					},
				]
			}
		]
	}
];

const OPTIONS = {
	level1: [],
	level2: [],
	level3: []
};

module('Unit | Utility | construct-nested-field-choices', function(hooks) {
	setupTest(hooks);
	setupTranslations(hooks);

	let intlService;
	hooks.beforeEach(function() {
		intlService = this.owner.lookup('service:intl');
	})

	test('constructNestedFieldChoices() constructs nested field choices correctly', function(assert) {

		const config = {
			unassignedFilter: true
		};

		const result = nestedBuilder.constructNestedFieldChoices(CHOICES, OPTIONS, intlService, config);

		assert.deepEqual(result.level1.length, 3, 'Level 1 array length is correct');
		assert.deepEqual(result.level2.length, 3, 'Level 2 array length is correct');
		assert.deepEqual(result.level3.length, 4, 'Level 3 array length is correct');

		assert.deepEqual(result.level1[1], {
			id: "1",
			value: "Hardware",
			label: null,
			dependentIds: {
					choice: ["-1", "2"]
			}
		}, 'Level 1 array contains correct object');

		assert.deepEqual(result.level2[1], {
			id: "2",
			value: "Computer",
			label: null,
			dependentIds: {
					choice: ["-1", "3"]
			}
		}, 'Level 2 array contains correct object');

		assert.deepEqual(result.level3[2], {
			id: "6",
			value: "MS Word",
			label: null
		}, 'Level 3 array contains correct object');
	});

	test('constructNestedFieldComponentInput() constructs nested field component input correctly', function(assert) {
		const options = {
			level1: ['level1Name', () => {}],
			level2: ['level2Name', () => {}],
			level3: ['level3Name', () => {}]
		};

		const field = {
			level1Name: 'value1',
			level2Name: 'value2',
			level3Name: 'value3'
		};

		// Expected nested field component input object
		const expectedFieldComponentInput = {
			name: 'level1Name',
			getChoices: options.level1[1],
			inputType: 'power-select-dependent-field',
			fieldOptions: { dependent: true, escapeOptionText: true },
			value: 'value1',
			disableCamelize: true,
			editable: true,
			isNested: true,
			fields: [
				{
					name: 'level2Name',
					editable: true,
					getChoices: options.level2[1],
					inputType: 'power-select-dependent-field',
					fieldOptions: { dependent: true, escapeOptionText: true },
					renderInPlace: true,
					optionLabelPath: 'value',
					value: 'value2',
					disableCamelize: true,
					isNested: true,
					fields: [
						{
							name: 'level3Name',
							editable: true,
							getChoices: options.level3[1],
							inputType: 'power-select-dependent-field',
							fieldOptions: { dependent: true, escapeOptionText: true },
							optionLabelPath: 'value',
							renderInPlace: true,
							fields: [],
							value: 'value3',
							disableCamelize: true,
							isNested: true
						}
					]
				}
			]
		};

		const actualFieldComponentInput = nestedBuilder.constructNestedFieldComponentInput(options, field);

		assert.deepEqual(actualFieldComponentInput, expectedFieldComponentInput);
	});

});
