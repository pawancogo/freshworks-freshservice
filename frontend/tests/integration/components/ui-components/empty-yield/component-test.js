import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Component | ui-components/empty-yield', function(hooks) {
	setupRenderingTest(hooks);

	test('it yields passed arguments', async function(assert) {
		this.set('value', 'testValue');
		this.set('otherValue', 'anotherTestValue');

		await render(hbs`
			<UiComponents::EmptyYield @value={{this.value}} @otherValue={{this.otherValue}} as |args|>
				<div data-test-value>{{args.value}}</div>
				<div data-test-other-value>{{args.otherValue}}</div>
			</UiComponents::EmptyYield>
		`);

		assert.dom('[data-test-value]').hasText('testValue', 'The value is yielded correctly');
		assert.dom('[data-test-other-value]').hasText('anotherTestValue', 'The other value is yielded correctly');
	});

	test('it updates when arguments change', async function(assert) {
		this.set('value', 'initialValue');
		this.set('otherValue', 'initialOtherValue');

		await render(hbs`
			<UiComponents::EmptyYield @value={{this.value}} @otherValue={{this.otherValue}} as |args|>
				<div data-test-value>{{args.value}}</div>
				<div data-test-other-value>{{args.otherValue}}</div>
			</UiComponents::EmptyYield>
		`);

		assert.dom('[data-test-value]').hasText('initialValue', 'Initial value is yielded correctly');
		assert.dom('[data-test-other-value]').hasText('initialOtherValue', 'Initial other value is yielded correctly');

		this.set('value', 'updatedValue');
		this.set('otherValue', 'updatedOtherValue');

		assert.dom('[data-test-value]').hasText('updatedValue', 'Updated value is yielded correctly');
		assert.dom('[data-test-other-value]').hasText('updatedOtherValue', 'Updated other value is yielded correctly');
	});
});
