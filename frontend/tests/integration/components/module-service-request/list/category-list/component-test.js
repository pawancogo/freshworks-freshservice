import { set } from '@ember/object';
import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import CatalogList from 'freshservice/tests/pages/components/module-service-request/list';


module('Integration | Component | module-service-request/catalog-list/category-list', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		this.server.loadFixtures('service-categories');
		set(this, 'store', this.owner.lookup('service:store'));
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});


	test('Should render All Items by default', async function(assert) {

		const categories = await this.store.findAll('service-category');
		let categoriesLength = categories.length
		set(this, 'categories', categories);

		await render(hbs`r
			<div id="catalog-list-sidebar"></div>
			<ModuleServiceRequest::List::CategoryList
				@categories  = {{categories}} 
				@wormholeCategoryContTo	=	"catalog-list-sidebar"
			/>`);

		assert.equal(CatalogList.category.count, (categoriesLength+1), 'All Items added');
		assert.equal(CatalogList.category.firstCategoryText, this.intl.t('fs.request_items.catalog_list.all_items'), 'All Items added');
  });


	test('Should set data-current for active links', async function(assert) {
		const categories = await this.store.findAll('service-category');

		const selectedCategory = categories.objectAtContent(5);

		set(this, 'categories', categories);
		set(this, 'currentCategoryId', selectedCategory.id);

		await render(hbs`r
			<div id="catalog-list-sidebar"></div>
			<ModuleServiceRequest::List::CategoryList
				@categories  = {{categories}} 
				@currentCategoryId = {{currentCategoryId}}
				@wormholeCategoryContTo	=	"catalog-list-sidebar"
			/>`);

		assert.equal(CatalogList.category.ariaCurrentCount, 1, 'Only one aria current should be available');
		assert.equal(CatalogList.category.ariaCurrentLinkText, selectedCategory.name , 'Aria current link match');
  });
});
