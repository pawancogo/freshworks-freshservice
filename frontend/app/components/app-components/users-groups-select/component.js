/**
 * This component provides
 * Search and selecting multiple agents, groups, agent-groups and requester-groups
 * Based on the passed "modules" array, tabs will be created with respective options
 * For 'users' as passed parameters in modules, the options will merge 
 * agents/requester data.
 * 
 * This component should be able to use directly as well in addition to rendering through form-serve
 *
 * Usage: Provide a schema like below for DynamicFormFor field
 * {
    name: 'notify',
    label: 'fs.common.notify_field',
    inputType: 'render-component',
		modules: ['agents', 'agentGroups', 'requesters', 'users'],
		optionLabelPath: 'nameWithType',
		placeholder: 'fs.common.notify_field_search_text',
		required: true,
		editable: true,
		disabled: false,
		fieldClasses: 'active'
		labelClasses: 'hide'
		autocomplete: 'off',
    fieldOptions: {
      componentPath: 'app-components/users-groups-select',
    }
  }
	
	It can be used as a standalone component as well
	
	<AppComponents::UsersGroupsSelect
		@object = {{this}}
		@propertyName = "responders"
		@formScope = {{this.formScope}}
		@modules = {{this.tabModules}}
		@onOptionChange = {{this.onUpdateValue}}
		@filterOptions = {{this.filterOptions}}
		@optionLabelPath = "nameWithType"
		@placeholder = {{t "fs.tickets.oncall_details.add_responders_placeholder" }}
		@labelClasses = "hide"
	/>
 */
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';
import { task, timeout } from 'ember-concurrency';
import {
	GROUP_SEARCH_TERMS, AGENT_SEARCH_TERMS, SEARCH_DEBOUNCE, TABS
} from 'freshservice/constants/common/users-groups-select';

export default class UsersGroupsSelectComponent extends Component {
	@service agentsGroups;
	@service intl;
	@service currentUser;
	@service store;
	@service flashMessages;

	debounceTimer = 0;
	moduleConfig = [];
	entityConfig = [];

	@tracked object = this.args.object || this.args.model;
	@tracked initialOptions = [];

	constructor() {
		super(...arguments);
		['modules', 'label', 'fieldActions', 'disabled', 'required', 'optionLabelPath', 
		'labelClasses', 'placeholder', 'fieldClasses', 'showHint', 'hintMessage'].forEach(prop => {
			Object.defineProperty(this, prop, {
				get() {
					const value = this.getSchemaOrArgsValue(prop);
					if (prop === 'optionLabelPath' && !value) {
						return 'nameWithType';
					}
					return value;
				}
			});
		});

		assert(
			'Modules are required to fetch data and show tabs',
			isPresent(this.modules)
		);

		this.setModuleConfig();
		this.setInitialOptions();
	}
	
	/**
	 * This method will create a module config needed for creating tabs with options, 
	 * It will iterate through TABS, if there are dependent modules for a TAB, the dependent modules
	 * will be added in the entity config, while the actual object will be added in module config.
	 * This will ensure there is sync in the API calls and enity config. It will be easy for getting
	 * the options and filtering later
	 *
	 */
	setModuleConfig() {
		TABS.forEach(tab => {
			if(this.modules.includes(tab.id)) {
				this.addToConfig(this.moduleConfig, tab);
				if(tab.dependentModules) {
					tab.dependentModules.forEach(dependent => {
						const dependentTab = TABS.find(tab => dependent === tab.id);
						this.addToConfig(this.entityConfig, dependentTab);
					});
				} else {
					this.addToConfig(this.entityConfig, tab);
				}
			}
		});
	}
	
	addToConfig(configArray, tab) {
		configArray.push({
			...tab,
			groupName: this.intl.t(tab.labelKey)
		});
	}

	getSchemaOrArgsValue(key) {
		return this.args.schema?.[key] || this.args?.[key];
	}
	
	/**
	 * Search for agents, groups and requesters with the passed term
	 */
	@task(function* (term) {
		clearTimeout(this.debounceTimer);
		this.debounceTimer = yield timeout(SEARCH_DEBOUNCE);
		const response = yield Promise.allSettled(this.getPromiseList('search', [term]));
		return this.getTabsWithOptions(response);
	}).restartable() initiateSearch;

	/**
	 * Get data based on modules and create options with tabs
	 */
	async setInitialOptions() {
		const response = await Promise.allSettled(this.getPromiseList('options'));
		this.initialOptions = this.getTabsWithOptions(response);
	}

	/**************************************
	 * Fetch intial option methods
	 **************************************/

	//TODO: Find a way to use 1 instance of this.agentsGroups.taskInstance since its common for agents and groups
	getAgentsOptions() {
		return this.agentsGroups.taskInstance;
	}

	getAgentGroupsOptions() {
		return this.agentsGroups.taskInstance;
	}

	/**
	 * Fetch requester data
	 * @returns {Promise}
	 */
	getRequestersOptions() {
		let requesters = [];
		try {
			// Using empty query instead of findAll to avoid showing loaded requesters
			requesters = this.store.query('requester', {});
		} catch (e) {
			requesters = [];
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
		return requesters;
	}

	/**************************************
	 * Filtering methods
	 **************************************/
	
	/**
	 * Filter initial requesters
	 * @param {*} response 
	 * @returns {Array} 	
	 */
	filterRequesters(response = []) {
		return response.filter(
			(requester) =>
				(requester.active || !requester.deleted)
		);
	}

	/**
	 * Filter initial agents
	 * @returns {Array}
	 */
	filterAgents(response) {
		const res = response != undefined ? response : this.agentsGroups.agents;
		return res.filter((agent) => !agent.deleted);
	}

	/**
	 * Filter initial agent groups
	 * @returns {Array}
	 */
	filterAgentGroups(response) {
		const res = response != undefined ? response : this.agentsGroups.groups;
		return [
			...res
				.filter((group) => this.currentUser.groups.includes(+group.id))
				.sort((x, y) => x.name.localeCompare(y.name)),
			...res.filter((group) => !this.currentUser.groups.includes(+group.id)),
		];
	}

	/**************************************
	 * Search methods
	 **************************************/
	
	searchAgents(term) {
		return this.agentsGroups.searchAgent(term, AGENT_SEARCH_TERMS).filter(agent => !agent.deleted);
	}
	
	searchAgentGroups(term) {
		return this.agentsGroups.searchGroup(term, GROUP_SEARCH_TERMS);
	}
	
	searchRequesters(term) {
		const requesters = this.store.query('requester', {
			searchTerm: term,
			reqType: 'autoCompleteURL'
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
		return requesters;
	}

	/**
	 * Return list of promises
	 * @param {*} methodType 
	 * @param {*} methodArgs 
	 * @returns {Array}
	 */
	getPromiseList(methodType, methodArgs = []) {
		return this.entityConfig.reduce((promises, module) => {
			const methodName = module.methods[methodType];
			promises.push(this[methodName](...methodArgs));
			return promises;
		}, []);
	}
	
	/**
	 * 
	 * @param {*} promiseResponseData 
	 * @returns {Array}
	 */
	getTabsWithOptions(promiseResponseData) {
		const tabsMapWithOptions = this.entityConfig.reduce((acc, tab, index) => {
			acc[tab.id] = this.getOptionsByType(tab, promiseResponseData[index])
			return acc;
		}, {});
		
		const tabsWithMergedOptions = this.getModuleOptions(tabsMapWithOptions);
		return this.args.filterOptions ? this.args.filterOptions(tabsWithMergedOptions) : tabsWithMergedOptions;
	}
	
	/**
	 * 
	 * @param {*} moduleConfig 
	 * @param {*} promiseResponseData 
	 * @returns {Array}
	 */
	getOptionsByType(moduleConfig, promiseResponseData) {
		if(promiseResponseData.status === 'fulfilled') {
			return this[moduleConfig.methods.filter](promiseResponseData.value);
		}
		return [];
	}

	/**
	 * This will merge the tabs based on moduleConfig and return the final array of
	 * tabs with options data
	 * @param {*} tabsWithOptions 
	 * @returns {Array}
	 */
	getModuleOptions(tabsMapWithOptions) {
		return this.moduleConfig.map(module => {
			let options = tabsMapWithOptions[module.id];
			if(module.dependentModules) {
				options = module.dependentModules.reduce((acc, dependent) => {
					return acc.concat(tabsMapWithOptions[dependent]);
				}, []);
			}
			return {
				...module,
				options
			}
		});
	}

	@action
	onOptionChange(object, property, value) {
		if (this.args.onOptionChange) {
			this.args.onOptionChange(object, property, value);
		} else {
			set(object, property, value);
		}
	}

	@action
	onSearch(term) {
		return this.initiateSearch.perform(term);
	}
}
