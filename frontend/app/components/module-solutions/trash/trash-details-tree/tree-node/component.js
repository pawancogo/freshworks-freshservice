import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class ModuleSolutionsTrashTrashDetailsTreeTreeNodeComponent extends Component {
  get node() {
    return this.args.node;
  }

  get expandedIds() {
    return this.args.expandedFolderIds ?? [];
  }

  get emptyIds() {
    return this.args.emptyFolderIds ?? [];
  }

  get isExternalArticle() {
    return this.node?.type === 'file' && this.node?.url != null;
  }

  get itemClasses() {
    const base = 'trash-details-tree-item';
    const expanded = this.isExpanded ? ' trash-details-tree-item-expanded' : '';
    const empty = this.isEmptyFolder ? ' trash-details-tree-item-empty' : '';
    const external = this.isExternalArticle ? ' trash-details-tree-item-external' : '';
    return `${base}${expanded}${empty}${external}`;
  }

  get headerClasses() {
    const base = 'accordion-header';
    const isFileStyle = this.isFile || this.isEmptyFolder;
    const fileClass = isFileStyle ? ' is-file' : '';
    const moreClass = this.isMoreItemsNode ? ' more-items-node' : '';
    return `${base}${fileClass}${moreClass}`;
  }

  get isExpanded() {
    return this.node?.id != null && this.expandedIds.includes(this.node.id);
  }

  get isEmptyFolder() {
    return this.node?.type === 'folder' && this.node?.id != null && this.emptyIds.includes(this.node.id);
  }

  get isFile() {
    return this.node?.type === 'file';
  }

  get isMoreItemsNode() {
    return this.node?.type === 'more-items-node';
  }

  get chevronIcon() {
    return this.isExpanded ? 'rounded-minus' : 'rounded-plus';
  }

  get showNestedTree() {
    return this.node?.type === 'folder' && !this.isEmptyFolder && this.isExpanded;
  }

  get dataTestId() {
    return this.isFile ? 'folder-tree-node-file' : 'folder-tree-node-folder';
  }

  @action
  handleRowClick() {
    if (this.isExternalArticle) {
      return;
    }
    this.args.onRowClick?.(this.node);
  }

  @action
  handleKeydown(event) {
    if (event.key === 'Enter' || event.key === ' ') {
      event.preventDefault();
      this.handleRowClick();
    }
  }
}
