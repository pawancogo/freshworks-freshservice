import Component from '@glimmer/component';
import { set, action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class FolderInputField extends Component {

  @tracked toggleFolderLocation = false;
  @service store;
  @service solutions;
  @service currentAccount;
  @tracked folderValue = null;
  model = this.args.model;

  constructor() {
    super(...arguments);
    if(this.currentAccount.isSolutionFolderHierarchyAllowed) {
      if(this.model.categoryId) {
        let category = this.store.peekRecord('category', this.args.model.categoryId);
        this.categoryName = category && [category.name];
      }

      if(!this.folderValue) {
        //To get the existing folder path
        if(!this.model.isNew || this.model.folderId) {
          this.existingFolderLocation();
        } else if(this.model.categoryId) {
          this.folderValue = this.categoryName;
        }
      }
    }
  }

  async existingFolderLocation() {
    let folderBreadCrumbs = await this.solutions.loadBreadCrumbs(this.model, this.queryParams);
    //Remove parent breadcrumb name eg: Knowledge base
    folderBreadCrumbs.shift();

    //Remove article name from folder path eg: KB Article
    if(folderBreadCrumbs[folderBreadCrumbs.length-1].title === this.model.title) {
      folderBreadCrumbs.pop();
    }
    this.folderValue = folderBreadCrumbs.map(folder => folder.title);
  }

	get categoryList() {
    let categories = this.store.peekAll('category');
    /** Restricting default category only for external article 
    since we are directly publishing the external article instead of showing publish button and asking for move folder **/
    if(this.args.isExternalArticle) {
      categories = categories.filter(category => !category.defaultCategory);
    }
    
		return categories;
	}

  @action
  showHideHierarchyForm(option, folderValue) {
    set(this, 'toggleFolderLocation', option);
    this.folderValue = folderValue?.map(val => val.title) || this.folderValue;
  }
}
