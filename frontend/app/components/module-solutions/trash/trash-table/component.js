import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import translatePaths from 'freshservice/utils/translate-path-value';
import { TRASH_ARTICLE_TABLE_COLUMNS, TABLE_CONFIG as ARTICLE_TABLE_CONFIG } from 'freshservice/constants/solutions/trash/article-table';
import { TRASH_FOLDER_TABLE_COLUMNS, TABLE_CONFIG as FOLDER_TABLE_CONFIG } from 'freshservice/constants/solutions/trash/folder-table';
import { TRASH_CATEGORY_TABLE_COLUMNS, TABLE_CONFIG as CATEGORY_TABLE_CONFIG } from 'freshservice/constants/solutions/trash/category-table';

const COLUMNS_BY_TYPE = {
  articles: TRASH_ARTICLE_TABLE_COLUMNS,
  folders: TRASH_FOLDER_TABLE_COLUMNS,
  categories: TRASH_CATEGORY_TABLE_COLUMNS,
};

const TABLE_CONFIG_BY_TYPE = {
  articles: ARTICLE_TABLE_CONFIG,
  folders: FOLDER_TABLE_CONFIG,
  categories: CATEGORY_TABLE_CONFIG,
};

export default class ModuleSolutionsTrashTrashTableComponent extends Component {
  @service intl;
  @service fetch;
  @service flashMessages;
  @service currentUser;

  @tracked searchTerm = '';

  get type() {
    return this.args.type;
  }

  get columns() {
    const config = translatePaths(COLUMNS_BY_TYPE[this.type], this.intl);
    const tableConfig = TABLE_CONFIG_BY_TYPE[this.type];
    let columns = config.map((column) => ({
      ...column,
      width:
        tableConfig.TABLE_COLUMN_WIDTHS[column.name] ??
        tableConfig.DEFAULT_COLUMN_WIDTH,
    }));
    if (this.isActionsDisabled) {
      if (this.isArticlesTab) {
        columns = columns.filter(
          (col) => col.name !== 'isSelected' && col.name !== 'actions'
        );
      } else {
        columns = columns.filter((col) => col.name !== 'actions');
      }
    }
    return columns;
  }

  get rows() {
    const items = this.args.items ?? [];
    return A(items);
  }

  get page() {
    return Number(this.args.page) || 1;
  }

  get isArticlesTab() {
    return !!this.args.isArticlesTab;
  }

  get isActionsDisabled() {
    if (this.isArticlesTab) {
      return !this.currentUser.hasAbility('delete_solution');
    }
    return !this.currentUser.hasAbility('manage_solutions');
  }
}
