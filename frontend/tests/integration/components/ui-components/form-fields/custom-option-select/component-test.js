import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import customOptionSelect from 'freshservice/tests/pages/components/ui-components/form-fields/custom-option-select';

module(
	'Integration | Component | ui-components/form-fields/custom-option-select',
	function (hooks) {
		setupRenderingTest(hooks);
		hooks.beforeEach(function () {
			// Set up schema and model arguments with all possible values
			this.set('schema', {
				optionValuePath: 'id',
				optionLabelPath: 'name',
				propertyName: 'selectedOption',
				placeholder: 'Select an option',
				searchEnabled: true,
				renderInPlace: true,
				disabled: false,
				label: 'Choose an Option',
				labelClasses: 'custom-label-class',
				fieldClasses: 'custom-field-class',
				options: [
					{ id: 1, name: 'Option 1', color: 'red' },
					{ id: 2, name: 'Option 2', color: 'blue' },
					{ id: 3, name: 'Option 3', color: 'green' },
				],
				fieldOptions: {
					customOptionComponent: 'ui-components/color-label',
				},
			});

			this.set('model', {
				selectedOption: null, // Initially, no option is selected
			});
		});

		test('it renders and works with all provided values', async function (assert) {
			// Render the component
			await render(hbs`
				<UiComponents::FormFields::CustomOptionSelect
					@schema={{this.schema}}
					@model={{this.model}}
					/>
		  `);

			// Assertions using the page object
			assert.strictEqual(
				customOptionSelect.label,
				'Choose an Option',
				'The label is rendered correctly'
			);
			assert.strictEqual(
				customOptionSelect.placeholder,
				'Select an option',
				'The placeholder is rendered correctly'
			);

			// Open the dropdown
			await customOptionSelect.openDropdown();
			assert.strictEqual(
				customOptionSelect.options.length,
				3,
				'All options are rendered'
			);
			assert.strictEqual(
				customOptionSelect.options[0].text,
				'Option 1',
				'The first option is correct'
			);
			assert.strictEqual(
				customOptionSelect.options[1].text,
				'Option 2',
				'The second option is correct'
			);

			// Select an option
			await customOptionSelect.options[1].click();

			// Verify selected item
			assert.strictEqual(
				customOptionSelect.selectedItem,
				'Option 2',
				'The selected item is updated correctly'
			);

			// Verify model is updated
			assert.strictEqual(
				this.model.selectedOption,
				2,
				'The model is updated with the selected option value'
			);
		});

		test('it renders with optionvaluepath as name', async function (assert) {
			this.set('schema', {
				...this.schema,
				optionValuePath: 'name'
			});
			// Render the component
			await render(hbs`
				<UiComponents::FormFields::CustomOptionSelect
					@schema={{this.schema}}
					@model={{this.model}}
					/>
		  `);
			// Open the dropdown
			await customOptionSelect.openDropdown();
			// Select an option
			await customOptionSelect.options[1].click();
				assert.strictEqual(
					this.model.selectedOption,
					'Option 2',
					'The model is updated with the selected option name'
				);
			});
	}
);
