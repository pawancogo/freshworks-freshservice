import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitUntil } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Modifier | page-splitter', function (hooks) {
	setupRenderingTest(hooks);

	async function renderComponent() {
		return render(hbs`
			<div {{page-splitter content=this.value}}>
				<div style="height:{{this.value}}">{{this.value}}</div>
			</div>
		`);
	}

	hooks.beforeEach(async function () {
		this.set('value', '5000px');
  });

	test('it renders', async function (assert) {
		await renderComponent();

		await waitUntil(() => document.querySelectorAll('.page-splitter')?.length === 4, {timeout: 2000});

		const pageLineElements = document.querySelectorAll('.page-splitter');

		assert.equal(pageLineElements.length, 4, 'Four page splitter lines got added for height of 5000px container');
	});

	test('Removes the lines after rendering if the content height got reduced', async function (assert) {
		await renderComponent();

		await await waitUntil(() => document.querySelectorAll('.page-splitter')?.length === 4, {timeout: 2000});

		const pageLineElements = document.querySelectorAll('.page-splitter');

		assert.equal(pageLineElements.length, 4, 'Four page splitter lines got added for height of 5000px container initially');

		this.set('value', '3000px');

		await await waitUntil(() => document.querySelectorAll('.page-splitter')?.length === 2, {timeout: 2000});

		const updatedPageLineElements = document.querySelectorAll('.page-splitter');

		assert.equal(updatedPageLineElements.length, 2, 'Two page splitter lines got removed as height reduced to 3000px container');

	});

	test('Adds the lines after rendering if the content height got increased', async function (assert) {
		await renderComponent();

		await await waitUntil(() => document.querySelectorAll('.page-splitter')?.length === 4, {timeout: 2000});

		const pageLineElements = document.querySelectorAll('.page-splitter');

		assert.equal(pageLineElements.length, 4, 'Four page splitter lines got added for height of 5000px container initially');

		this.set('value', '7000px');

		await await waitUntil(() => document.querySelectorAll('.page-splitter')?.length === 6, {timeout: 2000});

		const updatedPageLineElements = document.querySelectorAll('.page-splitter');

		assert.equal(updatedPageLineElements.length, 6, 'Two page splitter lines got removed as height reduced to 3000px container');

	});
});
