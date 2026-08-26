import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import EmberObject, { setProperties } from '@ember/object';
import { create } from 'ember-cli-page-object';

import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import  { getColorInputFieldPageObject } from 'freshservice/tests/pages/components/ui-components/form-field';

const ColorInputFieldPageObject = create({
	...getColorInputFieldPageObject('textColor')
});


module('Integration | Component | ui-components/color-input-field', function(hooks) {
  setupRenderingTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		const sinon = getSinonContext();
		const model = EmberObject.create({
			textColor: '#ffffff'
		});
		const propertyName = 'textColor';

		const schema = {
			label: 'color field',
			placeholder: 'placeholder',
			required: true,
			fieldClasses: 'custom-class'
		};

		const onUpdateSpy = sinon.spy();

		setProperties(this, {
			model,
			schema,
			sinon,
			onUpdateSpy,
			propertyName
		});
	});

	const renderComponent = async () => {
		await render(hbs`
      <UiComponents::ColorInputField
				@model = {{this.model}}
				@propertyName = {{this.propertyName}}
				@schema = {{this.schema}}
				@onUpdate = {{this.onUpdateSpy}}
			/>
    `)
	}

  test('it renders', async function(assert) {
    await renderComponent();
		assert.equal(ColorInputFieldPageObject.textInput.label.text, 'color field *', 'label is rendered');
		assert.equal(ColorInputFieldPageObject.textInput.input.placeholder, 'placeholder', 'placeholder is rendered');
		assert.equal(ColorInputFieldPageObject.textInput.input.value, this.model.textColor, 'color value is rendered');
  });

  test('it updates/inputs color value', async function(assert) {
    await renderComponent();
		const expectedInputValue = '#112233';
		await ColorInputFieldPageObject.colorInput.fillIn(expectedInputValue);
		assert.ok(this.onUpdateSpy.calledWithExactly(this.model, this.propertyName, expectedInputValue), 'updated successfully');
  });

  test('it updates/inputs color value without onUpdate handler', async function(assert) {
		this.onUpdateSpy = undefined;
    await renderComponent();
		const expectedInputValue = '#112233';
		await ColorInputFieldPageObject.colorInput.fillIn(expectedInputValue);
		assert.equal(ColorInputFieldPageObject.textInput.input.value, expectedInputValue, 'color value is rendered');
  });
});
