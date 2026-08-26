import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

import {
  DEFAULT_TAB,
  RESPONSIVE_TAB_NAV_CONFIG,
  RESET_LIST_PAGE_URL_PARAMS,
  PRIVILEGES_TABS_MAP
} from 'freshservice/constants/clients/details';
import { MODULE_CONFIG } from 'freshservice/constants/clients/module-config';
import { getStickyTopOffset } from 'freshservice/utils/common';
export default class ModuleClientDetailsComponent extends Component {
  tabs;
  mkpPlaceholder = 'contact_sidebar';

  @reads('router.currentRoute.queryParams') queryParams;
  
  @tracked isModelLoaded = this.args.model.isLoaded;
  @tracked showSidebar;
  @tracked showEditModal = false;

  @tracked exportModalActive = false;
  @tracked exportModalType;
  @tracked showImportModal;
  @tracked importType;

  @service router;
  @service intl;
  @service('clients') clientsService;

  responsiveTabNavConfig = RESPONSIVE_TAB_NAV_CONFIG;
  moduleConfig = {
    module: MODULE_CONFIG.module,
  };

  get model() {
    return this.args.model;
  }

  get detailsPageTitle() {
    return this.model.name
  }

  get displayName() {
    return `#CLI-${this.model.id}`;
  }

  get stickyTop() {
    return getStickyTopOffset();
  }

  get breadcrumbs() {
	return  [
	  {
		title: this.intl.t("fs.modules.Clients"),
		testId: "client-details-tilte",
		linkToPjax: {
			transitionTo: {
				name: "clients.view.index"
			}
		}
	  },
	  {
		title: this.displayName,
		testId: "client-human-display-id"
	  }
	]
  }

  constructor() {
    super(...arguments);
    const privelegesTabsMap = PRIVILEGES_TABS_MAP(this.clientsService);
    this.tabs = DEFAULT_TAB.filter(tab => privelegesTabsMap[tab.name]);
  }

  @action
  toggleImportModal() {
    this.showImportModal = !this.showImportModal;
  }

  @action
  clickImport(type) {
    this.importType = type;
    this.toggleImportModal();
  }

  @action
  closeExportModal() {
    this.exportModalActive = false;
    this.exportModalType = null;
  }

  @action
  openExportModal(modalType) {
    this.exportModalActive = true;
    this.exportModalType = modalType;
  }

  @action
	toggleEditModal() {
		this.showEditModal = !this.showEditModal;
	}

  @action
  onTabSelect(oldTab, newTab) {
    if (oldTab !== newTab) {
			// when tab is changed or when the component destroys
			// reset the above queryparams from url.
			this.router.transitionTo({ queryParams: RESET_LIST_PAGE_URL_PARAMS });
		}
    this.toggleSidebar(false);
  }

  @action
  toggleSidebar(value) {
    this.showSidebar = value;
  }

  willDestroy() {
    super.willDestroy(...arguments);
  }
}
