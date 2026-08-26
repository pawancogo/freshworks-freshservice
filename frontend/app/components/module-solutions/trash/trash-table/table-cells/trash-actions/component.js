import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

const TRASH_FILTER = 'filter=trash';

export default class ModuleSolutionsTrashArticleTableTableCellsTrashArticleActionsComponent extends Component {
  @service fetch;
  @service flashMessages;
  @service intl;
  @service currentAccount;

  @tracked deleteModal = false;
  @tracked restoreModal = false;

  @tracked totalFolders = 0;
  @tracked totalArticles = 0;

  get row() {
    return this.args.row;
  }

  get type() {
    return this.args.options?.config?.type ?? 'articles';
  }

  get isHierarchyAllowed() {
    return this.currentAccount.isSolutionFolderHierarchyAllowed;
  }

  get metaUrl() {
    const { type, row } = this;
    const id = row?.id;
    if (type === 'folders' && id != null) {
      const itemType = this.isHierarchyAllowed ? 'folders' : 'articles';
      return `solutions/${itemType}/meta?folder_id=${id}&${TRASH_FILTER}`;
    }
    if (type === 'categories' && id != null) {
      return `solutions/folders/meta?category_id=${id}&${TRASH_FILTER}`;
    }
    return null;
  }

  async loadMetaAndOpenModal(modalKey) {
    const url = this.metaUrl;
    let data = {};
    if (url) {
      try {
        data = await this.fetch.request(url);
      } catch {
        this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      }
    }

    const count = data?.count ?? {};
    this.totalFolders = count.folders ?? 0;
    this.totalArticles = count.articles ?? 0;

    this[modalKey === 'restore' ? 'restoreModal' : 'deleteModal'] = true;
  }

  @action
  openRestoreModal() {
    this.loadMetaAndOpenModal('restore');
  }

  @action
  openDeleteModal() {
    this.loadMetaAndOpenModal('delete');
  }
}
