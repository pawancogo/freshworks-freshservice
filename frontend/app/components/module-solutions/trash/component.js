import GlimmerComponent from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { htmlSafe } from '@ember/template';

const COUNT_PLACEHOLDER = '-';
export default class ModuleSolutionsTrashComponent extends GlimmerComponent {
  @service fetch;
  @service flashMessages;
  @service intl;
  @service solutions;

  @tracked articlesCount = COUNT_PLACEHOLDER;
  @tracked foldersCount = COUNT_PLACEHOLDER;
  @tracked categoriesCount = COUNT_PLACEHOLDER;

  get tab() {
    return this.args.tab;
  }

  constructor(owner, args) {
    super(owner, args);
    this.syncIndexFromTab();
    this.loadTrashMeta.perform();
  }

  syncIndexFromTab() {
    this.activeTabIndex = this.args.tabOrder.indexOf(this.tab);
  }

  buildMetaUrl() {
    const base = 'solutions/trash/meta';
    if (this.solutions.hasMultiLingual && !this.solutions.isDefaultLanguage) {
      return `${base}?language=${this.solutions.currentLang}`;
    }
    return base;
  }

  // Meta API
  @(task(function* () {
    const url = this.buildMetaUrl();
    yield this.fetch.request(url)
      .then((data) => {
        const count = data?.count || {};
        this.articlesCount = count.articles ?? COUNT_PLACEHOLDER;
        this.foldersCount = count.folders ?? COUNT_PLACEHOLDER;
        this.categoriesCount = count.categories ?? COUNT_PLACEHOLDER;
      })
      .catch(() => {
        this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      });
  }).drop()) loadTrashMeta;

  @action
  refreshTrashMeta() {
    this.loadTrashMeta.perform();
  }

  @action
  refreshOnLanguageChange() {
    this.loadTrashMeta.perform();
  }

  @action
  onTabChange(elementId) {
    this.args.onTabChange?.(elementId);
  }

  // HTML-safe tab titles
  get articlesTitle() {
    return this.generateTitle(this.intl.t('fs.common.articles'), this.articlesCount);
  }

  get foldersTitle() {
    return this.generateTitle(this.intl.t('fs.common.folders'), this.foldersCount);
  }

  get categoriesTitle() {
    return this.generateTitle(this.intl.t('fs.solutions.categories'), this.categoriesCount);
  }

  generateTitle(title, count) {
    const displayCount = count > 99 ? '99+' : count;
    return htmlSafe(
      title + `<span class='badge-count'>${displayCount}</span>`
    );
  }
}
