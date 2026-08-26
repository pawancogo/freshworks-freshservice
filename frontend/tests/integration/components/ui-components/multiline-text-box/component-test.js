import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import MultilineTextBox from '../../../../pages/components/ui-components/multiline-text-box';

// Wait method implemented to account for the debounce delay
async function wait(timeout = 100) {
  return new Promise((resolve) => {
    setTimeout(resolve, timeout);
  });
}

module('Integration | Component | ui-components/multiline-text-box', function(hooks) {
  setupRenderingTest(hooks);
	setupSinonSandbox(hooks);

  test('it renders', async function(assert) {
    await render(hbs`<UiComponents::MultilineTextBox />`);
    assert.ok(MultilineTextBox.isVisible, 'it renders multiline text box');
  });

	test('it should submit only if minimum characters entered', async function(assert) {
		const TEST_INPUT = 'abc'
		this.set('minLength', 3);
		this.set('debounceDealy', 50); //ms
		const onSubmitSpy = sinon.spy((value)=>{
			assert.equal(value, TEST_INPUT);
		})

		this.set('searchCallback', onSubmitSpy)
   	await render(hbs`<UiComponents::MultilineTextBox
		 @minLength={{this.minLength}}
		 @debounceDelay={{this.debounceDealy}}
		 @searchCallback = {{this.searchCallback}}
		 />`);

		assert.notOk(MultilineTextBox.actionButtons.isDisplayed, 'submit and clear buttons are not displayed');
		await MultilineTextBox.multilineInput.enter();
		assert.notOk(onSubmitSpy.called, 'submit callback not called');
		await MultilineTextBox.multilineInput.fillIn(TEST_INPUT);
		assert.ok(MultilineTextBox.actionButtons.isDisplayed, 'submit and clear buttons are displayed');
		await MultilineTextBox.multilineInput.enter();
		await wait();
		assert.ok(onSubmitSpy.calledOnce, 'submit callback called once on "Enter"');
  });

	test('Should clear input when clear button is clicked', async function(assert) {
		const TEST_INPUT = 'abc'
		this.set('minLength', 3);

		const onClearSpy = sinon.spy(()=>{
			//do nothing
		})

		this.set('clearCallback', onClearSpy)
   	await render(hbs`<UiComponents::MultilineTextBox
		 @minLength={{this.minLength}}
		 @clearCallback = {{this.clearCallback}}
		 />`);

		await MultilineTextBox.multilineInput.fillIn(TEST_INPUT);
		assert.equal(MultilineTextBox.multilineInput.value, TEST_INPUT, 'input contains filled characters');
		await MultilineTextBox.actionButtons.clearButton.click();
		assert.equal(MultilineTextBox.multilineInput.value.length, 0, 'input contains 0 characters');
		assert.ok(onClearSpy.calledOnce, 'clear callback called');
  });

	test('Should not show submit button on using debounce', async function(assert) {
		const TEST_INPUT = 'abc'
		this.set('minLength', 3);
		this.set('debounce', true);
		this.set('autoFocus', true);
		this.set('debounceDealy', 50); //ms

   	await render(hbs`<UiComponents::MultilineTextBox
		 @minLength={{this.minLength}}
		 @debounceDelay={{this.debounceDealy}}
		 @debounce = {{this.debounce}}
		 @autoFocus = {{this.autoFocus}}
		 />`);

		await MultilineTextBox.multilineInput.fillIn(TEST_INPUT);
		assert.equal(MultilineTextBox.multilineInput.value, TEST_INPUT, 'input contains filled characters');
		assert.ok(MultilineTextBox.actionButtons.clearButton.isVisible, 'clear button is displayed on debounce')
		assert.notOk(MultilineTextBox.actionButtons.submitButton.isVisible, 'submit button not displayed on debounce')
  });

	test('Should set height to auto when blurred', async function(assert) {
		const TEST_INPUT = 'abc'
		this.set('minLength', 3);

   	await render(hbs`<UiComponents::MultilineTextBox
		 @minLength={{this.minLength}}
		 />`);

		await MultilineTextBox.multilineInput.fillIn(TEST_INPUT);
		assert.equal(MultilineTextBox.multilineInput.value, TEST_INPUT, 'input contains filled characters');
		assert.notEqual(MultilineTextBox.multilineInput.styles?.height, 'auto', 'input not collased');
		await MultilineTextBox.multilineInput.blur();
		assert.equal(MultilineTextBox.multilineInput.styles?.height, 'auto', 'input collapsed to first line');
  });

	test('Should not set height to auto when blurred if collapseOnFocusOut is false', async function(assert) {
		const TEST_INPUT = 'abc'
		this.set('minLength', 3);
		this.set('collapseOnFocusOut', false);

   	await render(hbs`<UiComponents::MultilineTextBox
		 @minLength={{this.minLength}}
		 @collapseOnFocusOut={{this.collapseOnFocusOut}}
		 />`);

		await MultilineTextBox.multilineInput.fillIn(TEST_INPUT);
		assert.equal(MultilineTextBox.multilineInput.value, TEST_INPUT, 'input contains filled characters');
		assert.notEqual(MultilineTextBox.multilineInput.styles?.height, 'auto', 'input not collased');
		await MultilineTextBox.multilineInput.blur();
		assert.notEqual(MultilineTextBox.multilineInput.styles?.height, 'auto', 'input not collapsed to first line on blur');
  });

	test('Should render svg icon if icon prop is passed', async function(assert) {
		this.set('icon', 'freddy-new');

   	await render(hbs`<UiComponents::MultilineTextBox
		 @icon={{this.icon}}
		 />`);

		assert.ok(MultilineTextBox.labelContainer.isIconVisible, 'icon is rendered');
  });
	
	test('Should show error message if error message passed', async function(assert) {
		this.set('errorMessage', 'Something went wrong');

   	await render(hbs`<UiComponents::MultilineTextBox
		 @errorMessage={{this.errorMessage}}
		 />`);

		assert.ok(MultilineTextBox.errorText.isVisible, 'error message is displayed');
		assert.ok(MultilineTextBox.errorText.text, '"Something went wrong" message is shown');
  });

});
