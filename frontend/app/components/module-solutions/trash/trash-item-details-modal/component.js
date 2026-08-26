import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

const TRASH_FILTER = 'filter=trash';

export default class TrashItemDetailsModalComponent extends Component {
  @service fetch;
  @service flashMessages;
  @service intl;
  @service currentAccount;
  @service router;
  @service solutions;

  @tracked treeData = [];
  /** Set of folder ids that are expanded (top-level state so deep nesting survives parent collapse). */
  @tracked expandedFolderIds = [];
  /** Set of folder ids that are empty (loaded and have 0 children); shown collapsed with dew-folder and "(Empty)". */
  @tracked emptyFolderIds = [];
  @tracked totalFolders = 0;
  @tracked totalArticles = 0;
  @tracked initialLoadDone = false;
  @tracked isLoadingInitialData = true;
  @tracked treeLoadError = null;
  @tracked restoreModal = false;

  get isHierarchyAllowed() {
    return this.currentAccount.isSolutionFolderHierarchyAllowed;
  }

  /** Whether to show folder count in summary (category always; folder only when hierarchy enabled). */
  get showFolderCount() {
    return this.type === 'categories' || this.isHierarchyAllowed;
  }

  /** Cache of folderId -> children nodes to avoid re-fetching when parent is collapsed and expanded again. */
  _folderChildrenCache = new Map();

  /** Called by TrashDetailsTree when it needs to load children; use with fn in template. */
  @action
  loadFolderChildrenAction(folderId) {
    return this.loadFolderChildrenWithCache(folderId);
  }

  async loadFolderChildrenWithCache(folderId) {
    const key = String(folderId);
    const cached = this._folderChildrenCache.get(key);
    if (cached !== undefined) {
      return cached;
    }
    const nodes = this.isHierarchyAllowed
      ? await this.fetchEntities(folderId)
      : await this.fetchArticles(folderId);
    this._folderChildrenCache.set(key, nodes);
    return nodes;
  }

  get type() {
    return this.args.type ?? 'categories';
  }

  get rowData() {
    return this.args.rowData ?? {};
  }

  get name() {
    return this.rowData?.translations?.[this.solutions.currentLang]?.name || this.rowData?.name || '';
  }

  get metaUrl() {
    const id = this.rowData?.id;
    if (this.type === 'folders' && id != null) {
      const type = this.isHierarchyAllowed ? 'folders' : 'articles';
      return `solutions/${type}/meta?folder_id=${id}&${TRASH_FILTER}`;
    }
    if (this.type === 'categories' && id != null) {
      return `solutions/folders/meta?category_id=${id}&${TRASH_FILTER}`;
    }
    return null;
  }

  constructor(owner, args) {
    super(owner, args);
    this.loadMeta();
    this.loadInitialData();
  }

  async loadMeta() {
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
  }

  async loadInitialData() {
    const { type, rowData } = this;
    const id = rowData?.id;
    this.isLoadingInitialData = true;
    if (id == null) {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      this.initialLoadDone = true;
      this.isLoadingInitialData = false;
      return;
    }

    this.treeLoadError = null;
    try {
      if (type === 'categories') {
        this.treeData = await this.fetchFolders(id);
      } else if (type === 'folders') {
        this.treeData = this.isHierarchyAllowed
          ? await this.fetchEntities(id)
          : await this.fetchArticles(id);
      }
    } catch {
      this.treeData = [];
      this.treeLoadError =
        type === 'categories'
          ? this.intl.t('fs.solutions.trash.details.load_error_folders')
          : this.intl.t('fs.solutions.trash.details.load_error_articles');
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    }

    this.initialLoadDone = true;
    this.isLoadingInitialData = false;
  }

  folderToNode(folder) {
    const name = folder.translations?.[this.solutions.currentLang]?.name || folder.name || '';
    return {
      id: folder.id,
      name: name,
      type: 'folder',
    };
  }

  articleToNode(article) {
    return {
      id: article.id,
      name: article.title ?? article.name ?? '',
      type: 'file',
      url: article?.url ?? null,
    };
  }

  get languageFilter() {
    if (this.solutions.hasMultiLingual && !this.solutions.isDefaultLanguage) {
      return `&language=${this.solutions.currentLang}`
    }

    return '';
  }

  async fetchFolders(categoryId) {
    const url = `solutions/folders?category_id=${categoryId}&per_page=30&${TRASH_FILTER}`;
    return this.fetchWithCount(url, 'folders', 'more_folders_in_category', (f) => this.folderToNode(f));
  }

  async fetchArticles(folderId) {
    const url = `solutions/articles?folder_id=${folderId}&page=1&per_page=30&${TRASH_FILTER}${this.languageFilter}`;
    return this.fetchWithCount(url, 'articles', 'more_articles_in_folder', (a) => this.articleToNode(a));
  }

  entityToNode(entity) {
    if (entity?.type === 'folder') {
      return this.folderToNode(entity);
    }
    return {
      id: entity.id,
      name: entity.title ?? entity.name ?? '',
      type: 'file',
      url: entity?.url ?? null,
    };
  }

  moreItemsNode(count, messageKey) {
    return {
      type: "more-items-node",
      count,
      messageKey
    }
  }

  async fetchEntities(folderId) {
    const url = `solutions/entities?folder_id=${folderId}&page=1&per_page=30&${TRASH_FILTER}${this.languageFilter}`;
    return this.fetchWithCount(url, 'entity', 'more_items_in_folder', (e) => this.entityToNode(e));
  }

  async fetchWithCount(url, collectionKey, messagekey, mapFn) {
    const data = await this.fetch.request(url);

    const items = (data?.[collectionKey] ?? []).map(mapFn);
    const count = data?.meta?.count ?? 0;

    if (count > items.length) {
      items.push(this.moreItemsNode(count - items.length, messagekey));
    }

    return items;
  }

  /** Toggle folder expanded; when expanding, collapse siblings at same level. */
  @action
  toggleFolderExpanded(folderId, siblingFolderIds = []) {
    const ids = this.expandedFolderIds;
    const isCurrentlyExpanded = ids.some((e) => e === folderId);
    if (isCurrentlyExpanded) {
      this.expandedFolderIds = ids.filter((e) => e !== folderId);
    } else {
      const withoutSiblings = ids.filter((e) => !siblingFolderIds.some((s) => s === e));
      this.expandedFolderIds = [...withoutSiblings, folderId];
    }
  }

  /** Called when a folder loads with 0 children; show as empty (collapsed, dew-folder, "(Empty)", disabled). */
  @action
  onFolderEmpty(folderId) {
    this.emptyFolderIds = [...this.emptyFolderIds.filter((id) => id !== folderId), folderId];
    this.expandedFolderIds = this.expandedFolderIds.filter((id) => id !== folderId);
  }

  @action
  onFileClick(node) {
    if (node?.id != null) {
      const url = this.router.urlFor('solutions.articles.show', node.id);
      window.open(url, '_blank', 'noopener,noreferrer');
    }
  }

  @action
  openRestoreModal() {
    this.restoreModal = true;
  }

  @action
  closeRestoreModal() {
    this.restoreModal = false;
  }

  @action
  afterRestore() {
    this.closeRestoreModal();
    this.args.onRestore();
  }
}
