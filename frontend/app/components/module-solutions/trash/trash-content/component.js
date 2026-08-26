// components/module-solutions/trash/trash-content/component.js
import GlimmerComponent from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { PER_PAGE } from 'freshservice/constants/solutions/article-table';

const SEARCH_ENDPOINT = 'search/solutions.json';

const ENDPOINTS = {
  articles: 'solutions/articles',
  folders: 'solutions/folders',
  categories: 'solutions/categories',
};

const DATA_KEYS = {
  articles: 'articles',
  folders: 'folders',
  categories: 'categories',
};

const DEFAULT_PAGE = 1;
const DEFAULT_SORT_BY = 'updated_at';
const DEFAULT_DIR = 'desc';

/** Sentinel: row shown when search returns no results so the table (header + one row) stays visible */
const EMPTY_SEARCH_PLACEHOLDER_ROW = Object.freeze({
  canSelect: false,
});

export default class ModuleSolutionsTrashTrashContentComponent extends GlimmerComponent {
  @service fetch;
  @service intl;
  @service flashMessages;
  @service solutions;

  @tracked items = [];
  @tracked meta = { count: 0, page: 1, per_page: PER_PAGE };
  @tracked searchTerm = '';
  @tracked isSearchResultEmpty = false;
  @tracked hasInitiallyLoaded = false;
  @tracked searchPage;

  get type() {
    return this.args.type;
  }

  get endpoint() {
    if (this.isSearchMode) return SEARCH_ENDPOINT;
    return ENDPOINTS[this.type];
  }

  get dataKey() {
    return DATA_KEYS[this.type];
  }

  constructor(owner, args) {
    super(owner, args);
    this.fetchData.perform();
  }

  get isSearchMode() {
    return this.type === 'articles' && this.searchTerm.trim().length >= 2;
  }

  get isInitialDataLoading() {
    return !this.hasInitiallyLoaded && this.fetchData.isRunning;
  }

  get isDataLoading() {
    return this.hasInitiallyLoaded && this.fetchData.isRunning;
  }

  get effectivePage() {
    return this.isSearchMode ? this.searchPage : this.args.page;
  }

  buildFetchUrl() {
    const params = new URLSearchParams({ filter: 'trash' });
    let page = this.args.page;
    if (this.isSearchMode) {
      page = this.searchPage;
      params.set('term', this.searchTerm.trim());
    }
    params.set('per_page', String(PER_PAGE));
    if (page !== DEFAULT_PAGE) params.set('page', String(page));
    if (this.args.sortBy !== DEFAULT_SORT_BY || this.args.dir !== DEFAULT_DIR) {
      params.set('sort_by', this.args.sortBy);
      params.set('dir', this.args.dir);
    }
    if (this.type !== 'folders' && this.solutions.hasMultiLingual && !this.solutions.isDefaultLanguage) {
      params.set('language', this.solutions.currentLang);
    }
    return `${this.endpoint}?${params.toString()}`;
  }

  @(task(function* () {
    this._fetchAbortController?.abort();
    this._fetchAbortController = new AbortController();
    const signal = this._fetchAbortController.signal;

    const url = this.buildFetchUrl();
    yield this.fetch.request(url, { signal })
      .then((data) => {
        if (this.isSearchMode) {
          const results = data.results ?? [];
          this.items = results.length === 0 ? [{ ...EMPTY_SEARCH_PLACEHOLDER_ROW }] : results;
          this.isSearchResultEmpty = results.length === 0;
          this.meta = { count: data.total_entries || this.items.length, page: data.current_page, per_page: PER_PAGE };
        } else {
          this.isSearchResultEmpty = false;
          const key = this.dataKey;
          this.items = data[key] ?? [];
          this.meta = data.meta;
        }
      })
      .catch((error) => {
        if (error?.name === 'AbortError') return;
        this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      })
      .finally(() => {
        this.hasInitiallyLoaded = true;
      });
  }).restartable()) fetchData;

  @action
  onSearch({ searchTerm }) {
    this.searchTerm = searchTerm ?? '';
    this.searchPage = 1;
    this.fetchData.perform();
  }

  @action
  onPageChange(params) {
    if (this.isSearchMode) {
      this.searchPage = Number(params?.page) || 1;
    } else {
      this.args.onPageChange(params);
    }
    this.fetchData.perform();
  }

  @action
  onSort(params) {
    this.args.onSort(params);
    this.fetchData.perform();
  }

  @action
  refreshTrashView() {
    this.args.refreshTrashMeta?.();
    this.fetchData.perform();
  }

  @action
  refreshOnLanguageChange() {
    this.fetchData.perform();
  }
}
