import Controller from '@ember/controller';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { later } from '@ember/runloop';

const VALID_TABS = ['articles', 'folders', 'categories'];
const VALID_SORT_BY = ['updated_at'];
const VALID_DIR = ['desc', 'asc'];

const DEFAULT_TAB = 'articles';
const DEFAULT_PAGE = 1;
const DEFAULT_SORT_BY = 'updated_at';
const DEFAULT_DIR = 'desc';

function toValidPage(value) {
  const n = Number(value);
  return Number.isNaN(n) || n < 1 ? DEFAULT_PAGE : n;
}

export default class SolutionsIndexTrashController extends Controller {
  queryParams = [
    { tab: { defaultValue: DEFAULT_TAB } },
    { page: { defaultValue: DEFAULT_PAGE } },
    { sort_by: { defaultValue: DEFAULT_SORT_BY } },
    { dir: { defaultValue: DEFAULT_DIR } },
  ];

  @tracked tab = DEFAULT_TAB;
  @tracked page = DEFAULT_PAGE;
  @tracked sort_by = DEFAULT_SORT_BY;
  @tracked dir = DEFAULT_DIR;

  tabOrder = VALID_TABS;

  normalizeQueryParams() {
    if (!VALID_TABS.includes(this.tab)) this.tab = DEFAULT_TAB;
    if (!VALID_SORT_BY.includes(this.sort_by)) this.sort_by = DEFAULT_SORT_BY;
    if (!VALID_DIR.includes(this.dir)) this.dir = DEFAULT_DIR;
    this.page = toValidPage(this.page);
  }

  resetQueryParams() {
    this.page = DEFAULT_PAGE;
    this.sort_by = DEFAULT_SORT_BY;
    this.dir = DEFAULT_DIR;
  }

  @action
  onTabChange(elementId) {
    later(this, () => {
      this.tab = elementId;
      this.resetQueryParams();
    }, 0);
  }

  @action
  onPageChange({ page }) {
    this.page = toValidPage(page);
  }

  @action
  onSort({ page, dir, sortBy }) {
    if (page !== undefined && page !== null) this.page = toValidPage(page);
    if (sortBy !== undefined && sortBy !== null) this.sort_by = sortBy;
    if (dir !== undefined && dir !== null) this.dir = dir;
  }
}
