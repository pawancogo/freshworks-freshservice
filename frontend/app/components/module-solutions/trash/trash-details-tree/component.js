import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class ModuleSolutionsTrashTrashDetailsTreeComponent extends Component {
  @service intl;
  @service flashMessages;

  @tracked loadedNodes = [];
  @tracked parentLoadDone = false;
  @tracked parentLoadError = false;
  @tracked parentLoading = false;

  /** Nodes to display at this level (top-level from args or loaded children when parentFolderId is set). */
  get nodes() {
    if (this.args.parentFolderId != null) {
      return this.loadedNodes;
    }
    return this.args.nodes ?? [];
  }

  get expandedIds() {
    return this.args.expandedFolderIds ?? [];
  }

  get emptyIds() {
    return this.args.emptyFolderIds ?? [];
  }

  /** True only when node is a folder and its id is in emptyFolderIds. Avoids showing "(Empty)" on articles that share an id with an empty folder. */
  isFolderEmpty(node) {
    return node?.type === 'folder' && this.emptyIds.includes(node?.id);
  }

  /** Single keyed list for stable {{#each}}. */
  get displayNodesWithKey() {
    const ids = (this.expandedIds || []).join(',');
    return (this.nodes || []).map((node) => ({
      ...node,
      _eachKey: `${node?.id ?? ''}-exp-${ids}`,
    }));
  }

  get shouldRenderContent() {
    const parentFolderId = this.args.parentFolderId;
    return parentFolderId == null || (parentFolderId != null && this.parentLoadDone && !this.parentLoadError);
  }

  siblingIdsFor(node) {
    const list = this.nodes;
    if (!list || !Array.isArray(list)) return [];
    return list
      .filter((n) => n.type === 'folder')
      .map((n) => n.id)
      .filter((id) => id !== node.id);
  }

  @action
  maybeLoadParentChildren() {
    const id = this.args.parentFolderId;
    if (id == null || this.parentLoadDone || this.parentLoading) return;
    const onLoad = this.args.onLoadChildren;
    if (!onLoad) {
      this.parentLoadDone = true;
      return;
    }
    this.parentLoading = true;
    this.parentLoadError = false;
    onLoad(id)
      .then((n) => {
        const nodes = n ?? [];
        this.loadedNodes = nodes;
        this.parentLoadDone = true;
        if (nodes.length === 0) {
          this.args.onFolderEmpty?.(this.args.parentFolderId);
        }
      })
      .catch((err) => {
        this.parentLoadError = true;
        const status = err?.status ?? err?.errors?.[0]?.status;
        const message =
          err?.message ?? err?.errors?.[0]?.message ?? err?.errors?.[0]?.detail;
        if (status === 403 || message === 'folder_access_denied') {
          this.flashMessages.danger(this.intl.t('fs.errors.access_denied'));
        } else {
          this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        }
      })
      .finally(() => {
        this.parentLoading = false;
      });
  }

  @action
  onRowClick(node) {
    if (node?.type === 'file') {
      this.args.onFileClick?.(node);
      return;
    }
    if (node?.type === 'folder' && !this.isFolderEmpty(node)) {
      this.args.onToggleExpand?.(node.id, this.siblingIdsFor(node));
    }
  }
}
