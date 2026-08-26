import Component from '@glimmer/component';
import { getOwner } from '@ember/application';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';

import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { TYPE_TO_MODEL_NAME } from 'freshservice/constants/solutions/trash/common';

/**
 * Reusable restore confirmation modal for solutions trash (articles, folders, categories).
 * Performs the restore API call and refresh on confirm.
 *
 * @param {boolean} isOpen - whether the modal is visible
 * @param {string} type - 'articles' | 'folders' | 'categories'
 * @param {Object} item - article, folder, or category object with id
 * @param {number} totalFolders - required for folders/categories; used to show child count in modal banner
 * @param {number} totalArticles - required for folders/categories; used to show child count in modal banner
 * @param {Function} afterRestore - optional callback after successful restore (e.g. refresh list)
 * @param {Function} onClose - called when user closes modal (X or backdrop)
 */
export default class ModuleSolutionsTrashRestoreConfirmModalComponent extends Component {
  @service fetch;
  @service intl;
  @service flashMessages;

  get type() {
    return this.args.type ?? 'articles';
  }

  get restoreTitleKey() {
    const modelName = TYPE_TO_MODEL_NAME[this.type];
    return `fs.solutions.trash.restore.titles.${modelName}`;
  }

  get isArticleOrFolder() {
    return this.type === 'folders' || this.type === 'articles';
  }

  refreshCategoryList() {
    // After restore, refresh the categories list in the left sidebar. This runs for all types
    // (articles, folders, categories) since restoring an article can cascade and restore
    // its parent category if they were also in trash.
    return getOwner(this).lookup('route:solutions')?.refresh();
  }

  get folderRestoreMessage() {
    return this.buildRestoreInfoMessage('folder');
  }

  get categoryRestoreMessage() {
    return this.buildRestoreInfoMessage('category');
  }

  buildRestoreInfoMessage(type) {
    const { totalFolders = 0, totalArticles = 0, item } = this.args;
    const itemName = item?.name ?? '';

    const hasFolders = totalFolders > 0;
    const hasArticles = totalArticles > 0;

    let key = `fs.solutions.trash.restore.info_messages.${type}`;
    const params = { [type === 'folder' ? 'name' : 'item']: itemName };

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

  @(task(function* () {
    const id = this.args.item?.id;
    if (id == null) {
      this.args.onClose?.();
      return;
    }

    try {
      yield this.fetch.request(`solutions/${this.type}/${id}/restore`, {
        method: 'PUT'
      });
      this.flashMessages.success(this.intl.t(`fs.solutions.actions.restored.${this.type}`));
      yield this.refreshCategoryList();
      yield this.args.afterRestore?.();
      this.args.onClose?.();
    } catch(err) {
      this.args.onClose?.();
      const status = err?.status ?? err?.errors?.[0]?.status;
      if (Number(status) === HTTP_STATUS_CODES.Forbidden || err?.code === 'folder_access_denied') {
        this.flashMessages.danger(this.intl.t(`fs.solutions.trash.restore.unauthorised.${TYPE_TO_MODEL_NAME[this.type]}`));
      } else {
        this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      }
    }
  }).drop()) restore;
}
