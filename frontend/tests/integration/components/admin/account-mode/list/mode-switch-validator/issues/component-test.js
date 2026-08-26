import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, findAll } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | Admin | Account Mode | Mode Switch Validator | Issues', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	test('it renders portal and category sections when review data is present', async function (assert) {
		assert.expect(6);

		this.set('issues', {
			portals_to_review: [
				{ id: 1, name: 'Portal A' },
				{ id: 2, name: 'Portal B' }
			],
			solution_categories_to_review: [
				{ id: 1, name: 'Category A' },
				{ id: 2, name: 'Category B' }
			]
		});

		await render(hbs`<Admin::AccountMode::List::ModeSwitchValidator::Issues @issues={{this.issues}} />`);

		const portalItems = findAll('[data-test-id="am-issues-portals-item"]').map((item) => item.textContent.trim());
		const categoryItems = findAll('[data-test-id="am-issues-categories-item"]').map((item) => item.textContent.trim());

		assert.dom('[data-test-id="am-issues-container"]').exists('Issues container should render');
		assert.dom('[data-test-id="am-issues-portals-section"]').exists('Portal section should render');
		assert.dom('[data-test-id="am-issues-categories-section"]').exists('Category section should render');
		assert.deepEqual(portalItems, ['Portal A', 'Portal B'], 'Portal names should render in order');
		assert.deepEqual(categoryItems, ['Category A', 'Category B'], 'Category names should render in order');
		assert.dom('[data-test-id="am-issues-portals-link"]').exists('Portals navigation link should render');
	});

	test('it hides portal section when portals_to_review is empty', async function (assert) {
		assert.expect(2);

		this.set('issues', {
			portals_to_review: [],
			solution_categories_to_review: [{ id: 1, name: 'Category A' }]
		});

		await render(hbs`<Admin::AccountMode::List::ModeSwitchValidator::Issues @issues={{this.issues}} />`);

		assert.dom('[data-test-id="am-issues-portals-section"]').doesNotExist('Portal section should not render');
		assert.dom('[data-test-id="am-issues-categories-section"]').exists('Category section should still render');
	});

	test('it hides categories section when solution_categories_to_review is empty', async function (assert) {
		assert.expect(2);

		this.set('issues', {
			portals_to_review: [{ id: 1, name: 'Portal A' }],
			solution_categories_to_review: []
		});

		await render(hbs`<Admin::AccountMode::List::ModeSwitchValidator::Issues @issues={{this.issues}} />`);

		assert.dom('[data-test-id="am-issues-portals-section"]').exists('Portal section should render');
		assert.dom('[data-test-id="am-issues-categories-section"]').doesNotExist('Category section should not render');
	});
});
