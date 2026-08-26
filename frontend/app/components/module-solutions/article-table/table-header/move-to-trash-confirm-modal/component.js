import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';

/**
 * Modal for confirming move of a folder or category to trash.
 * Fetches folder/article counts from solutions/folders/meta when opened.
 * Owns destroyRecord and flash; invokes afterTrash on success (parent closes modal and transitions).
 *
 * @param {string} type - 'folder' | 'category'
 * @param {Object} model - folder or category Ember Data model to destroy
 * @param {Object} toggleModal - two-way binding for modal visibility
 * @param {Function} afterTrash - callback after successful move (e.g. close modal and transition)
 */
export default class ModuleSolutionsArticleTableTableHeaderMoveToTrashConfirmModalComponent extends Component {
  @service fetch;
  @service flashMessages;
  @service intl;

  @tracked totalFolders = 0;
  @tracked totalArticles = 0;

  get type() {
    return this.args.type;
  }

  get model() {
    return this.args.model;
  }

  get metaUrl() {
    const { type, model } = this;
    const id = model?.id;
    if (type === 'folder' && id != null) {
      return `solutions/folders/meta?folder_id=${id}`;
    }
    if (type === 'category' && id != null) {
      return `solutions/folders/meta?category_id=${id}`;
    }
    return null;
  }

  get titleKey() {
    return `fs.solutions.trash.move_to_trash.titles.${this.type}`;
  }

  get modalClass() {
    return `${this.type}-move-to-trash-confirm-modal`;
  }

  @(task(function* () {
    const url = this.metaUrl;
    if (!url) return;
    try {
      const data = yield this.fetch.request(url);
      const count = data?.count ?? {};
      this.totalFolders = count.folders ?? 0;
      this.totalArticles = count.articles ?? 0;
    } catch {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    }
  }).drop()) loadMeta;

  get warningMessage() {
    const folderCount = this.totalFolders;
    const articleCount = this.totalArticles;
    const name = this.model?.name ?? '';

    const hasFolders = folderCount > 0;
    const hasArticles = articleCount > 0;

    let key = 'fs.solutions.trash.move_to_trash.warning_message';
    const params = { name };

    if (!hasFolders && !hasArticles) {
      key += '_empty';
    } else if (!hasArticles) {
      key += '_folders_only';
      params.folder_count = folderCount;
    } else if (!hasFolders) {
      key += '_articles_only';
      params.articles_count = articleCount;
    } else {
      params.folder_count = folderCount;
      params.articles_count = articleCount;
    }

    return this.intl.t(key, params);
  }

  @(task(function* () {
    const model = this.args.model;
    const type = this.type;

    yield model.destroyRecord().then(() => {
      this.flashMessages.success(this.intl.t(`fs.solutions.actions.moved_to_trash.${type}`));
      this.args.afterTrash?.();
    }).catch(() => {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    });
  }).drop()) moveToTrash;
}
