import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import RadioListField from 'freshservice/tests/pages/components/ui-components/radio-list-field';

module(
	'Integration | Component | ui-components/radio-list-field',
	function (hooks) {
		setupRenderingTest(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			const obj = {
				propertyName: '',
			};
			const options = [
				{ id: 1, label: 'option1' },
				{ id: 2, label: 'option2' },
			];
			const sinon = getSinonContext();
			setProperties(this, {
				obj,
				options,
				onSearchInput: sinon.spy(),
			});
		});
		test('it renders', async function (assert) {
			await render(
				hbs`<UiComponents::RadioListField
      @options={{this.options}}
      @object = {{this.obj}}
      @propertyName = "propertyName"
			@onSearchInput = {{this.onSearchInput}}
      @labelComponent = {{component "module-changes/details/associate-maintenance-window/option"}}>
    </UiComponents::RadioListField>`
			);

			assert.equal(RadioListField.radioFields.length, this.options.length);
			const firstOption = RadioListField.radioFields.objectAt(0);
			assert.ok(
				firstOption.labelComponent.isVisible,
				'Label component is rendered'
			);
			assert.ok(
				RadioListField.searchInput.isVisible,
				'Search input field is rendered'
			);
		});

		test('filters options by search term', async function (assert) {
			await render(
				hbs`<UiComponents::RadioListField
      @options={{this.options}}
      @object = {{this.obj}}
      @propertyName = "propertyName"
			@onSearchInput = {{this.onSearchInput}}
      @labelComponent = {{component "module-changes/details/associate-maintenance-window/option"}}>
    </UiComponents::RadioListField>`
			);

			await RadioListField.searchInput.fillIn('test');
			await RadioListField.searchInput.triggerKeyup();

			assert.ok(
				this.onSearchInput.calledWith('test'),
				'filters options by search term'
			);
		});

		test('selection of radio item', async function (assert) {
			await render(
				hbs`<UiComponents::RadioListField
			@options={{this.options}}
			@object = {{this.obj}}
			@propertyName = "propertyName"
			@onSearchInput = {{this.onSearchInput}}
			@labelComponent = {{component "module-changes/details/associate-maintenance-window/option"}}>
    </UiComponents::RadioListField>`
			);

			const selectedIndex = 0;
			const firstRadioField =
				RadioListField.radioFields.objectAt(selectedIndex);
			await firstRadioField.inputElement.click();

			assert.ok(
				firstRadioField.inputElement.checked,
				'selected radio option is in checked state'
			);
			assert.equal(
				this.obj.propertyName,
				this.options[selectedIndex],
				'radio option is selected'
			);
		});

		test('selection of radio item with onUpdate', async function (assert) {
			assert.expect(4);

			this.onUpdate = function(object, property, value) {
				assert.equal(object, this.obj, 'Passed argument "this.obj" is given as parameter in the callback');
				assert.equal(property, 'propertyName', 'Passed argument "propertyName" is given as parameter in the callback');
				assert.equal(value, this.options[0], 'First selected item in the list of object is passed as a value');
			}.bind(this);

			await render(
				hbs`<UiComponents::RadioListField
			@options={{this.options}}
			@object = {{this.obj}}
			@propertyName = "propertyName"
			@onUpdate = {{this.onUpdate}}
			@onSearchInput = {{this.onSearchInput}}
			@labelComponent = {{component "module-changes/details/associate-maintenance-window/option"}}>
    </UiComponents::RadioListField>`
			);

			const selectedIndex = 0;
			const firstRadioField =
				RadioListField.radioFields.objectAt(selectedIndex);
			await firstRadioField.inputElement.click();

			assert.ok(
				firstRadioField.inputElement.checked,
				'selected radio option is in checked state'
			);
		});

		test('renders empty state', async function (assert) {
			this.options = [];
			await render(
				hbs`<UiComponents::RadioListField
      @options={{this.options}}
      @object = {{this.obj}}
      @propertyName = "propertyName"
			@onSearchInput = {{this.onSearchInput}}
      @labelComponent = {{component "module-changes/details/associate-maintenance-window/option"}}>
				<div data-test-id="radio-list-field-empty-state"></div>
    </UiComponents::RadioListField>`
			);

			assert.ok(RadioListField.emptyState.isVisible, 'renders empty state');
		});
	}
);
