import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';

import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { TYPE_TO_MODEL_NAME } from 'freshservice/constants/solutions/trash/common';

const ENDPOINTS = {
  articles: 'solutions/articles',
  folders: 'solutions/folders',
  categories: 'solutions/categories',
};

/**
 * Reusable permanent delete confirmation modal for solutions trash (articles, folders, categories).
 * Requires the user to type "Delete" to confirm. Performs the permanent delete API call and refresh.
 *
 * @param {boolean} isOpen - whether the modal is visible
 * @param {string} type - 'articles' | 'folders' | 'categories'
 * @param {Object} item - article, folder, or category object with id
 * @param {number} totalFolders - required for folders/categories; used to show child count in modal banner
 * @param {number} totalArticles - required for folders/categories; used to show child count in modal banner
 * @param {Function} afterDelete - optional callback after successful delete (e.g. refresh list, transition)
 * @param {Function} onClose - called when user closes modal (X or backdrop)
 */
export default class ModuleSolutionsTrashDeleteConfirmModalComponent extends Component {
  @service fetch;
  @service intl;
  @service flashMessages;

  @tracked confirmText = '';

  get type() {
    return this.args.type ?? 'articles';
  }

  get deleteTitleKey() {
    const modelName = TYPE_TO_MODEL_NAME[this.type];
    return `fs.solutions.trash.delete.titles.${modelName}`;
  }

  get isFolderOrCategory() {
    return this.type === 'folders' || this.type === 'categories';
  }

  get confirmKeyword() {
    return this.intl.t("fs.solutions.trash.delete.keyword");
  }

  get warningMessage() {
    const { totalFolders = 0, totalArticles = 0, item } = this.args;
    const name = item?.name ?? '';

    const hasFolders = totalFolders > 0;
    const hasArticles = totalArticles > 0;

    let key = 'fs.solutions.trash.delete.warning_message';
    const params = { name };

    if (!hasFolders && !hasArticles) {
      key += '_empty';
    } else if (!hasArticles) {
      key += '_folders_only';
      params.folder_count = totalFolders;
    } else if (!hasFolders) {
      key += '_articles_only';
      params.articles_count = totalArticles;
    } else {
      params.folder_count = totalFolders;
      params.articles_count = totalArticles;
    }

    return this.intl.t(key, params);
  }

  get disableDeleteBtn() {
    return (
        this.confirmText.trim() !== this.confirmKeyword ||
        this.deletePermanently.isRunning
    );
  }

  @action
  resetState() {
    this.confirmText = '';
  }

  @action
  handleClose() {
    this.resetState();
    this.args.onClose?.();
  }

  @(task(function* () {
    const trimmed = (this.confirmText?.trim() ?? '');
    const keyword = this.confirmKeyword;
    if (trimmed !== keyword) {
      return;
    }
    const id = this.args.item?.id;
    const type = this.type;
    const base = ENDPOINTS[type];

    yield this.fetch.request(`${base}/${id}/delete_forever`, { method: 'DELETE' })
      .then(() => {
        this.flashMessages.success(this.intl.t(`fs.solutions.actions.permanently_deleted.${type}`));
        return this.args.afterDelete?.();
      })
      .then(() => {
        this.handleClose();
      })
      .catch((err) => {
        this.handleClose();
        const status = err?.status ?? err?.errors?.[0]?.status;
        if (Number(status) === HTTP_STATUS_CODES.Forbidden || err?.code === 'folder_access_denied') {
          this.flashMessages.danger(this.intl.t(`fs.solutions.trash.delete.unauthorised.${TYPE_TO_MODEL_NAME[this.type]}`));
        } else {
          this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        }
      });
  }).drop()) deletePermanently;
}
