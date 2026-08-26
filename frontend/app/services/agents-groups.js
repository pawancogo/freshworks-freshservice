import Service, { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task, waitForProperty } from 'ember-concurrency';
import { unescapeHtml, ARRAY_UTILS } from 'freshservice/utils/common';
import { computed } from '@ember/object';
import { filterAgentsByWorkspaceFuntion, excludeBusinessAgents } from 'freshservice/utils/workspace';
import { SYSTEM_USER } from 'freshservice/constants/app-constants';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

/**
 * Service: class AgentsGroupsService
 *
 * A common service that acts as a single layer to
 * fetch and retrieve all agents and groups data (unpaginated)
 *
 * NOTE:
 * The consumer of this service is not supposed to invoke the `fetchAgentsGroupsTask` task,
 * (since fetch is being handled in the constructor)
 * instead has to check the current state via `isRunning` getter,
 * before accessing the getters `agents` and `groups`
 */
export default class AgentsGroupsService extends Service {
	taskInstance = null;

	@service intl;
	@service store;
	@service fetch;
	@service currentAccount;
	@service('profile-avatar') avatarService;
	@service('request-header') requestHeaderService;
	@service('service-worker') serviceWorkerService;
	@service('pjax-service-worker-interceptor') pjaxSWInterceptor;

	@tracked _isSecFetchRunning = false; // secondary fetch, involving sw interceptor and callback flows, outside ec-task context
	@tracked agentsGroupsUpdated = false;

	rawAgentGroups = new Map();
	mappedAgentGroups = new Map();

	/**
	 * @description get all active agents
	 * @returns {Array} array of objects containing id and name of agent
	 */
	getMappedAllActiveAgents() {
		return this.agents.toArray().filterBy('deleted', false).map((agent) => ({ id: agent.id, value: agent.name }));
	}

	/**
	 * @description get all agents
	 * @returns {Array} array of objects containing id and name of agent
	 */
	getMappedAllAgents(getIdAsInteger = true) {
		if(getIdAsInteger) {
			return this.agents.map((agent) => ({ id: +agent.id, value: agent.name, deleted: agent.deleted, businessAgent: agent.businessAgent }));
		}
		return this.agents.map((agent) => ({ id: agent.id, value: agent.name, deleted: agent.deleted, businessAgent: agent.businessAgent }));
	}

	/**
	 * @description get all agents based on workspaceId
	 * @returns {Array} array of objects containing id and name of agent
	 */
	getMappedAllAgentsByWorkspace(workspaceId, includeDeleted, includeDisplayName, includeBusinessAgent, module, getIdAsInteger = false, isIntersection = false, optionValuePath = 'value') {
		let agents = [],
			agentObj,
			isArrayofIds = Array.isArray(workspaceId),
			hasWorkspace,
			validWorkspaceAgents = !isArrayofIds && filterAgentsByWorkspaceFuntion(this.agents, workspaceId, this.currentAccount, this.store, module);

		(validWorkspaceAgents || this.agents).forEach((agent) => {
			hasWorkspace = (isArrayofIds && agent.workspaceIds) ? ARRAY_UTILS[isIntersection ? 'intersection' : 'union'](agent.workspaceIds, workspaceId).length : false;

			if(hasWorkspace || agent.workspaceIds?.includes(workspaceId)){
				agentObj = { id: getIdAsInteger ? +agent.id : agent.id, [optionValuePath]: agent.name };
				if(includeDeleted){
					agentObj['deleted'] = agent.deleted;
				}
				if(includeDisplayName) {
					agentObj[optionValuePath] = agent.displayName;
				}
				if(includeBusinessAgent) {
					agentObj['businessAgent'] = agent.businessAgent;
				}
				agents.push(agentObj);
			}
		});
		return agents;
	}

	/**
	 *
	 * @description get all agent objects based on workspaceId
	 * @returns {Array} array of agent objects
	 */
	getAgentObjectsByWorkspace(workspaceId) {
		let isArrayofIds = Array.isArray(workspaceId);
		return this.agents.filter((agent) => {
			if(isArrayofIds) {
				return  !!(agent.workspaceIds && ARRAY_UTILS.union(workspaceId, agent.workspaceIds).length);
			} else {
				return agent.workspaceIds?.includes(workspaceId);
			}
		});
	}

	/**
	 * @description get agents by group
	 * @params {String} group id
	 * @returns {Array} array of objects containing id and name of agent
	 */
	@extendForMSP(EXTENSION_TYPE.PARENT)
	getMappedAgentsByGroup(groupId) {
		return this.mappedAgentGroups.get(groupId);
	}

	/**
	 * @description get all groups
	 * @returns {Array} array of objects containing id and name of group
	 */
	getMappedAllGroups(getIdAsInteger = true) {
		if(getIdAsInteger) {
			return this.groups.map(group => ({ id: +group.id, value: group.name }));
		}
		return this.groups.map(group => ({ id: group.id, value: group.name }));
	}

	/**
	 *
	 * @description get group objects by workspaceId
	 * @returns {Array} array of group objects
	 */
	getGroupObjectsByWorkspace(workspaceId) {
		let isArrayOfIds = Array.isArray(workspaceId);
		return this.groups.filter(
			(group) => isArrayOfIds
			? workspaceId.includes(group.workspaceId) : (group.workspaceId === workspaceId)
		);
	}

	/**
	 * @description get all groups based on workspaceId
	 * @returns {Array} array of objects containing id and name of group
	 */
	getMappedAllGroupsByWorkspace(workspaceId, optionValuePath = 'value') {
		let groups = [],
			isArrayofIds = Array.isArray(workspaceId);

		this.groups.forEach((group) => {
			if(isArrayofIds ? workspaceId.includes(group.workspaceId) : (group.workspaceId === workspaceId)){
				groups.push({ id: group.id, [optionValuePath]: group.name });
			}
		});
		return groups;
	}

	/**
	 * @description get agent models by group
	 * @params {String} group id
	 * @returns {Array} array of agent models
	 */
	getAgentsByGroup(groupId, restrictBusinessAgents = false) {
		let agents = this.rawAgentGroups.get(groupId);
		if (restrictBusinessAgents) {
			return excludeBusinessAgents(agents);
		}
		return agents;
	}

	getAgent(agentId) {
		if(agentId === 0) return SYSTEM_USER(this.intl)
		return agentId && this.store.peekRecord('agent', agentId);
	}

	getGroup(groupId) {
		return groupId && this.store.peekRecord('group', groupId);
	}

	/**
	 * @public
	 */
	get isRunning() {
		return this.fetchAgentsGroupsTask.isRunning;
	}

	@computed('fetchAgentsGroupsTask.lastPerformed.isFinished')
	get isFinished() {
		return this.fetchAgentsGroupsTask.lastPerformed.isFinished;
	}

	/**
	 * @public
	 */
	get agents() {
		return this.store.peekAll('agent');
	}

	/**
	 * @public
	 */
	get groups() {
		return this.store.peekAll('group');
	}

	constructor() {
		super(...arguments);
		this.taskInstance = this.fetchAgentsGroupsTask.perform();
	}

	/**
	 * @public
	 * Currently invoked additionally from `reloadModels` service
	 */
	onFetchAgentsGroupsSuccess() {
		this.groups.forEach(group => {
			// get & set agents from each group under different mappings for usage across apps
			group.name = unescapeHtml(group.name);
			let agents = group.agents.sortBy('name').filter((agent) => {
				if (agent.memberOf?.includes(+group.id)) return agent;
			});

			this.rawAgentGroups.set(group.id, agents);
			this.mappedAgentGroups.set(group.id, agents.map((agent) => ({ id: agent.id, value: agent.name, email: agent.email, isAgentDeleted: agent.deleted })));
		});
		this.agentsGroupsUpdated = true;
	}

	/**
	 *
	 * @param {string} term
	 * @param {Array} fields
	 * @returns {Array} array of agent objects
	 */
	filterAgents(term, fields, _agents, restrictBusinessAgents) {
		let defaultMaxIndex =  10e3;
		term = term.trim().toLowerCase();
		if (restrictBusinessAgents) {
			_agents = excludeBusinessAgents(_agents);
		}
		return (term && _agents.toArray().filter( (agent) => {
			let fieldIndex = fields.map( (field) => {
				let index = agent[field]?.toLowerCase().indexOf(term);
				return (index === -1 ? defaultMaxIndex : index);
			});
			return defaultMaxIndex !== Math.min(...fieldIndex);
		})) || _agents.toArray();
	}

	filterGroups(term, fields, _groups = []) {
		term = term.trim().toLowerCase();
		return (term && _groups.toArray().filter( (group) => {
			return fields.some((field) => {
				return group[field]?.toLowerCase().includes(term);
			})
		})) || _groups.toArray();
	}

	/**
	 * @public
	 */
	searchAgent(term='', fields=["name"], restrictBusinessAgents = false){
		return this.filterAgents(term, fields, this.agents, restrictBusinessAgents);
	}

	/**
	 * @public
	 */
	 searchGroup(term='', fields=['name']){
		return this.filterGroups(term, fields, this.groups);
	}

	/**
	 *
	 * @param {string} term
	 * @param {Array} fields
	 * @param {number} workspaceId
	 * @description get agent objects based on term, fields and workspace id
	 * @returns {Array} array of agent objects
	 */
	searchAgentByWorkspaceId(term='', fields=["name"], workspaceId, restrictBusinessAgents = false) {
		let agents = this.getAgentObjectsByWorkspace(workspaceId);
		return this.filterAgents(term, fields, agents, restrictBusinessAgents);
	}

	/**
	 * @private
	 *
	 * Should not be invoked from outside.
	 * Fetches all agents and all groups and dumps them in the datastore
	 */
	@task(function* () {
		let swReg = yield this.serviceWorkerService.currentSWRegistration;

		// Manual interventions needed because of PJAX !!
		// To handle sw boot-up delay on very first load times
		if (swReg?.active && this.pjaxSWInterceptor.canIntercept) {

			this._isSecFetchRunning = true;

			let callback = ({ agents, groups }) => {
				this._isSecFetchRunning = false;

				// Manual push is necessary to update the store, since store call was not involved
				this.store.pushPayload({ agents: agents });
				this.store.pushPayload({ groups: groups });

				this.onFetchAgentsGroupsSuccess({ agents, groups });
			};

			let options = { urlPath: 'bootstrap/agents_groups', headers: this.requestHeaderService.headers, callback: callback.bind(this) };
			this.pjaxSWInterceptor.addInterceptor.perform(options);

			// wait until the interception op is done !
			yield waitForProperty(this, '_isSecFetchRunning', false);
		} else {
			// incase SW is not active, we are clearing off the flags which was set in legacy to ember transition
			localStorage.removeItem('pjax-to-ember-with-sw-cache');
			localStorage.removeItem('pjax-to-ember-without-sw-cache');

			yield this.store.findRecord('bootstrap', this.currentAccount.id, { adapterOptions: { agentGroups: true }})
				.then(this.onFetchAgentsGroupsSuccess.bind(this))
				.catch(() => {
					/* eslint-disable no-console */
					console.error('Failed to fetch all agents & groups');
			});
		}
	}).drop()
	fetchAgentsGroupsTask;

	/**
	 * @public
	 * Retrieves the S3 bucket url of the given agent's profile avatar and updates the same
	 */
	@(task(function* (agentId) {
		if (this.isRunning) {
			yield this.taskInstance.then(() => true);
		}
		let agent = this.agents.findBy('id', agentId.toString());

		if (!agent) return '';

		if (!agent?.avatarUrl && (agent?.avatarUrl !== '')) {
			return yield this.avatarService.getAvatarUrl(agentId)
				.then((res) => {
					agent.avatarUrl = res?.image_url || "";
					return agent.avatarUrl;
				}).catch(() => {
					agent.avatarUrl = '';
					return '';
				 });
		} else {
			return agent?.avatarUrl;
		}
	}).enqueue())
	getAvatarUrl;

	@task(function* (agentIds) {
		if(agentIds.length <= 0) return;

		yield this.fetch.request(`users?id=${agentIds.join()}`)
		.then((response) => this.store.pushPayload(response))
		.catch(() => {
			/* eslint-disable no-console */
			console.error('Failed to fetch forgotten users');
		})
	}).drop()
	getForgottenUsers;
}
