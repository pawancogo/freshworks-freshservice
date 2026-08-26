import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import articles from 'freshservice/mirage/fixtures/articles';

module('Integration | Component | module-tickets/new/related-articles', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	async function renderComponent() {
		await render(
			hbs`<ModuleTickets::New::RelatedArticles
				@articles = {{this.solutionArticles}}
				@totalCount = {{this.totalEntries}}
				@renderEmptyState = {{this.emptySubject}}
				@searchTerm = {{this.searchName}}
			/>`
		);
	}

	hooks.beforeEach(async function () {
		this.setProperties({
			solutionArticles: articles,
			totalEntries: 7,
			searchName: '',
			emptySubject: true
		});
	});

	test('Should be able to show empty state and related articles ', async function (assert) {
		await renderComponent();

		assert.ok(document.querySelector('.new-page-related-articles [data-test-field-name="empty-state"]'), 'Empty State is visible');

		this.set('searchName', 'Test');
		this.set('emptySubject', false); // subject field is  filled

		assert.ok(document.querySelector('.new-page-related-articles [data-test-field-name="article-list"]'), 'Related Articles are visible');
	});

	test('Should be able to show all results link when total entry of article greater than 5', async function (assert) {
		await renderComponent();

		this.set('searchName', 'Test');
		this.set('emptySubject', false); // subject field is  filled

		assert.ok(document.querySelector('.new-page-related-articles [data-test-field-name="article-list"]'));
		assert.ok(document.querySelector('.new-page-related-articles [data-test-field-name="show-all-result-link"]'), 'Show All results link visible');
	});

	test('Should not be able to show all results link when total entry of article less than 5', async function (assert) {
		this.set('totalEntries', 4);

		await renderComponent();
		this.set('searchName', 'Test');
		this.set('emptySubject', false); // subject field is  filled

		assert.notOk(document.querySelector('.new-page-related-articles [data-test-field-name="show-all-result-link"]'), 'Show All results link not visible');
	});

	test('Should be able to show No article found state', async function (assert) {
		this.set('solutionArticles', []);

		await renderComponent();
		this.set('searchName', 'Test');
		this.set('emptySubject', false); // subject field is  filled

		assert.ok(document.querySelector('.new-page-related-articles [data-test-field-name="no-article"]'), 'No article found');
	});
});
