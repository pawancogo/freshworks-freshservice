import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Helper | substring', function(hooks) {
	setupRenderingTest(hooks);

	test('it correctly displays the substring in the template', async function(assert) {
		this.set('inputString', 'Hello, world!');
		this.set('startIndex', 0);
		this.set('endIndex', 5);

		await render(hbs`{{substring this.inputString this.startIndex this.endIndex}}`);

		assert.dom(this.element).hasText('Hello');
	});

	test('it returns the substring if start index is greater than end index as if the two arguments were swapped', async function(assert) {
		this.set('inputString', 'Hello, world!');
		this.set('startIndex', 5);
		this.set('endIndex', 1);

		await render(hbs`{{substring this.inputString this.startIndex this.endIndex}}`);

		assert.dom(this.element).hasText('ello');
	});

	test('it returns the full string if start and end indices are not provided', async function(assert) {
		this.set('inputString', 'Hello, world!');

		await render(hbs`{{substring this.inputString}}`);

		assert.dom(this.element).hasText('Hello, world!');
	});

	skip('it handles undefined or null inputs', async function(assert) {
		this.set('inputString', null);
		this.set('startIndex', 0);
		this.set('endIndex', 5);

		await render(hbs`{{substring this.inputString this.startIndex this.endIndex}}`);

		assert.dom(this.element).hasText('');

		this.set('inputString', undefined);

		await render(hbs`{{substring this.inputString this.startIndex this.endIndex}}`);

		assert.dom(this.element).hasText('');
	});
});
