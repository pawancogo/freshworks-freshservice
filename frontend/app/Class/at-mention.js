import keyStrokes from 'freshservice/constants/keyboard-code-enums';
import { difference } from 'freshservice/utils/set-utils';
import { appendQueryParamsToRelativeUrl } from 'freshservice/utils/url';
import { appendAutoCompleteQueryParams } from 'freshservice/utils/workspace';
import { getEnvValue } from 'freshservice/utils/common';

import { assert } from '@ember/debug';
import { debounce } from '@ember/runloop';
import config from 'freshservice/config/environment';

export const CONSTANTS = {
	DEBOUNCE_MS: getEnvValue({ prod: 350, test: 10 }),
	// This is done because trigger js is not triggering change event for 2 char in test env.
	MIN_CHAR: config.environment === 'test' ? 1 : 2,
	ALL_USER_SEARCH_ENDPOINT: '/search/autocomplete/requesters',
	AGENT_SEARCH_ENDPOINT: '/search/autocomplete/agents',
	ALL_USER_AND_GROUPS_SEARCH_ENDPOINT: '/search/autocomplete/users_and_agent_groups',
	MENTIOND_USER: {
		DOM_SELECTOR: 'a[data-at-mentioned-user-id][data-at-mentioned-user-email].at-mentioned-user',
		EMAIL_DATA_ATTRIBUTE: 'data-at-mentioned-user-email'
	},
	MENTIOND_GROUP: {
		DOM_SELECTOR: '[data-at-mentioned-group-id][data-at-mentioned-group-name].at-mentioned-group',
		GROUP_DATA_ATTRIBUTE: 'data-at-mentioned-group-id'
	}
};
export default class AtMention {
	isSearchOnlyAgent = false;
	isDataLoading = false;

	_DEFAULT_TRIBUTE_OPTIONS = {
		trigger: '@',
		allowSpaces: true,
		containerClass: 'at-mention-container',
		itemClass: 'at-mention-list-item',
		menuShowMinLength: CONSTANTS.MIN_CHAR,
		values: async (query, cb) => {
			debounce(this, this.fetchValues, query, cb, CONSTANTS.DEBOUNCE_MS);
		},

		lookup: (item = {}) => {
			const { details } = item;
			// details contains, name and email
			return details;
		},

		selectTemplate: (item) => {
			let { id, value, email, isGroup } = item?.original || {};
			if (!value) return '';
			if (isGroup) {
				return `<span
						class="at-mentioned-group fr-deletable"
						contenteditable="false"
						data-at-mentioned-group-id="${id}"
						data-at-mentioned-group-name="${value}"
					>
						@${value}
					</span>`;
			} else {
				return `<a
						class="at-mentioned-user fr-deletable"
						contenteditable="false"
						data-at-mentioned-user-id="${id}"
						data-at-mentioned-user-email="${email}"
						href="mailto:${email}"
					>
						@${value}
					</a>`;
			}
		},

		menuItemTemplate: (item) => {
			let { isGroup, addSeperator, agentCount = 0, value, email, id } = item.original;

			if (isGroup) {
				let className = ' ';
				if (addSeperator)
					className += 'at-mention-separator ';
				if (agentCount === 0)
					className += 'at-mention-item-disabled ';
				const memberCountText = this.intlService.t('fs.common.at_mention_members', { count: agentCount })

				return `
					<div
						class="at-mention-item at-mention-item-group-wrapper tooltip ${className}"
						data-tribute-menu-item-id="${id}"
						data-agent-count="${agentCount}"
						aria-disabled="${agentCount === 0}"
						>
						<div class="at-mention-item-group-icon">
							<!-- SVG is directly used, since using path in <img> for light and dark theme doesnt work in when deployed to stack -->
							<svg width="17" height="17" fill="none" viewBox="0 0 17 17"><path fill="${this?.getIsDarkTheme() ? '#dff0ff' : '#3B4854'}" fill-rule="evenodd" d="M4.197 5.316a3.13 3.13 0 105.786-2.391 3.13 3.13 0 00-5.786 2.39zM5.36 4.13a1.73 1.73 0 113.46 0 1.73 1.73 0 01-3.46 0zM1.71 17h5.53a.7.7 0 100-1.4H2.53l.73-4.38a1.69 1.69 0 011.67-1.41h4.4a.69.69 0 00.62-.73.7.7 0 00-.7-.66H4.93A3.08 3.08 0 001.88 11L1 16.18a.72.72 0 00.17.57.69.69 0 00.54.25zm11.41-6.31a2.13 2.13 0 112.13-2.13 2.12 2.12 0 01-2.13 2.13zm0-2.86a.73.73 0 100 1.46.73.73 0 000-1.46zM10 17h6.3a.69.69 0 00.53-.25.72.72 0 00.16-.57l-.51-3a2.1 2.1 0 00-2.08-1.76h-2.5a2.1 2.1 0 00-2.08 1.76l-.51 3a.72.72 0 00.16.57.69.69 0 00.53.25zm5.47-1.4h-4.69l.37-2.24a.71.71 0 01.7-.59h2.55a.71.71 0 01.7.59l.37 2.24z" clip-rule="evenodd"/></svg>
						</div>
						<div class="at-mention-item-group-description">
							<div class="at-name">${value}</div>
							<div class="at-email">${memberCountText}</div>
						</div>
					</div>
				`;
			} else {
				return `
					<div
						class="at-mention-item at-mention-item-user-wrapper tooltip"
						data-tribute-menu-item-id="${id}"
					>
						<div class="at-name">${value}</div>
						<div class="at-email">${email}</div>
					</div>
				`;
			}
		},

		noMatchTemplate: () => {
			return `<span data-test-id="at-mention-no-match">${this.intlService.t('fs.common.no_results_found')}</span>`;
		}
	}

	timeouts = {};

	agentToGroupMap = {};
	groupToAgentMap = {};

	constructor(obj) {
		assert('editor can not be null, this must be froala editor instance', obj.editor);
		assert('fetch service is not injected in context', obj.fetch);
		assert('intl service is not injected in context', obj.intl);
		assert('flashMessages service is not injected in context', obj.flashMessages);

		// forala-editor
		this.editor = obj.editor;

		// fetch service
		this.fetchService = obj.fetch;

		// intl service
		this.intlService =  obj.intl;

		// agentGroup service
		this.agentsGroupsService =  obj.agentsGroupsService;

		this.workspaceId =  obj.workspaceId;

		this.announcer =  obj.announcer;

		this.getIsDarkTheme =  obj.getIsDarkTheme;

		this.accountMode = obj.accountMode;

		// flashMessages service
		this.flashMessageService = obj.flashMessages;

		this.includeGroups = obj.includeGroups || false;

		// property, to check if search user only agent or all users
		this.isSearchOnlyAgent = obj.isSearchOnlyAgent || false;

		// callback method, when user has been at-mentioned
		this.onAtMentionAddedCallback = obj.onAtMentionAdded || function () { };

		// callback method, when group has been at-mentioned
		this.onGroupExpand = obj.onGroupExpand || function () { };

		// callback method, when at-mentioned user has been removed
		this.onAtMentionRemoved = obj.onAtMentionRemoved || function () { };

		// function called when user has been at-mentioned
		this.onAtMentionAdded = this.onAtMentionAdded.bind(this);

		this.getMappedAgentsByGroup = this.getMappedAgentsByGroup.bind(this);

		// function that is required to check if the user has added mails manually
		this.isAgentDuplicated = obj.isAgentDuplicated;

		this.onRemoveDone = this.onRemoveDone.bind(this);

		this.addGroupAgents = this.addGroupAgents.bind(this);

		// property used to track the atmentioned users in froala-editor
		this.cachedAtMentionedEmails = new Set();

		this.cachedAtMentionedGroups = new Set();

		// editor element, to attach the tribute container
		this.editorElement = this.editor.el;

		this.importTributeJs(obj.tributeOption);

		this.onEditorKeydownAtMention =  this.onEditorKeydownAtMention.bind(this);
	}

	async importTributeJs(tributeOptions = { }) {
		// dynamically import tributejs lib
		const { default: Tribute} =  await import('tributejs');
		// init tribute
		this.tributeInstance = new Tribute(Object.assign({}, this._DEFAULT_TRIBUTE_OPTIONS, tributeOptions));

		// attach tribute to editor
		this.tributeInstance.attach(this.editorElement);

		// attach events
		this.attachEvents();
	}

	setIsSearchOnlyAgent(isSearchOnlyAgent) {
		this.isSearchOnlyAgent = isSearchOnlyAgent;
	}

	/**
	 * onAtMentionAdded on addsing user or group will make a callback to the host component
	 * also will remove the group after a 1 second
	 * @param {*} event
	 * @returns
	 */
	onAtMentionAdded(event) {
		if (!event.detail.item) return;
		const selectedItem = event.detail.item.original;

		if (selectedItem.isGroup) {
			const agents = this.getMappedAgentsByGroup(selectedItem.id);
			const allAgentsAlreadyPresent = agents.every(agent => this.isAgentDuplicated(agent));
			if (!allAgentsAlreadyPresent) {
				this.onAtMentionAddedCallback(event);
				this.timeouts[selectedItem.id] = setTimeout(() => this.delayedGroupExpand(selectedItem, agents), getEnvValue({ prod: 1000, test: 100 }));
				this.cachedAtMentionedGroups.add(`${selectedItem.id}`);
			}
			this.setAgentGroupMapping(selectedItem.id, agents);
		} else {
			this.onAtMentionAddedCallback(event);
			this.cachedAtMentionedEmails.add(selectedItem.email);
		}
	}

	/**
	 *
	 * @param {*} groupId
	 * @param {*} agents
	 * - This sets the agent to group mapping when expanding a group
	 */
	setAgentGroupMapping(groupId, agents) {
		this.groupToAgentMap[`${groupId}`] = this.groupToAgentMap[`${groupId}`] || new Set();
		agents.forEach(agent => {
			this.agentToGroupMap[agent.email] = this.agentToGroupMap[agent.email] || new Set();
			this.agentToGroupMap[agent.email].add(`${groupId}`);
			this.groupToAgentMap[`${groupId}`].add(agent.email);
		})
	}

	/**
	 * addGroupAgents adds agents from the group, and makes callback for group expand
	 * @param {*} selectedGroupItem
	 */
	addGroupAgents(selectedGroupItem, agents) {
		const users = agents.reduce((acc, agent) => {
			acc.push({
				...agent,
				details: `${agent.value} <${agent.email}>`
			})
			return acc;
		}, []);
		this.onGroupExpand(users, selectedGroupItem.id);
	}

	/**
	 * delayedGroupExpand removes group and initiates adding agents of the group
	 *
	 * @param {[]} selectedGroupItem
	 */
	delayedGroupExpand(selectedGroupItem, agents) {
		this.onAtMentionRemoved({
			removeGroupList:  new Set([`${selectedGroupItem.id}`]),
			cachedAtMentionedEmails: this.cachedAtMentionedEmails,
			cachedAtMentionedGroups: this.cachedAtMentionedGroups,
		});
		this.addGroupAgents(selectedGroupItem, agents);
	}

	getMappedAgentsByGroup(groupId) {
		return (this.agentsGroupsService.getMappedAgentsByGroup(`${groupId}`) || [])
			.filter(i => !i.isAgentDeleted);
	}

	onItemClick(event) {
		let clickedElement = event.target.closest('.at-mention-item');
		if (clickedElement.classList.contains('at-mention-item-disabled')) {
			event.stopPropagation();
			event.preventDefault();
		}
	}

	announceKey() {
		// TODO: Announcer is not working in windows machine. need to fix this.
		const mentionItems = document.querySelector('.at-mention-list-item.highlight');
		const dataIndex = mentionItems?.getAttribute('data-index') || 0;
		const nameElement = mentionItems?.querySelector('.at-name').innerText;
		const emailElement = mentionItems?.querySelector('.at-email').innerText;
		this.announcer?.a(this.intlService.t('fs.common.at_mention_aria_label.menu_item_announcement', {
			name: nameElement,
			email: emailElement,
			index: 1 + Number(dataIndex),
			total: this.totalResponse
		}));
	}

	onEditorKeydownAtMention(event) {
		const elem = document.querySelector('.at-mention-list-item.highlight [data-agent-count="0"]');
		if (elem && event.key === 'Enter') {
			// disable when the agent count is 0 for a group
			event.stopPropagation();
			event.preventDefault();
		} else if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
			// Describe the option when use uses up and down arrow keys
			debounce(this, this.announceKey, getEnvValue({ prod: 300, test: 10 }));
		}
	}

	onDrowdownActive() {
		const menuContainer = document.querySelector('.at-mention-container');
		menuContainer?.addEventListener('mousedown', this.onItemClick, { passive: false, capture: true });
		this.editorElement?.addEventListener('keydown', this.onEditorKeydownAtMention, { passive: false, capture: true });
	}
	onDrowdownClosed() {
		document.querySelector('at-mention-container')?.removeEventListener('mousedown', this.onItemClick, { passive: false, capture: true });
		this.editorElement?.removeEventListener('keydown', this.onEditorKeydownAtMention, { passive: false, capture: true });
	}

	attachEvents() {
		this.onKeyDownHandlerBindedFn = this.onKeyDownHandler.bind(this);
		this.editor.events.on('keydown', this.onKeyDownHandlerBindedFn, true);
		this.editorElement.addEventListener('tribute-replaced', this.onAtMentionAdded);

		this.onDrowdownActive = this.onDrowdownActive.bind(this);
		this.onDrowdownClosed = this.onDrowdownClosed.bind(this);
		this.editorElement.addEventListener("tribute-active-true", this.onDrowdownActive);
		this.editorElement.addEventListener("tribute-active-false", this.onDrowdownClosed);


		this.editorContentChangeHandlerBindedFn = this.editorContentChangeHandler.bind(this);
		this.editorElement.addEventListener('keyup', this.editorContentChangeHandlerBindedFn);
	}

	detach() {
		Object.values(this.timeouts).forEach(t => clearTimeout(t));
		// detach tribute from editor
		this.tributeInstance && this.tributeInstance.detach(this.editorElement);
		// remove event listeners
		this.editor.events.$off('keydown', this.onKeyDownHandlerBindedFn, true);
		this.editorElement.removeEventListener('tribute-replaced', this.onAtMentionAdded);
		this.editorElement.removeEventListener('keyup', this.editorContentChangeHandlerBindedFn)
		this.editorElement.removeEventListener("tribute-active-true", this.onDrowdownActive);
		this.editorElement.removeEventListener("tribute-active-false", this.onDrowdownClosed);
	}

	editorContentChangeHandler() {
		debounce(this, this.onEditorContentChanges, this.onAtMentionRemoved, CONSTANTS.DEBOUNCE_MS)
	}

	onKeyDownHandler( event ) {
		let key = event.which || event.keyCode;
		if(this.tributeInstance.isActive && (key === keyStrokes.ENTER)) {
			return false;
		}
	}

	async fetchValues(query, cb) {
		try {
			let queryHash = { q: query };
			if (query?.length < CONSTANTS.MIN_CHAR) {
				// when removing characters in atmention it triggers with string length less than the min char
				cb([]);
				return;
			}

			// includeAgents is applicable only for MSP mode
			let searchURL = appendAutoCompleteQueryParams({
				basePath: CONSTANTS.ALL_USER_SEARCH_ENDPOINT,
				workspaceId: this.workspaceId,
				currentAccount: { mode: this.accountMode },
				includeAgents: true
			});

			// Append query parameters to the URL
			if (this.includeGroups) {
				searchURL = CONSTANTS.ALL_USER_AND_GROUPS_SEARCH_ENDPOINT;
				queryHash['agent_group'] = true;
				queryHash['ws_id'] = this.workspaceId;
				if (this.isSearchOnlyAgent) {
					queryHash['agent'] = true;
				} else {
					queryHash['requester'] = true;
				}
			} else if (this.isSearchOnlyAgent) {
				searchURL = CONSTANTS.AGENT_SEARCH_ENDPOINT;
				queryHash['include_basic_info'] = true;
			}
			
			let url = appendQueryParamsToRelativeUrl(searchURL, queryHash);
			let response = await this.fetchService.request(url, { method: 'GET' }, true);
			let { results, users, agent_groups } = await response.json();
			let values;
			if (this.includeGroups) {
				values = [
					...(users || []),
					...(agent_groups || [])
					.map(this.mapGroupDetails(this.getMappedAgentsByGroup))
					.sort(this.sortGroupsByAgentCount)
					.map(this.mapGroupSeparator(users))
				];
				cb(values);
			} else {
				values = results  || [];
				cb(values);
			}
			this.totalResponse = values.length;
			// TODO: Announcer is not working in windows machine. need to fix this.
			if (values.length === 0) {
				this.announcer?.a(`${this.intlService.t('fs.common.at_mention_aria_label.zero_live_menu', {
					query
				})}`);
			} else {
				const firstItem = values[0];
				this.announcer?.a(`${this.intlService.t('fs.common.at_mention_aria_label.live_menu', {
					count: values.length,
					query
				})}, ${this.intlService.t('fs.common.at_mention_aria_label.menu_item_announcement', {
					name: firstItem.value,
					email: firstItem.isGroup ? firstItem.agentCount : firstItem.email,
					index: 1,
					total: this.totalResponse
				})}`);
			}
		} catch (e) {
			console.error(e)
			cb([]); // set empty array in case error
			this.flashMessageService.danger(this.intlService.t('fs.errors.something_went_wrong'));
		} finally {
			this.updateTooltips();
		}
	}

	mapGroupDetails(getMappedAgentsByGroup) {
		return (group) =>  {
			const agents = (getMappedAgentsByGroup(group.id) || []);
			return {
				...group,
				value: group.name,
				details: group.name,
				agentCount: agents.length || 0,
				showLoader: true,
				isGroup: true,
			};
		}
	}

	// Closure for sorting groups by agentCount
	sortGroupsByAgentCount(group1, group2) {
		if (group1.agentCount === 0 && group2.agentCount !== 0) {
			return 1;
		}
		if (group2.agentCount === 0 && group1.agentCount !== 0) {
			return -1;
		}
		return 0;
	}

	// Closure for adding separator logic
	mapGroupSeparator(users) {
		let firstZeroAgent = 0; // Closure variable to track zero-agent groups

		return (group, index) => {
			if (group.agentCount === 0) {
					firstZeroAgent += 1;
			}

			return {
				...group,
				addSeperator: (index === 0 && users?.length > 0) || (firstZeroAgent === 1 && index > 0 && group.agentCount === 0),
			};
		};
	}

	updateTooltips() {
		const mentionItems = document.querySelectorAll('.at-mention-item');
		mentionItems.forEach(item => {
			const nameElement = item.querySelector('.at-name');
			const emailElement = item.querySelector('.at-email');

			const nameHasEllipsis = nameElement.offsetWidth < nameElement.scrollWidth;
			const emailHasEllipsis = emailElement.offsetWidth < emailElement.scrollWidth;

			if (nameHasEllipsis || emailHasEllipsis) {
				item.setAttribute('title', `${nameElement.textContent} (${emailElement.textContent})`);
			}
		});
	}

	onRemoveDone(agentGroupMaps) {
		this.groupToAgentMap = agentGroupMaps.groupToAgentMap;
		this.agentToGroupMap = agentGroupMaps.agentToGroupMap;
	}

	onEditorContentChanges(cb) {
		let atMentionedUsersElements = this.editor?.el?.querySelectorAll(CONSTANTS.MENTIOND_USER.DOM_SELECTOR);
		let currentAtMentionedEmailsFromEditorContent = new Set(
			Array.from(atMentionedUsersElements || [])
			.map((atMentionedUserEle) => atMentionedUserEle.getAttribute(CONSTANTS.MENTIOND_USER.EMAIL_DATA_ATTRIBUTE))
		);
		let removedTaggedUsers = difference(this.cachedAtMentionedEmails, currentAtMentionedEmailsFromEditorContent);

		// cache the current atmentioned users list
		this.cachedAtMentionedEmails = currentAtMentionedEmailsFromEditorContent;

		let atMentionedGroupsElements = this.editor?.el?.querySelectorAll(CONSTANTS.MENTIOND_GROUP.DOM_SELECTOR);
		let currentAtMentionedGroupsFromEditorContent = new Set(
			Array.from(atMentionedGroupsElements || [])
			.map((atMentionedGroupEle) => atMentionedGroupEle.getAttribute(CONSTANTS.MENTIOND_GROUP.GROUP_DATA_ATTRIBUTE))
		);
		let removedTaggedGroups = difference(this.cachedAtMentionedGroups, currentAtMentionedGroupsFromEditorContent);

		this.cachedAtMentionedGroups = currentAtMentionedGroupsFromEditorContent;

		if(removedTaggedUsers.size || removedTaggedGroups.size) {
			cb({
				removeEmailList: removedTaggedUsers,
				removeGroupList: removedTaggedGroups,
				groupToAgentMap: this.groupToAgentMap,
				agentToGroupMap: this.agentToGroupMap,
				cachedAtMentionedEmails: this.cachedAtMentionedEmails,
				cachedAtMentionedGroups: this.cachedAtMentionedGroups,
				onDone: this.onRemoveDone,
			});
			removedTaggedGroups.forEach(group => this.timeouts[group] && clearTimeout(this.timeouts[group]));
		}
	}
}
