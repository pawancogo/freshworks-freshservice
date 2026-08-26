import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import SearchInSection from 'freshservice/Class/search-in-section';
import PAGE_SWITCHER_SECTIONS from 'freshservice/constants/portal-designer/pages';
import { COLORS_AND_FONTS, HOME_PAGE_DESIGNER } from 'freshservice/constants/portal-designer';

export default class PageSwitcherComponent extends Component {
  @service intl;
	@service router;
  @service ('portal-builder') builder;
	@service currentAccount;

	@tracked tempSelectedPage;
  @tracked askLeaveWithoutSaving = false;
  @tracked searchTerm = '';
	pageConstants = PAGE_SWITCHER_SECTIONS(this.intl, this.currentAccount);

  get modifiedPages(){
    return this.builder.currentModel.modifiedPages;
  }
  get filtered(){
    const search = new SearchInSection({collection: this.pageConstants.PAGE_SWITCHER_CONSTANTS, searchTerm: this.searchTerm})
    return search.filteredCollection();
  }

	get currentPageName(){
		return this.pageConstants.PATH_TRANSLATION_CONSTANTS[this.args.page];
	}
  @action focusSearchBox(){
    this.searchTerm = '';
    const searchElement = document.getElementById('search-pages');
    searchElement && searchElement.focus();
    this.scrollToSelected();
  }
  scrollToSelected(){
    const selectedPage = document.querySelector('.page.basic-dropdown-item.selected')
    if(!selectedPage) return;
    selectedPage.scrollIntoView({block: 'center'});
  }
	@action handleDropdownClick(dropdown, page){
		if(this.currentPageName === page.name) return dropdown.actions.close();
		this.tempSelectedPage = page
		if(this.builder.unsavedChanges){
			this.askLeaveWithoutSaving = !this.askLeaveWithoutSaving
		}
		else{
			this.switchPage();
			dropdown.actions.close();
		}
	}

	@action switchPage(){
		if(this.args.page===COLORS_AND_FONTS && this.tempSelectedPage.path===HOME_PAGE_DESIGNER ) this.builder.isUnloadFromSwitcher = true;
		this.askLeaveWithoutSaving = false;
		this.clearUnsavedChanges();
		this.router.transitionTo('portal-customise.designer', this.tempSelectedPage.path, { queryParams: this.router.currentRoute.queryParams });
	}
	@action updateSearchTerm(event){
    this.searchTerm = event.target.value;
	}

	@action clearSearch(e) {
		e.preventDefault();
		e.stopPropagation();
		this.searchTerm = "";
		// Also clear the input field value
		const searchInput = document.getElementById('search-pages');
		if (searchInput) {
			searchInput.value = '';
		}
	}

	clearUnsavedChanges(){
    this.builder.clearUnsavedChanges();
  }

  checkUnsavedChanges(){
    return this.builder.unsavedChanges;
  }
}
