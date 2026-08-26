/* eslint-disable no-console */
import Service, { inject as service } from '@ember/service';

import { set } from '@ember/object';
import { isPresent } from '@ember/utils';
import { tracked } from '@glimmer/tracking';

import { snakeCaseToCamelCase } from 'freshservice/utils/common';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

const SW_CACHE_NAME = 'FS-api-cache-1'; //configured in environment.js file for esw-cache-first addon. Need to be in sync with the addon code
const DataVersionHeader = 'X-Account-Data-Version';
const FilterFormRoutes = [
	'tickets.view.index', 'tickets.view.show', /* Tickets */
	'tickets.board.index', 'tickets.board.show', /* Kanban */
	'problems.view.index', 'problem.view.show', /* Problems */
	'changes.view.index', 'change.view.show', /* Changes */
	'releases.view.index', 'release.view.show' /* Releases */
];

//The keys are in sync with backend
const CachedModuleKeyToEndpointMap = {
	'AG' : 'agents_groups',
	'TF' : 'ticket_form_fields',
	'PF' : 'problem_form_fields',
	'CF' : 'change_form_fields',
	'RF' : 'release_form_fields'
};

//Used in module-fields service to avoid redundant API calls to BE(non esm accounts(inc single WS))
class ModuleFetchPendingTracker {
	@tracked agentGroupFetchPending = false;
	@tracked ticketFieldsFetchPending = false;
	@tracked problemFieldsFetchPending = false;
	@tracked changeFieldsFetchPending = false;
	@tracked releaseFieldsFetchPending = false;
}

export default class ReloadModelsService extends Service {
	@service store;
	@service router;
	@service currentUser;
	@service currentAccount;
	@service('tickets') ticketsService;
	@service('tasks') tasksService;//Unreliable code. FR to remove this code out of this file : https://freshworks.freshrelease.com/ws/FS/tasks/FS-128143
	@service('problems') problemsService;
	@service('changes') changesService;
	@service('releases') releasesService;
	@service('clients') clientsService;
	@service('module-fields') moduleFieldsService;
	@service('agents-groups') agentsGroupsService;
	@service('service-worker') serviceWorkerService;

	currentLocale = null;
	accountDataVersion = null;
	uniqueServiceId = 'reload-models';
	isMultiWsAccount = this.currentAccount.isMultiWorkspaceMode;

	@tracked moduleFetchTracker = new ModuleFetchPendingTracker();

	get locale() {
		return this.currentUser.language || this.currentAccount.language || 'en';
	}

	constructor() {
		super(...arguments);

		const _onMessageFromSW = this._onMessageFromSW.bind(this);

		this.serviceWorkerService.unsubscribeToSwOnMsg(this.uniqueServiceId);
		this.serviceWorkerService.subscribeToSwOnMsg(this.uniqueServiceId, _onMessageFromSW);
	}

	/**
	 * @public
	 *
	 * All API (both Store calls & Fetch calls) calls converge here. !!
	 */
	handleDataVersionChanges(headers) {
		headers = headers?.map || headers;

		// Response is from SW cache ? if so, skip checking for header value changes (+ will have stale account data version in certain scenario)
		if(headers['from-sw'] === 'true'){
			return;
		}

		let dataVersion = headers[DataVersionHeader] || headers[DataVersionHeader.toLowerCase()];

		if (dataVersion) {
			console.log(`🏷️ Account-Data-Version : ${dataVersion}`);
			this._checkForChanges(dataVersion);
		}
	}

	/** End of Public Methods **/

	/** 
	 * @private
	 * SW cache bursting relies on two attributes changes
	 *  - 'X-Account-Data-Version' response header
	 * 	- Locale
	 */
	async _checkForChanges(dataVersion) {
		const { currentDataVersion, actualDataVersion, hasDataVersionChanges } = this._checkForDataVersionChanges(dataVersion);
		const { currentLocale, actualLocale, hasLocaleChanges } = this._checkForLocaleChanges(this.locale);
		const hasChanges = hasDataVersionChanges || hasLocaleChanges;

		if (hasChanges) {
			hasDataVersionChanges && console.log(`🚨 Account-Data-Version change detected: ${currentDataVersion} --> ${actualDataVersion}`);
			hasLocaleChanges && console.log(`🚨 Locale change detected: ${currentLocale} --> ${actualLocale}`);

			let urlListToCacheReset = await this._getUrlListToCacheReset(hasLocaleChanges, currentDataVersion, actualDataVersion);

			if(urlListToCacheReset.length){
				this._triggerSWCacheResetAndRefill(urlListToCacheReset); //if there are cache that need to be reset
			}
		}
	}

	/** 
	 * @private
	 * Check if there is a change in any of the module's data
	**/
	_checkForDataVersionChanges(dataVersion) {
		const currentDataVersion = this.accountDataVersion || localStorage.getItem('account-data-version');
		const hasDiff = currentDataVersion !== dataVersion;

		// `isPresent()` check is added to handle the very first load case - where no LS value is present and
		// the incoming value should not trigger a redundant sw-flush and model-reload cycle.
		const hasDataVersionChanges = isPresent(currentDataVersion) && hasDiff;

		if(hasDiff) {
			this._persistValues('account-data-version', dataVersion); // Allow `LS.setItem()` conditionally and skip whenever possible
		}

		return { currentDataVersion, actualDataVersion: dataVersion, hasDataVersionChanges };
	}

	/** 
	 * @private
	 * Stores the new dataVersion || locale to 
	 * 1. localStorage 
	 * 2. local variable in this service to skip `LS.getItem()` calls
	**/
	_persistValues(type, value) {
		this[snakeCaseToCamelCase(type)] = value;// type = 'account-data-version' | 'current-locale';
		localStorage.setItem(type, value);
	}

	/** 
	 * @private
	 * Checks if there is a change in the user's language
	**/
	_checkForLocaleChanges(locale) {
		const currentLocale = this.currentLocale || localStorage.getItem('current-locale');
		const hasDiff = currentLocale !== this.locale;
		hasDiff && this._persistValues('current-locale', locale); // Allow `LS.setItem()` conditionally and skip whenever possible

		return { currentLocale, actualLocale: locale, hasLocaleChanges: hasDiff };
	}

	/** 
	 * @private
	 * 
	 * @param {boolean} hasLocaleChanges - Has changes in current user's locale(sent in bootstrap api call)
	 * @param {string} currentDataVersion - data version key persisted 
	 * @param {string} actualDataVersion - new data version key 
	 * @returns the final set of URLs for which SW cache needs to be reset
	 * 
	**/
	async _getUrlListToCacheReset(hasLocaleChanges = false, currentDataVersion, actualDataVersion ) { 

		if(!window.caches) return [];

		let FSSWCache = await window.caches.open(SW_CACHE_NAME);
		let cachedAPIRequests = await FSSWCache.keys();
		let cachedAPIURLs = cachedAPIRequests.map((req) => req.url) || [];

		let resetModuleArr = this._getModulesListToReset(hasLocaleChanges, currentDataVersion, actualDataVersion);

		this._handleAdditionalCleanUp(resetModuleArr);

		cachedAPIURLs = cachedAPIURLs.filter((url) => resetModuleArr.includes(url.split("/").pop()));//filtering out unnecessary urls

		if(cachedAPIURLs.length > 1){// => either fullReset or more than one module has changes (ex : [ag,tff,pff], [tff,pff])
			cachedAPIURLs = this._prioritisedUrlList(cachedAPIURLs);//rearrange using recently visited WS
		}

		return cachedAPIURLs;
	}

	/** 
	 * @private
	 * 
	 * @param {boolean} hasLocaleChanges - Has changes in current user's locale(sent in bootstrap api call)
	 * @param {string} currentDataVersion - data version key persisted 
	 * @param {string} actualDataVersion - new data version key 
	 * 
	 * Returns the necessary list of modules to cache reset
	**/
	_getModulesListToReset(hasLocaleChanges, currentDataVersion, actualDataVersion) {
		if(hasLocaleChanges) {
			return Object.values(CachedModuleKeyToEndpointMap);
		}

		let decodedCurrentDataVersion = this._getDecodedDataVersion(currentDataVersion);
		let decodedActualDataVersion = this._getDecodedDataVersion(actualDataVersion);
		let isVersionNumUpgraded = this._checkForVersionNumUpgrade(decodedCurrentDataVersion, decodedActualDataVersion);

		if(isVersionNumUpgraded) {
			return Object.values(CachedModuleKeyToEndpointMap);
		} else {
			
			let resetModuleArr = [];
			let currentDataVersionJSON = this._getParsedDataVersionJSON(decodedCurrentDataVersion);
			let actualDataVersionJSON = this._getParsedDataVersionJSON(decodedActualDataVersion);

			let key;
			for (key in CachedModuleKeyToEndpointMap) {
				if(currentDataVersionJSON[key] != actualDataVersionJSON[key] ) {
					resetModuleArr.push(CachedModuleKeyToEndpointMap[key]);
				}
			}
			return resetModuleArr;
		}

	}

	/** 
	 * @private
	 * 
	 * @param {string} dataVersion - data version persisted
	 * Returns the decoded(base64) data version
	 * 
	 * Example :
	 * I/P format: 'VjIveyJURiI6IjE2ODQ3MzExMDUuMjIxNzM3MSIsIkFHIjoiMTY4NDczMTEwNS4yNzEwODMiLCJQRiI6IjE2ODQ3MzExMDUuMDY2Mjk2NiJ9'
	 * O/P format: 'V2/{"TF":"1684731105.2217371","AG":"1684731105.271083","PF":"1684731105.0662966"}'
	**/
	_getDecodedDataVersion(dataVersion) {
		let decodedDataVersion = null;
		try {
			decodedDataVersion = window.atob(dataVersion);
		} catch(e) {
			console.log('Data version is not a valid encoded key. Failed to decode : ', dataVersion);//if there is no dataVersion in localstorage or older format exists in localstorage
		}

		return decodedDataVersion;
	}

	/** 
	 * @private
	 * 
	 * @param {string} decodedCurrentDataVersion - decoded data version key persisted
	 * @param {string} decodedActualDataVersion - decoded new data version key 
	 * Returns true if there is a change in the version number (to be used from BE in need of a full reset)
	 * 
	 * Example :
	 * I/P format: 'V2/{"TF":"1684731105.2217371","AG":"1684731105.271083","PF":"1684731105.0662966"}'
	 * I/P format: 'V3/{"TF":"1684731105.2217371","AG":"1684731105.271083","PF":"1684731105.0662966"}'
	**/
	_checkForVersionNumUpgrade(decodedCurrentDataVersion, decodedActualDataVersion) {
		let isVersionNumUpgraded = true;
		const getVersion = (versionString) => versionString.split('/')[0];

		try {
			isVersionNumUpgraded = getVersion(decodedCurrentDataVersion) != getVersion(decodedActualDataVersion);
		} catch(e) {
			//Falls in catch even when the localstorage data version was of older format(single data version key for any module change)
			console.log(`No version upgrade key present in the decoded key. decodedCurrentDataVersion:${decodedCurrentDataVersion} decodedActualDataVersion:${decodedActualDataVersion}`);
		}
		return isVersionNumUpgraded;
	}

	/**
	* @private
	* @param {string} decodedDataVersion - decoded data version
	* 
	* Returns the JSON object with module specific keys to their resp timestamp as values
	*
	* Example :
	* I/P format: 'V2/{"TF":"1684731105.2217371","AG":"1684731105.271083","PF":"1684731105.0662966"}'
	* O/P format: 	{
						"TF": 	"1684731105.2217371",
						"AG":	"1684731105.271083",
						"PF":	"1684731105.0662966"
					}
	**/
	_getParsedDataVersionJSON(decodedDataVersion) {
		let parsedDataVersionJSON = {};

		if(decodedDataVersion) {
			try {
				parsedDataVersionJSON = JSON.parse(decodedDataVersion.split('/')[1]);
			}
			catch {
				console.log('Unable to split and JSON parse the decoded data version : ', decodedDataVersion);
			}
		} 

		return parsedDataVersionJSON;
	}

	/**
	* @private
	* @param {Array} modulesToReset - list of API endpoints which are going to be cache reset
	*
	* Used for any additional clean up needed for the modules
	**/
	_handleAdditionalCleanUp(modulesToReset) {
		if(modulesToReset.includes('ticket_form_fields')) {
			//if any of the related module entities change. Whenever fields get updated, clear ticket headers cache
			this.ticketsService.clearTableHeaders();
			this.clientsService.clearTableHeaders();//Removing the client list headers if there is any change in dataversion related to ticket. But this will be changed later as it has to be specific to workspace fields - https://freshworks.freshrelease.com/ws/FS/tasks/FS-310942
			this.tasksService.clearTableHeaders();//Unreliable code. FR to remove this code out of this file : https://freshworks.freshrelease.com/ws/FS/tasks/FS-128143
		}
		if (modulesToReset.includes('problem_form_fields')) {
			this.problemsService.clearTableHeaders();
		}
		if (modulesToReset.includes('change_form_fields')) {
			this.changesService.clearTableHeaders();
		}
		if (modulesToReset.includes('release_form_fields')) {
			this.releasesService.clearTableHeaders();
		}
	}

	/**
	 * @private
	 * 
	 * @param {Array} cachedAPIURLs - list of URLs to be reordered based on priority
	 * @returns a prioritised array of URLs 
	 * 
 	 * FYI :
	 * 1. Agent group is given top priority followed by the recently visitied module(along with recently visited WS to it)
	 * 2. splice() can be used to remove elements, add elements, or replace elements in an array, depending on the arguments you pass.
		  arr.splice(toPosition, howManyElToRemovefromArr, whatElToMove) | whatElToMove -> arr.splice(fromWhichPosition, howManyEltoRemove)[0] -> gets n removes the ele to move from og array;
	 * 
	 */
	_prioritisedUrlList(cachedAPIURLs) {
		let recentlyVisitedModule = this.moduleFieldsService.recentlyVisitedSWCachedModule;
		let agUrlIndex = cachedAPIURLs.findIndex(url => url.split('/').pop() === 'agents_groups');
		let isAGPresentInArray = (agUrlIndex >= 0);

		if(isAGPresentInArray) {
			let agUrl = cachedAPIURLs.splice(agUrlIndex, 1)[0]; //mutates the og array and returns the url element

			this._insertAtPosition(cachedAPIURLs, 0, agUrl);
		}

		let toPosition = isAGPresentInArray ? 1 : 0;//position to which the recently visited module(with ws) should be rearranged to
		let recentModuleUrl;
		let positionOfPrioritisedUrl;
		
		if(this.isMultiWsAccount) {

			let recentWs = this._recentlyFetchedWSForModule(recentlyVisitedModule) || GLOBAL_WORKSPACE_DISPLAY_ID;
			recentModuleUrl = `${recentWs}/${recentlyVisitedModule}_form_fields`;
			positionOfPrioritisedUrl = cachedAPIURLs.findIndex(url => url.split('/').slice(-2).join('/') === recentModuleUrl); // "1/ticket_form_fields" === recentModuleUrl
		
		} else {

			recentModuleUrl = `${recentlyVisitedModule}_form_fields`;
			positionOfPrioritisedUrl = cachedAPIURLs.findIndex(url => url.split('/').pop() === recentModuleUrl); // "ticket_form_fields" === recentModuleUrl
		
		}

		let urlToReposition = cachedAPIURLs.splice(positionOfPrioritisedUrl, 1)[0]; //mutates the og array and returns the url element

		this._insertAtPosition(cachedAPIURLs, toPosition, urlToReposition);

		return cachedAPIURLs;
	} 

	/**
	 * 
	 * @param {Array} arr 
	 * @param {number} toPosition 
	 * @param {*} eleToInsert 
	 * 
	 * Inserts an element in to an array(mutates)
	 */
	_insertAtPosition(arr, toPosition, eleToInsert) {
		arr.splice(toPosition, 0, eleToInsert);
	}

	/**
	 * Triggers sync action (reset cache & refill) on the service worker
	**/
	_triggerSWCacheResetAndRefill(urlListToCacheReset = []) {
		console.log('Triggering a cache reset using SW service for the list : ', urlListToCacheReset);
		this.serviceWorkerService.postMessageToSW(
			'sync',
			this.uniqueServiceId,
			{
				urlListToCacheReset: urlListToCacheReset,
			}
		)
	}

	/**
	 * @private
	 * 
	 * Refreshing the data in ember store after SW clears and refills its cache 
	**/
	/*
	/*Switching of live reload of data since we can have different WS ids in basic & adv form at a single point,
	* and we will not know which is the last applied/changed filter.
	* 
	* Deciding to switch it off, since 
	* 1. changes in form-fields and agent groups is a rare scenario
	* 2. we have not received any bug reports for the existing bugs in this area
	* 3. we will still refresh the SW cache and hence there will not be any page load delay after data change
	* Todo : Remove the live reload altogether. Not handling it due to QA BW constraints right now.
	* :@preethi.sathiyanarayanan/@vignesh.kumar
	* todo : https://freshworks.freshrelease.com/ws/FS/tasks/FS-217531
	* todo : https://freshworks.freshrelease.com/ws/FS/tasks/FS-217782
	*/

	async _onMessageFromSW() {
		return;
	}

	/**
	 * @private
	 *
	 * 	Returns the recently visited WS for a module
	**/
	_recentlyFetchedWSForModule(module){
		const isFilterRoute = FilterFormRoutes.includes(this.router.currentRouteName);
	    const method = isFilterRoute ? 'mostRecentWSForFilter' : 'mostRecentWSForModule'; // when the route has filter form, use ws id from applied filter
	    
	    return this.moduleFieldsService[method][module];
	}
}
