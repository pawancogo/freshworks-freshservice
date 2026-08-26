import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { set, setProperties } from '@ember/object';
import { render, waitFor } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';

import Solutions from 'freshservice/tests/pages/components/module-solutions/common';

const MOCK_DATA = {
	placeholder: 'Search Articles',
	validSearch: 'Test Article',
	invalidSearch: 'Article Not Found'
};

module('Integration | Component | module-solutions/article-search', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		this.server.loadFixtures('articles');
		this.server.loadFixtures('categories');
		this.server.loadFixtures('folders');

		set(this, 'store', this.owner.lookup('service:store'));
	});

	test('Should render article search and perform various functionalities on the component', async function(assert) {
		const category = await this.store.findRecord('category', 2);

		setProperties(this, {
			model: { category },
			searchText: MOCK_DATA.placeholder,
			resetSearchTextFn: () => set(this, 'searchText', '')
		});

		await render(hbs`<ModuleSolutions::ArticleSearch @model={{model}} @searchText={{searchText}} @resetSearchTextFn={{action resetSearchTextFn}} />`);

		await Solutions.table.search.articles(MOCK_DATA.validSearch);
		await waitFor('.search-results');

		assert.ok(Solutions.table.search.resultsVisible);
		assert.equal(Solutions.table.search.resultsCount, 1);

		await Solutions.table.search.articles('');
		assert.notOk(Solutions.table.search.resultsVisible);

		await Solutions.table.search.articles(MOCK_DATA.validSearch);
		await Solutions.table.search.pressEscape();
		assert.notOk(Solutions.table.search.resultsVisible);

		await Solutions.table.search.articles(MOCK_DATA.validSearch);
		await Solutions.table.search.close();
		assert.notOk(Solutions.table.search.resultsVisible);

		await Solutions.table.search.articles(MOCK_DATA.invalidSearch);
		assert.equal(Solutions.table.search.noResults, 2);
	});
});
