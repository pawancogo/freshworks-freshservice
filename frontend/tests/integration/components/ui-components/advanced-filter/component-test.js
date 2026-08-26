import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import advanceFilter from '../../../../pages/components/ui-components/advanced-filter/advance-filter';
import agents from "freshservice/mirage/fixtures/autocomplete-agents";

const dateFieldOption = {
	allowClear: false,
	translations: {
		cancel: 'cancel',
		update: 'update',
		clear: 'clear',
		month: 'month',
		year: 'year'
	},
	defaultValue: {
		from: '2023-11-10T18:30:00.000Z',
		to: '2023-12-10T18:30:00.000Z',
	},
	dateFormat: "DD MMM, YYYY",
};

const keyChoices = [
	{
		value: 'subject',
		text: 'Subject',
		fieldType: 'default_subject',
		domType: 'text',
		options: [],
	},
	{
		text: 'Source',
		value: 'source',
		fieldType: 'default_source',
		domType: 'dropdown',
		options: [
			{ id: '1', name: 'Email' },
			{ id: '2', name: 'Portal' },
			{ id: '3', name: 'Phone' },
			{ id: '4', name: 'Chat' },
		],
	},
	{
		text: 'Agent',
		value: 'responder_id',
		fieldType: 'default_agent',
		domType: 'dropdown_blank',
		options: [],
	},
	{
		text: 'Created At',
		value: 'created_at',
		fieldType: 'default_date',
		domType: 'date',
	}
];

const groupedChoices = [
	{ value: "impact", group: 1, text: "Set impact as" },
	{ value: "urgency", group: 1, text: "Set urgency as" },
	{ value: "department", group: 2, text: "Set department as" },
	{ value: "category", group: 2, text: "Set category as" },
	{ value: "priority", group: 4, text: "Set priority as" },
	{ value: "status", group: 4, text: "Set status as" }
];

const CONDITION_OPERATORS = {
	choicelist: [
		{
			text: 'fs.ams.rules.form.is',
			value: 'is',
		},
		{
			text: 'fs.ams.rules.form.includes',
			value: 'is_in',
		},
	],
	date: [
		{
			text: 'fs.common.between',
			value: 'between',
		},
	],
	checkbox: [
		{
			text: 'fs.ams.rules.form.is',
			value: 'is',
		},
	],
	text: [
		{
			text: 'fs.ams.rules.form.is',
			value: 'is',
		},
	],
};

module(
	'Integration | Component | UI-components/advance-filter',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(function (assert) {
			this.setProperties({
				keyChoices: keyChoices,
				groupedChoices: groupedChoices,
				fields: [],
				onFormSubmit: function() {
					assert.ok("Form submit cb called");
				},
				conditionChoices: CONDITION_OPERATORS
			})
		});

		test('Should add a new row for condion on click of add condition button', async function (assert) {
			await render(
				hbs`<UiComponents::AdvancedFilter
				@keyChoices={{this.keyChoices}}
				@fields={{this.fields}}
				@onFilterApply={{this.onFormSubmit}}
				@conditionChoices={{this.conditionChoices}}
			/>`
			);

			await advanceFilter.clickAddCondtion();
			assert.equal(advanceFilter.isRuleAttrVisible, true);
		});

		test('Should delete the row on click of delete icon', async function(assert) {
			await render(
				hbs`<UiComponents::AdvancedFilter
				@keyChoices={{this.keyChoices}}
				@fields={{this.fields}}
				@onFilterApply={{this.onFormSubmit}}
				@conditionChoices={{this.conditionChoices}}
			/>`
			);

			await advanceFilter.clickAddCondtion();
			assert.equal(advanceFilter.isRuleAttrVisible, true);
			await advanceFilter.clickDltCondition();
			assert.equal(advanceFilter.isRuleAttrVisible, false);
		});

		test('Should update the field values for text field in condition row and invoke cb on click of apply button', async function(assert) {
			const textInput = 'test subject';

			await render(
				hbs`<UiComponents::AdvancedFilter
				@keyChoices={{this.keyChoices}}
				@fields={{this.fields}}
				@onFilterApply={{this.onFormSubmit}}
				@conditionChoices={{this.conditionChoices}}
			/>`
			);

			await advanceFilter.clickAddCondtion();

			await advanceFilter.clickFirstFieldOption();
			assert.equal(advanceFilter.isKeyChoiceSelected, true);

			await advanceFilter.clickFirstOption();
			assert.equal(advanceFilter.isOperatorSelected, true);

			await advanceFilter.fillInputField(textInput);
			assert.equal(advanceFilter.inputFieldVal, textInput);

			await advanceFilter.clickFilterApplyBtn();
			assert.expect(4);
		})

		test('Should show the error when field is incompelte', async function(assert) {
			this.setProperties({
				keyChoices: [keyChoices[1]]
			})

			await render(
				hbs`<UiComponents::AdvancedFilter
				@keyChoices={{this.keyChoices}}
				@fields={{this.fields}}
				@onFilterApply={{this.onFormSubmit}}
				@conditionChoices={{this.conditionChoices}}
			/>`)



			await advanceFilter.clickAddCondtion();
			await advanceFilter.clickFirstFieldOption();
			await advanceFilter.clickSecondOption();
			await advanceFilter.clickFilterApplyBtn();
			assert.equal(advanceFilter.isErrorFieldVisible, true, "Incomplete error msg is shown");

		})

		test('Should clear all the field values on click of reset button', async function(assert) {
			this.setProperties({
				fields: [
					{
						fieldName: 'default_subject',
						selectedFieldChoice: [
							{
								text: 'Subject',
								value: 'subject',
								fieldType: 'default_subject',
								domType: 'text',
							},
						],
						conditionName: 'is',
						selectedConditionChoice: [{ text: 'is', value: 'is' }],
						fieldVal: 'Incident',
						conditionFieldType: 'text'
					}
				]
			})

			await render(
				hbs`<UiComponents::AdvancedFilter
				@keyChoices={{this.keyChoices}}
				@fields={{this.fields}}
				@onFilterApply={{this.onFormSubmit}}
				@conditionChoices={{this.conditionChoices}}
			/>`);

			assert.equal(advanceFilter.isOperatorSelected, true);
			assert.equal(advanceFilter.isKeyChoiceSelected, true);

			await advanceFilter.clickResetBtn();

			assert.equal(advanceFilter.isOperatorSelected, false);
			assert.equal(advanceFilter.isKeyChoiceSelected, false);

		})

		test('Should select the correct value for dropdown field', async function(assert) {

			this.setProperties({
				keyChoices: [keyChoices[1]]
			})

			await render(
				hbs`<UiComponents::AdvancedFilter
				@keyChoices={{this.keyChoices}}
				@fields={{this.fields}}
				@onFilterApply={{this.onFormSubmit}}
				@conditionChoices={{this.conditionChoices}}
			/>`);

			await advanceFilter.clickAddCondtion();

			await advanceFilter.clickFirstFieldOption();
			assert.equal(advanceFilter.isKeyChoiceSelected, true);

			await advanceFilter.clickFirstOption();
			assert.equal(advanceFilter.isOperatorSelected, true);

			await advanceFilter.clickOptionFieldTrigger();
			await advanceFilter.clickFirstOption();
			assert.equal(advanceFilter.selectedFieldVal, this.keyChoices[0].options[0].name);
		})

		test('Should select the autocomplete and fetch the options based on input', async function(assert) {
			const keyWord = 'Su';
			const selectedOption = agents.agents.find(agent => agent.value.includes(keyWord));
			this.setProperties({
				keyChoices: [keyChoices[2]]
			})

			this.server.get("api/_/search/autocomplete/agents", () => {
				return { results: agents.agents };
			});

			await render(
				hbs`<UiComponents::AdvancedFilter
				@keyChoices={{this.keyChoices}}
				@fields={{this.fields}}
				@onFilterApply={{this.onFormSubmit}}
				@conditionChoices={{this.conditionChoices}}
			/>`);

			await advanceFilter.clickAddCondtion();

			await advanceFilter.clickFirstFieldOption();
			await advanceFilter.clickFirstOption();
			await advanceFilter.clickOptionFieldTrigger();

			await advanceFilter.fillAutocompleteInput("Su");
			await advanceFilter.clickFirstOption();
			assert.equal(advanceFilter.selectedFieldVal, selectedOption.value);
		});

		test('Should date ranger calendar present when date field is selected', async function(assert) {
			this.setProperties({
				keyChoices: [keyChoices[3]],
				dateFieldOption
			});

			await render(
				hbs`<UiComponents::AdvancedFilter
				@keyChoices={{this.keyChoices}}
				@fields={{this.fields}}
				@onFilterApply={{this.onFormSubmit}}
				@dateFieldOption = {{this.dateFieldOption}}
				@conditionChoices={{this.conditionChoices}}
			/>`);

			await advanceFilter.clickAddCondtion();

			await advanceFilter.clickFirstFieldOption();
			await advanceFilter.clickFirstOption();
			assert.equal(advanceFilter.isDateRangeFieldVisible, true);
		});

		test('Should focus first choice after moving to second choice and select on enter', async function (assert) {
			assert.expect(3);
			await render(
				hbs`<UiComponents::AdvancedFilter
				@keyChoices={{this.keyChoices}}
				@fields={{this.fields}}
				@onFilterApply={{this.onFormSubmit}}
				@conditionChoices={{this.conditionChoices}}
			/>`);
			await advanceFilter.clickAddCondtion();

			// Step 1: Move focus from first choice to second choice
			await advanceFilter.arrowDownChoices();
			await advanceFilter.arrowDownChoices();
			assert.equal(advanceFilter.secondFieldOption.isCurrent, 'true', 'The second option should be focused after pressing ArrowDown');

			// Step 2: Move focus back to the first choice
			await advanceFilter.arrowUpChoices();
			assert.equal(advanceFilter.firstOption.isCurrent, 'true', 'The first option should be focused after pressing ArrowUp from the second option');

			// Step 3: Select the first choice by pressing Enter
			await advanceFilter.selectChoiceOnEnter();
			assert.equal(advanceFilter.selectedKeyChoiceVal, this.keyChoices[0].text, 'The first option should be selected on pressing Enter');
		});

        test('Should focus second choice on mouse enter and focus out on mouse leave', async function (assert) {
			assert.expect(2);
			await render(
				hbs`<UiComponents::AdvancedFilter
				@keyChoices={{this.keyChoices}}
				@fields={{this.fields}}
				@onFilterApply={{this.onFormSubmit}}
				@conditionChoices={{this.conditionChoices}}
			/>`);
			await advanceFilter.clickAddCondtion();
			
			await advanceFilter.focusOptionMouseEnter();
			assert.equal(advanceFilter.secondFieldOption.isCurrent, 'true', 'The Second option should be focused on mouse enter');

            await advanceFilter.focusOutOptionMouseLeave();
			assert.equal(advanceFilter.secondFieldOption.isCurrent, 'false','The Second option should be focus out on mouse Leave');
		});

		test('Should handle key down wihtout any error when choices are empty', async function(assert) {
			assert.expect(1);
			this.set('keyChoices', []);
			this.set('fields', []);
			this.set('conditionChoices', []);

			await render(
				hbs`<UiComponents::AdvancedFilter
				@keyChoices={{this.keyChoices}}
				@fields={{this.fields}}
				@onFilterApply={{this.onFormSubmit}}
				@conditionChoices={{this.conditionChoices}}
				/>`
			);
			await advanceFilter.clickAddCondtion();
			await advanceFilter.arrowDownChoices();
			assert.notOk(advanceFilter.hasDropdownContent, 'No options should be available when choices are empty');
		});

		test('handleKeyDown: Escape key', async function(assert) {
			assert.expect(1);

			await render(
				hbs`<UiComponents::AdvancedFilter
				@keyChoices={{this.keyChoices}}
				@fields={{this.fields}}
				@onFilterApply={{this.onFormSubmit}}
				@conditionChoices={{this.conditionChoices}}
				/>`
			);

			await advanceFilter.clickAddCondtion();
			await advanceFilter.triggerKeydownEscape()

			assert.false(advanceFilter.isDropdownVisible, 'The dropdown should be closed when Escape key is pressed');
		});

		test('Grouped choice test', async function (assert) {
			assert.expect(3);
			await render(
				hbs`<UiComponents::AdvancedFilter
				@keyChoices={{this.groupedChoices}}
				@fields={{this.fields}}
				@onFilterApply={{this.onFormSubmit}}
				@conditionChoices={{this.conditionChoices}}
			/>`);
			await advanceFilter.clickAddCondtion();
			await advanceFilter.arrowDownChoices();
			await advanceFilter.arrowDownChoices();
			await advanceFilter.arrowDownChoices();
			assert.equal(advanceFilter.ThirdFieldOption.isCurrent, 'true', 'The second group first option should be focused after pressing ArrowDown 3 times');

			await advanceFilter.arrowUpChoices();
			assert.equal(advanceFilter.secondFieldGroupOption.isCurrent, 'true', 'The second option in first group should be focused after pressing ArrowUp from the third option');

			await advanceFilter.selectChoiceOnEnter();
			assert.equal(advanceFilter.selectedKeyChoiceVal, this.groupedChoices[1].text, 'Second option from first group should be selected on pressing Enter');
		});
	}
);