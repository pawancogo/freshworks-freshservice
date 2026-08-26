import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class ModuleSolutionsTrashTrashTableTableCellsLocationCellComponent extends Component {
  @service solutions;
  
  get type() {
      return this.args.options?.config?.type ?? 'articles';
  }

  get locationText() {
    const row = this.args.row;
    if (!row) return '-';
    const category = row?.category_translations?.[this.solutions.currentLang]?.name || row.category_name || '';
    const folder = row.folder_name ?? '';
    let name = '';
    if(this.type === 'articles') {
      name = folder;
    } else if(this.type === 'folders') {
      name = category;
    }
    return name || '-';
  }
}
