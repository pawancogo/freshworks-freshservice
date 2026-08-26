import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import EmberObject, { setProperties } from '@ember/object';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { getOwner } from '@ember/application';
import { validator, buildValidations } from 'ember-cp-validations';
import { create } from 'ember-cli-page-object';

import { PAGE_TYPE_LABEL_COMPONENT_PATH } from 'freshservice/constants/admin/status-page/security-settings';
import customRadioGroupObject from 'freshservice/tests/pages/components/ui-components/custom-radio-group';

const customRadioGroup = create(customRadioGroupObject);
module('Integration | Component | ui-components/custom-radio-group', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		// validations is added for testing purpose only
		// eslint-disable-next-line
		const model = EmberObject.extend({
      property: 'test1'
    }).extend(buildValidations({
      property: validator('length', { min: 255 })
    })).create(getOwner(this).ownerInjection());

		const options = [
			{
				id: 'test1',
				label: 'option1',
				description: 'description1',
			},
			{
				id: 'test2',
				label: 'option2',
				description: 'description2',
			}
		];
		const label = 'label';
		const fieldOptions = PAGE_TYPE_LABEL_COMPONENT_PATH;
		const sinon = getSinonContext();
		const updateSpy = sinon.spy();
		setProperties(this, {
			options,
			label,
			fieldOptions,
			model,
			sinon,
			updateSpy
		});
	});

	const renderComponent = () => {
		return render(hbs`
			<div class="ember-form">
				<form>
					<UiComponents::CustomRadioGroup
						@optionValuePath = "id"
						@options = {{this.options}}
						@fieldOptions = {{this.fieldOptions}}
						@label = {{this.label}}
						@propertyName = "property"
						@formScope = {{this.formScope}}
						@object	= {{this.model}}
						@hint = {{this.hint}}
						@update = {{this.updateSpy}}
					/>
				</form>
			</div>
		`);
	}

  test('it renders', async function(assert) {
    await renderComponent();
		assert.expect(9 + this.options.length * 4);
    assert.equal(customRadioGroup.label.text, this.label, 'label is rendered');
    assert.equal(customRadioGroup.radioFields.length, this.options.length, 'radio input options are rendered');

		customRadioGroup.radioFields.forEach((radioField, index) => {
			const inputField = radioField.input.isPresent && radioField.input.isHidden;
			assert.ok(inputField , 'input field is rendered but hidden in custom radio group');
			assert.equal(radioField.input.value, this.options[index].id);
			assert.equal(radioField.label.text, `${this.options[index].label} ${this.options[index].description}`,'input label is visible');
			assert.equal(radioField.selectedIcon.name, 'online', 'default selected icon is rendered');
		});

		//first radio is selected
		const firstRadioField = customRadioGroup.radioFields[0];
		const secondRadioField = customRadioGroup.radioFields[1];
		assert.ok(firstRadioField.input.checked, 'first radio field is selected');
		assert.ok(firstRadioField.selectedIcon.isVisible, 'selected icon is visible');
		assert.notOk(secondRadioField.input.checked, 'second radio field is not selected');
		assert.ok(secondRadioField.selectedIcon.isHidden, 'selected icon is hidden');

		await secondRadioField.input.click();
		assert.ok(secondRadioField.input.checked, 'second radio field is selected');
		assert.notOk(firstRadioField.input.checked, 'first radio field is not selected');
		assert.ok(this.updateSpy.called, 'update action is called');
  });

	test('it renders radio field with user selected icon', async function(assert) {
		const selectedIcon = 'cart';
		this.fieldOptions.radioFieldSelectedIcon = selectedIcon;
    await renderComponent();
		assert.expect(2);
		customRadioGroup.radioFields.forEach((radioField) => {
			assert.equal(radioField.selectedIcon.name, selectedIcon, 'user selected icon is rendered');
		});
  });

	test('it renders error message and hint', async function(assert) {
		this.formScope = {
			showErrorMessage: true
		};
		this.hint = 'test hint';
    await renderComponent();
		assert.equal(customRadioGroup.hint.text, this.hint, 'hint is rendered');
		assert.ok(!!customRadioGroup.error.text.length, 'Error message is rendered');
  });
});
