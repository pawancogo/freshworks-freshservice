import { set } from '@ember/object';
import { module, test } from 'qunit';
import { render, click, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubRouter } from 'freshservice/tests/lib/stub-router';

module('Integration | Component | module-service-request/list/category-list/category-tree', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(async function() {
    stubRouter();
    this.server.loadFixtures('service-items');
    this.sinon = getSinonContext();
    this.router = this.owner.lookup('service:router');
    set(this, 'store', this.owner.lookup('service:store'));
    stubCurrentAccount({
        temp_features: ["itsm_category_hierarchy"],
    });
  });

  hooks.after(function() {
    this.owner.destroy('service:store');
  });

  test('should render category with hierarchy info', async function(assert) {
    const category = await this.store.createRecord('service-category', {
      id: 1,
      name: 'Test Category',
      hierarchy_info: { has_sub_category: true }
    });

    set(this, 'category', category);
    set(this, 'currentCategoryId', null);

    await render(hbs`
      <ModuleServiceRequest::List::CategoryList::CategoryTree
        @category={{this.category}}
        @fetchChildren={{this.fetchChildren}}
        @currentCategoryId={{this.currentCategoryId}}
      />
    `);

    assert.dom('[data-test-id="lnk-category-1"]').exists('Category link is rendered');
    assert.dom('.ficon-square-plus').exists('Expand icon is shown for category with children');
    assert.dom('[data-test-id="lnk-category-1"]').containsText('Test Category', 'Category name is displayed');
  });

  test('should render category without hierarchy info', async function(assert) {
    const category = await this.store.createRecord('service-category', {
      id: 2,
      name: 'No Children Category',
      hierarchy_info: { has_sub_category: false }
    });

    set(this, 'category', category);
    set(this, 'currentCategoryId', null);

    await render(hbs`
      <ModuleServiceRequest::List::CategoryList::CategoryTree
        @category={{this.category}}
        @fetchChildren={{this.fetchChildren}}
        @currentCategoryId={{this.currentCategoryId}}
      />
    `);

    assert.dom('.ficon-folder-open').exists('Folder icon is shown for category without children');
  });

  test('should render All Items category correctly', async function(assert) {
    const category = await this.store.createRecord('service-category', {
      id: null,
      name: 'All Items'
    });

    set(this, 'category', category);
    set(this, 'currentCategoryId', null);

    await render(hbs`
      <ModuleServiceRequest::List::CategoryList::CategoryTree
        @category={{this.category}}
        @fetchChildren={{this.fetchChildren}}
        @currentCategoryId={{this.currentCategoryId}}
      />
    `);

    assert.dom('.ficon-all-items').exists('All items icon is shown for root category');
  });

  test('should expand and collapse category when clicked', async function(assert) {
    const category = await this.store.createRecord('service-category', {
      id: 3,
      name: 'Expandable Category',
      hierarchy_info: { has_sub_category: true }
    });

    set(this, 'category', category);
    set(this, 'currentCategoryId', null);
    await render(hbs`
      <ModuleServiceRequest::List::CategoryList::CategoryTree
        @category={{this.category}}
        @fetchChildren={{this.fetchChildren}}
        @currentCategoryId={{this.currentCategoryId}}
      />
    `);
    // Initially collapsed
    assert.dom('.ficon-square-plus').exists('Category starts collapsed');
    assert.dom('.subcategory-list .category-node').doesNotExist('Subcategory list is not visible');
    // Click to expand
    await click('[data-test-id="lnk-category-3"]');
    await waitFor('.ficon-square-minus');
    assert.dom('.ficon-square-minus').exists('Category is now expanded');
    assert.dom('.subcategory-list .category-node').exists('Subcategory list is now visible');
    assert.dom('.subcategory-list').containsText('Child Category', 'Child categories are loaded');
    // Click to collapse
    await click('[data-test-id="lnk-category-3"]');
    
    await waitFor('.ficon-square-plus');
    assert.dom('.ficon-square-plus').exists('Category is collapsed again');
  });


  test('should show load more button when there are more pages', async function(assert) {
    const category = await this.store.createRecord('service-category', {
      id: 5,
      name: 'Paginated Category',
      hierarchy_info: { has_sub_category: true }
    });
    set(this, 'category', category);
    set(this, 'currentCategoryId', null);

    await render(hbs`
      <ModuleServiceRequest::List::CategoryList::CategoryTree
        @category={{this.category}}
        @fetchChildren={{this.fetchChildren}}
        @currentCategoryId={{this.currentCategoryId}}
      />
    `);
    await click('[data-test-id="lnk-category-5"]');
    await waitFor('.show-more-button');
    assert.dom('.show-more-button').exists('Load more button is shown');
    assert.dom('.subcategory-list .category-node').exists({ count: 1 }, 'Initially, there is 1 category-node inside subcategory-list');

    await click('.show-more-button');
    assert.dom('.subcategory-list .category-node').exists({ count: 2 }, 'After Show more click, there are 2 category-nodes inside subcategory-list');
  });

  test('should highlight active category', async function(assert) {
    const category = await this.store.createRecord('service-category', {
      id: 7,
      name: 'Active Category',
      hierarchy_info: { has_sub_category: false }
    });

    set(this, 'category', category);
    set(this, 'currentCategoryId', '7');

    await render(hbs`
      <ModuleServiceRequest::List::CategoryList::CategoryTree
        @category={{this.category}}
        @fetchChildren={{this.fetchChildren}}
        @currentCategoryId={{this.currentCategoryId}}
      />
    `);
    assert.dom('[data-test-id="lnk-category-7"]').hasClass('active', 'Active category has active class');
    assert.dom('[data-test-id="lnk-category-7"]').hasAttribute('data-current', 'true', 'Active category has data-current attribute');
  });
});
