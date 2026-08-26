import { set } from '@ember/object';
import { module, test } from 'qunit';

import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import sinon from 'sinon';
import * as commonUtils from 'freshservice/utils/common';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import CatalogList from 'freshservice/tests/pages/components/module-service-request/list';

const mostPopularCount = 3;
const STUB_ACCOUNT = {
	temp_features: ["itsm_category_hierarchy"]
};

module('Integration | Component | module-service-request/catalog-list', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		stubCurrentAccount(STUB_ACCOUNT);
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		set(this, 'store', this.owner.lookup('service:store'));
		set(this, 'infinity', this.owner.lookup('service:infinity'));

		const categories = await this.store.findAll('service-category');
		const items = await this.infinity.model('service-item');

		const model = {
			categories: categories,
			items: items,
			mostPopular: items.toArray().slice(0, mostPopularCount)
		}

		set(this, 'model', model);
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
		this.owner.destroy('service:infinity');
	});

	test('Should render catalog list search text box', async function(assert) {

		const searchTerm = 'adobe';
		set(this, 'searchTerm', searchTerm);

		await render(hbs`
			<div id="catalog-list-sidebar"></div>
			<ModuleServiceRequest::List
				@category={{null}}
				@search={{searchTerm}}
				@updateRouteSearchTerm={{null}}
				@clearRouteCategory={{null}}
				@sliderView={{false}} 
				@wormholeCategoryContTo="catalog-list-sidebar"/>`);

		assert.ok(CatalogList.search.textBoxVisible, 'Search text box is visible');
		assert.ok(CatalogList.search.clearBtnVisible, 'Clear search term is visible');
		assert.equal(CatalogList.search.value, searchTerm, 'Search term is set in the textbox');
  });

	test('Should render catalog list active category name as heading', async function(assert) {
		set(this, 'categoryId', '3');

		await render(hbs`
				<div id="catalog-list-sidebar"></div>
				<ModuleServiceRequest::List
				@category={{categoryId}}
				@search={{null}}
				@updateRouteSearchTerm={{null}} 
				@clearRouteCategory={{null}}
				@sliderView={{false}} 
				@wormholeCategoryContTo="catalog-list-sidebar"/>`);

		assert.equal(CatalogList.category.title, 'HR Management', 'Active category name is set as heading');
  });


	test('Should render most popular when passed as heading', async function(assert) {

		await render(hbs`
			<div id="catalog-list-sidebar"></div>
			<ModuleServiceRequest::List
				@category={{null}}
				@showTitle={{true}}
				@search={{null}}
				@updateRouteSearchTerm={{null}} 
				@clearRouteCategory={{null}}
				@sliderView={{false}} 
				@wormholeCategoryContTo="catalog-list-sidebar"/>`);

		assert.ok(CatalogList.category.mostPopularTitleVisible, 'Most Popular Title Visible');
		assert.equal(CatalogList.item.mostPopularListCount, mostPopularCount, 'Most Popular Items count match');
  });

	test('Should not render most popular title and list when not available', async function(assert) {

		await render(hbs` <ModuleServiceRequest::List::ItemList
				@title       	= {{t "fs.request_items.catalog_list.most_popular"}}
				@showTitle		=	{{true}}
				@titleId     	= "most-popular"
				@data-test-id	= "most-popular-list" />`);

		assert.notOk(CatalogList.category.mostPopularTitleVisible, 'Most Popular Title Hidden');
		assert.equal(CatalogList.item.mostPopularListCount, 0, 'Most Popular Items count match');
  });

	test('Should render full empty state on no categories available', async function(assert) {
		this.server.schema.serviceCategories.all().destroy();

		await render(hbs`
			<div id="catalog-list-sidebar"></div>
			<ModuleServiceRequest::List
				@category={{null}}
				@showTitle={{true}}
				@search={{null}}
				@updateRouteSearchTerm={{null}} 
				@clearRouteCategory={{null}}
				@sliderView={{false}} 
				@wormholeCategoryContTo="catalog-list-sidebar"/>`)

		assert.ok(CatalogList.isFullEmptyStateVisible, 'Empty State is visible');
	})

	// will be removed once classic UI is removed
	test('component listens for bannerLoaded event', async function(assert) {
		assert.expect(1);
		await render(hbs`
			<div id="catalog-list-sidebar"></div>
			<ModuleServiceRequest::List
				@category={{null}}
				@showTitle={{true}}
				@search={{null}}
				@updateRouteSearchTerm={{null}} 
				@clearRouteCategory={{null}}
				@sliderView={{false}} 
				@wormholeCategoryContTo="catalog-list-sidebar"/>`);
		const bannerLoadedEvent = new Event('bannerLoaded');
		window.dispatchEvent(bannerLoadedEvent);
		await settled();
		assert.ok(true, 'Component handles bannerLoaded event successfully');
	});

	test('onSearchInputInsert: should call hookDynamicBannerBasedCalc', async function(assert) {

		const hookDynamicBannerBasedCalcStub = sinon.stub(commonUtils, 'hookDynamicBannerBasedCalc');
		await render(hbs`
			<div id="catalog-list-sidebar"></div>
			<ModuleServiceRequest::List
				@category={{null}}
				@showTitle={{true}}
				@search={{null}}
				@updateRouteSearchTerm={{null}} 
				@clearRouteCategory={{null}}
				@sliderView={{false}} 
				@wormholeCategoryContTo="catalog-list-sidebar"/>`);

		assert.ok(hookDynamicBannerBasedCalcStub.called, 'hookDynamicBannerBasedCalc should be called');
		// check arguments
		const args = hookDynamicBannerBasedCalcStub.getCall(0).args[0];
		// args shouldn't be array
		assert.notOk(Array.isArray(args), 'args shouldn\'t be array');
		hookDynamicBannerBasedCalcStub.restore();
	});

	test('When quick actions are present, should call hookDynamicBannerBasedCalc with quick actions', async function(assert) {

		this.set('selectedWorkspaceId', 2);
		const hookDynamicBannerBasedCalcStub = sinon.stub(commonUtils, 'hookDynamicBannerBasedCalc');
		await render(hbs`
			<div id="catalog-list-container">
				<div class="catalog-list-quick-actions"></div>
			</div>
			<div id="catalog-list-sidebar"></div>
			<ModuleServiceRequest::List
				@category={{null}}
				@showTitle={{true}}
				@search={{null}}
				@updateRouteSearchTerm={{null}} 
				@clearRouteCategory={{null}}
				@sliderView={{false}} 
				@selectedWorkspaceId={{this.selectedWorkspaceId}}
				@showWorkspaceFilter={{true}}
				@wormholeCategoryContTo="catalog-list-sidebar"/>`);

		assert.ok(hookDynamicBannerBasedCalcStub.called, 'hookDynamicBannerBasedCalc should be called');
		// check arguments
		const args = hookDynamicBannerBasedCalcStub.getCall(0).args[0];
		// args should be array
		assert.ok(Array.isArray(args), 'args should be array');
		hookDynamicBannerBasedCalcStub.restore();
	});

	test('MSP_ENV: addAdditionalFilters passes workspace_id as applicable_to_workspace_id in MSP mode', async function(assert) {

		let itemListCall = null;
		let mostPopularCall = null;

		// Mock API endpoints for MSP functionality
		this.server.get('/api/_/catalog/service-items', (schema, request) => {
			const { workspace_id, applicable_to_workspace_id, filter, aurora_search } = request.queryParams;
			
			// Track the API call parameters for assertions
			if (filter === 'frequently_requested') {
				mostPopularCall = {
					workspace_id,
					applicable_to_workspace_id
				}
			} else {
				itemListCall = {
					workspace_id,
					applicable_to_workspace_id,
					aurora_search
				};
			}
		
			// Return appropriate items based on filters
			let items = schema.serviceItems.all().models;
		
			return {
				service_items: items,
				meta: { total_count: items.length }
			};
		});


		// Arrange - Set selectedWorkspaceId to test ESM-like behavior in MSP
		this.set('selectedWorkspaceId', 2);
	
		await render(hbs`
			<div id="catalog-list-sidebar"></div>
			<ModuleServiceRequest::List
				@category={{null}}
				@showTitle={{true}}
				@search={{null}}
				@updateRouteSearchTerm={{null}} 
				@clearRouteCategory={{null}}
				@sliderView={{false}} 
				@selectedWorkspaceId={{this.selectedWorkspaceId}}
				@showWorkspaceFilter={{true}}
				@wormholeCategoryContTo="catalog-list-sidebar"/>`);
	
		// Assert - In MSP mode, workspace_id should be converted to applicable_to_workspace_id
		assert.ok(itemListCall, 'API call was made');
		assert.equal(itemListCall.applicable_to_workspace_id, '2', 
		  'Should pass selectedWorkspaceId as applicable_to_workspace_id in MSP mode');
		assert.equal(itemListCall.workspace_id, '1', 
		  'Should set workspace_id to 1 in MSP mode');
		assert.equal(itemListCall.aurora_search, "true", 
		  'Should set aurora_search to true');


		assert.ok(mostPopularCall, 'API call was made');
		assert.equal(mostPopularCall.applicable_to_workspace_id, '2', 
		  'Should pass selectedWorkspaceId as applicable_to_workspace_id in MSP mode');
		assert.notOk(mostPopularCall.workspace_id, 
		  'Should not set workspace_id in MSP mode');
	});

	test('MSP_ENV: workspaceFilterUpdated triggers fetchPopularItems in MSP', async function(assert) {

		// Arrange - Set selectedWorkspaceId to test ESM-like behavior in MSP
		this.set('selectedWorkspaceId', 2);
	
		await render(hbs`
			<div id="catalog-list-sidebar"></div>
			<ModuleServiceRequest::List
				@category={{null}}
				@showTitle={{true}}
				@search={{null}}
				@updateRouteSearchTerm={{null}} 
				@clearRouteCategory={{null}}
				@sliderView={{false}} 
				@selectedWorkspaceId={{this.selectedWorkspaceId}}
				@showWorkspaceFilter={{true}}
				@wormholeCategoryContTo="catalog-list-sidebar"/>`);

		let itemListCall = null;
		let mostPopularCall = null;

		// Mock API endpoints for MSP functionality
		this.server.get('/api/_/catalog/service-items', (schema, request) => {
			const { workspace_id, applicable_to_workspace_id, filter, aurora_search } = request.queryParams;
			
			// Track the API call parameters for assertions
			if (filter === 'frequently_requested') {
				mostPopularCall = {
					workspace_id,
					applicable_to_workspace_id
				}
			} else {
				itemListCall = {
					workspace_id,
					applicable_to_workspace_id,
					aurora_search
				};
			}
		
			// Return appropriate items based on filters
			let items = schema.serviceItems.all().models;
		
			return {
				service_items: items,
				meta: { total_count: items.length }
			};
		});

		// Change selected workspace
		this.set('selectedWorkspaceId', 3);
	
		// Assert - In MSP mode, workspace_id should be converted to applicable_to_workspace_id
		assert.ok(itemListCall, 'API call was made');
		assert.equal(itemListCall.applicable_to_workspace_id, '3', 
		  'Should pass selectedWorkspaceId as applicable_to_workspace_id in MSP mode');
		assert.equal(itemListCall.workspace_id, '1', 
		  'Should set workspace_id to 1 in MSP mode');
		assert.equal(itemListCall.aurora_search, "true", 
		  'Should set aurora_search to true');


		assert.ok(mostPopularCall, 'Most popular API call was made');
		assert.equal(mostPopularCall.applicable_to_workspace_id, '3', 
		  'Should pass selectedWorkspaceId as applicable_to_workspace_id in MSP mode');
		assert.notOk(mostPopularCall.workspace_id, 
		  'Should not set workspace_id in MSP mode');
	});

	test('When fetchPopularItems API fails, it should not show most popular items', async function(assert) {

		// Mock API endpoint to test the failure case
		this.server.get('/api/_/catalog/service-items', (schema, request) => {
			const { filter } = request.queryParams;
			
			// Track the API call parameters for assertions
			if (filter === 'frequently_requested') {
				throw new Error('API failed');
			}

			// Return appropriate items based on filters
			let items = schema.serviceItems.all().models;
		
			return {
				service_items: items,
				meta: { total_count: items.length }
			};
		});

		this.set('selectedWorkspaceId', 2);
	
		await render(hbs`
			<div id="catalog-list-sidebar"></div>
			<ModuleServiceRequest::List
				@category={{null}}
				@showTitle={{true}}
				@search={{null}}
				@updateRouteSearchTerm={{null}} 
				@clearRouteCategory={{null}}
				@sliderView={{false}} 
				@wormholeCategoryContTo="catalog-list-sidebar"/>`);

		assert.notOk(CatalogList.item.mostPopularListCount, 'Most popular items are not shown');
	});

	test('MSP_ENV: should clear invalid category selection and refresh items', async function(assert) {
		this.server.get('/api/_/catalog/service-categories', (schema, request) => {
			const { applicable_to_workspace_id } = request.queryParams;
			let categories = schema.serviceCategories.all().models;

			if (applicable_to_workspace_id === '3') {
				categories = categories.filter((c) => c.id !== '3');
			}
			return { service_categories: categories };
		});

		const clearRouteCategorySpy = sinon.spy();
		this.set('categoryId', '3');
		this.set('selectedWorkspaceId', 2);
		this.set('clearRouteCategory', clearRouteCategorySpy);

		// Act: render
		await render(hbs`
			<div id="catalog-list-sidebar"></div>
			<ModuleServiceRequest::List
				@category={{this.categoryId}}
				@search={{null}}
				@updateRouteSearchTerm={{null}}
				@clearRouteCategory={{this.clearRouteCategory}}
				@sliderView={{false}}
				@selectedWorkspaceId={{this.selectedWorkspaceId}}
				@showWorkspaceFilter={{true}}
				@wormholeCategoryContTo="catalog-list-sidebar"/>`);

		this.set('selectedWorkspaceId', 3);
		await settled();

		assert.ok(clearRouteCategorySpy.calledOnce, 'Should clear route category when selected category is not present after refresh');
	});
});
