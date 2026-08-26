import { set } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import Category from 'freshservice/tests/pages/components/module-solutions/category';

import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

module('Integration | Component | module-solutions/category-list', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		stubCurrentUser(PLAY_GOD_USER);
		this.server.loadFixtures('categories');
		this.server.loadFixtures('folders');

		set(this, 'store', this.owner.lookup('service:store'));
	});

	test('Should render all categories and perform reorder', async function(assert) {
		const categories = await this.store.findAll('category');
		const orginalList = categories.map(category => category.name);

		set(this, 'categories', categories);

		await render(hbs`<ModuleSolutions::CategoryList @categories={{categories}} />`);

		const indexCategoryText = Category.reordering.list.objectAt(0).text;

		await Category.reordering.lib.sort(0, 3, false);

		assert.equal(Category.reordering.lib.items().count, categories.length);
		assert.notEqual(Category.reordering.list.objectAt(0).text, indexCategoryText);
		assert.equal(Category.reordering.list.objectAt(3).text, indexCategoryText);
		assert.notOk(Category.reordering.compareList(orginalList, Category.reordering.list.mapBy('text')));
	});

	test('MSP_ENV: should not allow to reorder categories in msp accounts', async function(assert) {
		stubCurrentAccount({
			msp: true,
			isSolutionFolderHierarchyAllowed: true
		});
		const categories = await this.store.findAll('category');

		set(this, 'categories', categories);

		await render(hbs`<ModuleSolutions::CategoryList @categories={{categories}} />`);

		assert.notOk(Category.reordering.list[0].dragHandle.isVisible, 'Should not allow to reorder categories');
	});
});
