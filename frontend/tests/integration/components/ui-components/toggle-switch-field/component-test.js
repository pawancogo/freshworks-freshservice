import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import EmberObject, { setProperties } from '@ember/object';
import { create } from 'ember-cli-page-object';

import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import  { toggleSwitchField } from 'freshservice/tests/pages/components/ui-components/form-field';

const toggleSwitchFieldPageObject = create({
	scope: '[data-test-field-name="isToggled"]',
	...toggleSwitchField
});

module('Integration | Component | ui-components/toggle-switch-field', function(hooks) {
  setupRenderingTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		const sinon = getSinonContext();
		const model = EmberObject.create({
			isToggled: true
		});
		const propertyName = 'isToggled';

		const schema = {
			label: 'switch field'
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
      <UiComponents::ToggleSwitchField
				@model = {{this.model}}
				@propertyName = "isToggled"
				@schema = {{this.schema}}
				@onUpdate = {{this.onUpdateSpy}}
			/>
    `);
	}

  test('it renders', async function(assert) {
    await renderComponent();
		assert.equal(toggleSwitchFieldPageObject.label.text, 'switch field', 'toggle switch label is rendered');
		assert.ok(toggleSwitchFieldPageObject.checkbox.checked, 'toggle switch is checked');

		await toggleSwitchFieldPageObject.checkbox.click();
		assert.ok(this.onUpdateSpy.calledWithExactly(this.model, this.propertyName, false), 'toggle switch is not checked');
  });

  test('it works when onUpdate is not passed', async function(assert) {
		this.onUpdateSpy = undefined;
    await renderComponent();
		assert.equal(toggleSwitchFieldPageObject.label.text, 'switch field', 'toggle switch label is rendered');
		assert.ok(toggleSwitchFieldPageObject.checkbox.checked, 'toggle switch is checked');

		await toggleSwitchFieldPageObject.checkbox.click();
		assert.notOk(toggleSwitchFieldPageObject.checkbox.checked, 'toggle switch is not checked');
  });
});
