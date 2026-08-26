import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { get, set, action } from '@ember/object';
import { compare } from '@ember/utils';
import { run } from '@ember/runloop';
import { A } from '@ember/array';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

// constants
import { 
  MAX_RECENT_CANNED_RESPONSE,
  CANNED_RESPONSE_FOLDERS_PER_PAGE
} from 'freshservice/constants/tickets/bulk-actions';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { jsonStringify } from 'freshservice/utils/common';
import AllyUtils from 'freshservice/utils/ally-utils';

import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import allyUtils from 'freshservice/utils/ally-utils';

export default class ModuleTicketsCommonCannedResponseComponent extends Component {
  @service intl;
  @service store;
  @service fetch;
  @service announcer;
  @service flashMessages;
  @service currentAccount;
  @service currentUser;
  @service('tickets') ticketsService;

  @tracked cannedResponseData = [];
  @tracked editableCannedResponses = [];
  @tracked searchResults = [];
  @tracked localStoreCannedResponse = [];
  @tracked searchTerm;
  @tracked showFolder = true;
  model = { 
    @tracked 'cannedResponseFolder': {}
  };

  folders = [];
  reload = this.args?.reloadCannedResponse; // cache variable to reload cached response from backend or not

	isMspCannedResponseEnabled = this.currentAccount.msp && this.currentAccount.hasTempFeature('msp_canned_resp_ui_v2');
	
  constructor() {
    super(...arguments);
    this.updateCRLoad(this.intl.t('fs.canned_responses.ally_labels.loading'));
    this.searchTerm='';
    this.performSetup();
  }

  async performSetup() {
    await this.fetchCannedResponsesFolders.perform(); 
    this.fetchLocalStoreCannedResponses();
  }

  get isMultiWorkspaceMode(){
    return this.currentAccount.isMultiWorkspaceMode;
  }

  get selectedFolder(){
    if(this.isMultiWorkspaceMode){
      let folderId = this.model.cannedResponseFolder?.id;
      // find selected folder's workspace name
      let workspace = this.folders.find(group => (group.options.find(opt => opt.id === folderId)))?.groupName;

      // use workspace name in selected folder text
      if(workspace && !this.model.cannedResponseFolder.workspace){
        set(this.model.cannedResponseFolder, 'workspace', workspace);
      }
    }
    return this.model.cannedResponseFolder;
  }

  @extendForMSP(EXTENSION_TYPE.PARENT)
	get workspaceId() {
		const folderWorkspaceId = this.model.cannedResponseFolder?.workspaceId;
		return folderWorkspaceId || this.args.workspaceId || GLOBAL_WORKSPACE_DISPLAY_ID;
	}

	get canAddWorkspaceIdToQueryParams() {
		return this.isMultiWorkspaceMode && (this.isMspCannedResponseEnabled || this.workspaceId !== GLOBAL_WORKSPACE_DISPLAY_ID);
	}

  setDefaultCannedResponse(folder) {
    this.model.cannedResponseFolder = folder
    this.updateCannedResponses.perform(folder.id);
  }

  fetchLocalStoreCannedResponses() {

    // Logic: Recent canned response
    let recentCannedIds = JSON.parse(this.ticketsService.cannedResponseIds);

    if(recentCannedIds.length > 0 && recentCannedIds.length <= MAX_RECENT_CANNED_RESPONSE) {
      if(this.reload) {
				const queryParams = {
					recent_ids: recentCannedIds.toString()
				}
				if (this.canAddWorkspaceIdToQueryParams) {
					queryParams.workspace_id = this.workspaceId;
				}

        this.store.query('canned-response', queryParams)
					.then((response) => {
          this.localStoreCannedResponse = response;
          let cannedResponseItems = this.localStoreCannedResponse.map(response => +response.id);
          if(compare(recentCannedIds.sort(), cannedResponseItems.sort()) < 0) {
            this.ticketsService.cannedResponseIds = jsonStringify(cannedResponseItems);
          }
        });
        return; 
      }
      let cannedResponses = this.store.peekAll('canned-response');
      if(cannedResponses.length) {
        this.localStoreCannedResponse = cannedResponses.filter(item => recentCannedIds.includes(+item.id));
      }
    } else {
      this.ticketsService.cannedResponseIds = jsonStringify([]);
    }
  }

  updateCRLoad(content) {
    run.next(() => {
      AllyUtils.announceInLiveRegion('#live-region-cr-content', content);
    });
  }

  @(task(function* () {

    let folderResponse;

    if(this.reload) {
			const queryParams = {
				page: 1,
				per_page: CANNED_RESPONSE_FOLDERS_PER_PAGE,
			}

			if (this.canAddWorkspaceIdToQueryParams) {
				queryParams.workspace_id = this.workspaceId;
			}

			folderResponse = yield this.store.query('canned-response-folder', queryParams);
      this.args.toggleCannedResponseReload?.();
    } else {
      folderResponse = this.store.peekAll('canned-response-folder');
    }

    if(folderResponse.length === 0) {
      this.showFolder = false;
      this.args.toggleNewLink?.(false);
      return;
    }
    if(folderResponse.length < CANNED_RESPONSE_FOLDERS_PER_PAGE) {
      let value, name, workspaceName, wsFolderHash = {};
      // Logic to change name to include response count
      folderResponse.forEach((field) => {
        name = field.type === 'Custom' ? field.name : this.intl.t(`fs.canned_folders.${field.name}`);
        value = `${name} (${field.responsesCount})`;

				const fieldWorkspaceId = field.workspaceId || field.workspaceIds?.objectAt(0); // in future folder can belong to multiple workspaces, current implementation will have only one workspace
        if(this.isMultiWorkspaceMode){
          // Skip displaying folders from other workspace, based on applied filter
						if (this.args.workspaceId && +this.args.workspaceId !== GLOBAL_WORKSPACE_DISPLAY_ID && fieldWorkspaceId !== +this.args.workspaceId &&
							!(this.isMspCannedResponseEnabled && fieldWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) // show global workspace folders in msp mode
						) {
						return;
						}
          workspaceName = field.workspace?.name || field.workspaces?.objectAt(0).name;
          if(wsFolderHash[workspaceName] !== undefined){
            this.folders[wsFolderHash[workspaceName]].options.push({id: field.id, name: value, workspaceId: fieldWorkspaceId });
          }
          else {
            wsFolderHash[workspaceName] = this.folders.length || 0; // keep folder array reference to push options
            this.folders.push({
              order: fieldWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID ? 0 : 1,
              groupName: workspaceName,
              options: [{id: field.id, name: value, workspaceId: fieldWorkspaceId }]
            });
          }
        }
        else {
          this.folders.push({id: field.id, name: value});
        }
      });

      if(this.isMultiWorkspaceMode){
        if(this.folders.length){
          this.setDefaultCannedResponse(this.folders[0].options[0]);
        }
        else{ // show empty state when workspace specific folders are not present
          this.showFolder = false;
          this.args.toggleNewLink?.(false);
        }
      }
      else{
        this.setDefaultCannedResponse(this.folders[0]);
      }
      
      this.updateCRLoad(this.intl.t('fs.canned_responses.ally_labels.loaded'));
      return;
    }

    let firstFolder = folderResponse.firstObject;
    let defaultFolder = {
      id: firstFolder.id, 
      name: firstFolder.name, 
      responses_count: firstFolder.responsesCount
    };
    this.model['cannedResponseFolder'] = defaultFolder;
    this.updateCannedResponses.perform(defaultFolder.id);
    this.updateCRLoad(this.intl.t('fs.canned_responses.ally_labels.loaded'));
  }).restartable())
  fetchCannedResponsesFolders;

  @(task(function* () {

    let queryParams = `?search_string=${encodeURIComponent(this.searchTerm)}`;
    const wsid = this.args.workspaceId || GLOBAL_WORKSPACE_DISPLAY_ID;
		if (this.isMultiWorkspaceMode && (this.isMspCannedResponseEnabled || wsid !== GLOBAL_WORKSPACE_DISPLAY_ID)) {
      queryParams += `&workspace_id=${wsid}`;
    }
    const response = yield this.fetch
    .request(`${MODULE_CONFIG.API.canned_responses}/search${queryParams}`, {});

    this.searchResults = response.canned_responses;
    this.editableCannedResponses = response.meta.editable_ids;
    
    const translationPath = allyUtils.searchResultTranslationPath(this.searchResults.length);
    this.announcer.a(this.intl.t(translationPath, { count: this.searchResults.length }), { delay: 1000 });

  }).restartable()) 
  searchAction;

  @(task(function* (term) {

    if(term.length < 2) return [];

    let url = `${MODULE_CONFIG.API.canned_responses_folders}/autocomplete?q=${term}`;
		if (this.canAddWorkspaceIdToQueryParams) {
      url += `&workspace_id=${this.workspaceId}`;
    }
    const response = yield this.fetch.request(url, {});
    
    if(this.isMultiWorkspaceMode){
      let workspaceFolders = {}, groupedFolders = [], key;
      response.canned_response_folders.forEach(opt => { // collect folders by workspace id
        if(!workspaceFolders[opt.workspace_id]){
          workspaceFolders[opt.workspace_id] = [];
        }
        workspaceFolders[opt.workspace_id].push(opt)
      });
      
      for(key in workspaceFolders){ // convert to grouped options
        groupedFolders.push({ groupName: workspaceFolders[key][0].workspace_name,
                              options: workspaceFolders[key]
                            });
      }
      return groupedFolders;
    }
    else{
      return response.canned_response_folders;
    }
  }).restartable()) 
  searchFolders;

  @(task(function* (folderId) {

    const urlPrefix = MODULE_CONFIG.API.canned_responses_folders;
		let query = '?insert_to_ticket=true';
		if (this.canAddWorkspaceIdToQueryParams) {
			query += `&workspace_id=${this.workspaceId}`;
		}
    let response = yield this.fetch
    .request(`${urlPrefix}/${folderId}/canned_responses${query}`)
    .catch(() => {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      return;
    });

    if(response) {
      this.cannedResponseData = response.canned_responses;
      this.editableCannedResponses = response.meta.editable_ids;
    }

  }).drop())
  updateCannedResponses;

  @action
  onUpdateFolderDropDown(folder) {
    if(folder) {
      this.model['cannedResponseFolder'] = folder;
      this.updateCannedResponses.perform(folder.id);
    } else {
      this.cannedResponseData = null;
    }
  }

  @action
  onUpdateFolderAutocomplete(folder) {
    this.model['cannedResponseFolder'] = folder;
    this.updateCannedResponses.perform(folder.id);
  }

  @action
  triggerSearch() {
    this.searchAction.perform();
  }
}
