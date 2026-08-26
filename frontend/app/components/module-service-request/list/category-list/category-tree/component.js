//Glimmer imports
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

// Ember imports
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

import { reads } from 'macro-decorators';

export default class CategoryTreeComponent extends Component {
  //services
  @service currentAccount;
  @service fetch;
  @service router;

  //tracked properties
  @tracked isCategoryLoading = false;
  @tracked isExpanded = false;
  @tracked showMore = false;
  @tracked page = 1;
  @tracked subCategories = [];

  @reads('args.currentCategoryId') currentCategoryId;
  @reads('args.category.id') categoryId;

  //getters
  get hasChildren() {
    return this.args.category?.hierarchy_info?.has_sub_category ?? false;
  }

  get isActive() {
    return this.currentCategoryId == this.categoryId;
  }

  get isCategoryHierarchyAllowed() {
    return this.currentAccount.hasTempFeature('itsm_category_hierarchy');
  }

  //actions
  @action
  async toggle(category) {
    this.router.transitionTo('catalog.request-items', {
      queryParams: { category: category.id }
    });
    this.isExpanded = !this.isExpanded;
    const isCategoryHasChildren = category.hierarchy_info?.has_sub_category;
    const isSubCategoriesNotLoaded = this.subCategories.length === 0;

    if (this.isExpanded && isCategoryHasChildren && isSubCategoriesNotLoaded) {
      this.isCategoryLoading = true;

      // If the category is expanded and has no subcategories loaded yet, fetch them
      const result = await this.fetchSubcategories(category.id);
      this.subCategories = result.items;
    }
  }

  @action
  async loadMore(category) {
    this.showMore = false;
    this.isCategoryLoading = true;

    const result = await this.fetchSubcategories(category.id);
    this.subCategories = [...this.subCategories, ...result.items];
  }

  @action
  async fetchSubcategories(categoryId) {
    const fetchChildrenURL = `catalog/service-categories/${categoryId}/children?page=${this.page}`;
    const result =  await this.fetch
      .request(fetchChildrenURL)
      .then((response) => {
        return {
          items: response.data || [],
          meta: response.meta
        };
      }).catch(() => {
        return {
          items: [],
          meta: {}
        };
      })
      .finally(() => {
        this.isCategoryLoading = false;
      });

    this.showMore = result.meta?.show_more || false;
    this.page = result.meta?.next_page;
    return result;
  }
}
