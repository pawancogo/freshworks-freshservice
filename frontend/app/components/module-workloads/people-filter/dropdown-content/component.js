import Component from "@glimmer/component";
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task, timeout } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { PEOPLE_VIEW, PROJECTS_VIEW, FILTER_API_URLS, GROUPS_VIEW } from "freshservice/constants/workload";

const DEBOUNCE_TIMEOUT = 500;
const PROJECTS_SUGGEST = 'projects_suggest';
export default class ModuleWorkloadPeopleFilterDropdownContentComponent extends Component {
  @service intl;
  @service fetch;
  @service flashMessages;
  @service currentUser;
  @tracked loading = false;
  @tracked searchMessageText = this.intl.t("fs.form.dropdown.type_to_search");

  get filtersConfigs() {
    return [{
        id: 'groups-view',
        label: this.intl.t("fs.common.groups"),
        placeholder: this.intl.t("fs.common.select_groups"),
        subtitle: this.intl.t("fs.workload.people_filter.groups_view_label"),
        hasAccess: this.currentUser.hasAbility('manage_group_members_workload')
      },
      {
        id: 'projects-view',
        label: this.intl.t("fs.projects.title"),
        placeholder: this.intl.t("fs.common.search_projects"),
        subtitle: this.intl.t("fs.workload.people_filter.projects_view_label"),
        hasAccess: (this.currentUser.hasAbility('manage_project_members_workload') && !this.currentUser.isAssumedUser)
      },
      {
       id: 'people-view',
				label: this.intl.t("fs.workload.cell.filter_label.people", { count: 2 }),
        placeholder: this.intl.t("fs.common.search_people"),
        subtitle: '',
        hasAccess: true
      }]
  }

  get translations() {
    return this.filtersConfigs.find(config => config.id === this.args.currentActiveView)
  }

  get selectedChoicesList() {
    return this.args.selectedChoice.map(item => item.id);
  }

	/**
		* Updates search text for project and group dropdown
		* @param {}
		* @return {}
	*/
	_updateSearchMessageText() {
		const searchTextMapping = {
			[PEOPLE_VIEW]: "fs.workload.people_filter.empty_people_filter",
			[PROJECTS_VIEW]: "fs.workload.people_filter.empty_project_filter",
			[GROUPS_VIEW]: "fs.workload.people_filter.empty_groups_filter"
		};
		this.searchMessageText = this.intl.t(searchTextMapping[this.args.currentActiveView]);
	}

  /**
    * @param {}
    * @return {}
  */
  prefetchOptions() {
    this.loading = true;
    this.searchMessageText = "";
    this.searchTask.perform("");
  }
  /**
    * @param {}
    * @return {}
  */
  suggestMembers(query) {
    return this.fetch.request(`${FILTER_API_URLS[PEOPLE_VIEW]}?q=${query}`, { method: 'GET' }, true);
  }
  /**
    * @param {}
    * @return {}
  */
  suggestProjects(query) {
    return this.fetch.request(`${FILTER_API_URLS[PROJECTS_SUGGEST]}${query}`, { method: 'GET' }, false);
  }

	@task(function* (term) {
    let updatedList = [];
    yield timeout(DEBOUNCE_TIMEOUT);
    if (this.args.currentActiveView === PEOPLE_VIEW) {
      try {
        let userList = yield this.suggestMembers(term);
        userList = yield userList.json();
        updatedList = userList.users;
      } catch (error) {
        this.flashMessages.danger(this.intl.t('fs.workload.people_filter.members_error'), error);
      }
    }
    else if (this.args.currentActiveView === PROJECTS_VIEW) {
      try {
        let projectsList = yield this.suggestProjects(term);
        updatedList = projectsList.body.projects;
      } catch (error) {
        this.flashMessages.danger(this.intl.t('fs.workload.people_filter.projects_error'), error);
      }
    }
    this.args.setFilterOptions(updatedList, term);
    this.searchMessageText = this.intl.t("fs.form.dropdown.type_to_search");
    this._updateSearchMessageText();
    this.loading = false;
    return updatedList;
  }).restartable() searchTask;

  @action
  onKeyDown(dropdown, e) {
    // checks for (cmd || ctrl) + A click
    if ((e.metaKey || e.ctrlKey) && e.which === 65) {
      e.target.select();
    }
  }

  @action
  handleOpen() {
    if(!this.args.currentOptions.length){
      this.args.setFilterOptions(this.args.suggestOptions);
      this._updateSearchMessageText();
    }
    if ((this.args.currentActiveView === PEOPLE_VIEW || this.args.currentActiveView === PROJECTS_VIEW) && !this.args.suggestOptions.length) {
      this.prefetchOptions();
    }
  }

  @action
  handleClose(){
      this.args.setFilterOptions(this.args.suggestOptions);
  }

	@action
	updateMessageText() {
		if(this.args.currentActiveView === GROUPS_VIEW){
			this._updateSearchMessageText();
		}
	}

  @action
  filterOptions(option, searchTerm) {
    let searchResult = option.name.toLowerCase().indexOf(searchTerm.toLowerCase());
    if (searchResult === -1) {
      this._updateSearchMessageText();
    }
    return searchResult;
  }
}
