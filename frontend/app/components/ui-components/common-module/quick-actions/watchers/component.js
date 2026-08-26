import Component from '@glimmer/component';

import { A } from '@ember/array';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { tracked } from '@glimmer/tracking';
import { pluralize } from 'ember-inflector';
import { getOwner } from '@ember/application';
import { inject as service } from '@ember/service';
import { next } from '@ember/runloop';

import { SHORTCUT_SERVICE_MAPPING } from 'freshservice/constants/module-details';

export default class UiComponentsCommonModuleQuickActionsWatchersComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service announcer;
	@service currentUser;
	@service agentsGroups;
	@service flashMessages;

	moduleService = null;

	@tracked watchers = [];
	@tracked watcherUserIds = [];
	@tracked newWatcherUserId;
	@tracked isOpen = false;

	@reads('args.module') module;

	constructor() {
		super(...arguments);
		this.loadWatchers.perform();

		this.moduleService = getOwner(this).lookup(`service:keyboard-shortcuts.${SHORTCUT_SERVICE_MAPPING[this.module]}-details`);
		if(this.moduleService) {
			this.moduleService.context = this.shortcutCallbacks;
		}
	}

	get watcherBtnLabel() {
		const watcherHeader = this.intl.t('fs.common.modules.quick_actions.watchers.header');
		const selfWatchingHeader = this.currentUserWatching ? `, ${this.intl.t(`fs.common.modules.quick_actions.watchers.self_watching_${this.module}`)}` : '';
		return `${watcherHeader}${selfWatchingHeader}`;
	}

	get shortcutCallbacks() {
		return {
			toggleWatcher: () => {
				if(this.addWatcher?.lastPerformed?.isRunning || this.removeWatcher?.lastPerformed?.isRunning) return;

				let id = this.currentUser.userId;
				this.currentUserWatching ? this.removeWatcher.perform(id) : this.addWatcher.perform(id);
			},
			selectWatcher: () => this.onOpen(),
			closeWatcher:() => this.onClose(),
			isWatcherSectionVisible: () => this.isOpen
		}
	}

	get model() {
		return this.args.model;
	}

	get allAgents() {
		return this.store.peekAll('agent');
	}

	get activeAgents() {
		return this.allAgents.filterBy('deleted', false);
	}

	get hasWatchers() {
		return Boolean(this.watchers?.length);
	}

	get watcherIds() {
		return this.watchers?.map((agent) => agent.id);
	}

	get technicians() {
		let orderedAgents = this.activeAgents.filter(agent => (agent.id !== this.currentAgent.id));
		orderedAgents.unshift(this.currentAgent);

		return orderedAgents
			.filter((agent) => {
				let notWatching = !(this.watcherIds.includes(agent.id));
				if(this.module === 'ticket') return notWatching;
				if(this.module === 'problem' || this.module === 'change' || this.module === 'release') return notWatching && !agent.businessAgent;
			})
			.map((agent) => ({ id: agent.id, value: agent.displayName }));
	}

	get currentAgent() {
		return this.store.peekRecord('agent', this.currentUser.userId);
	}

	get watchersCount() {
		return `(${this.watchers.length})`;
	}

	get currentUserWatching() {
		return this.watcherUserIds.find((agentId) => parseInt(agentId) === this.currentUser.userId);
	}

	/*
		Fetches watchers list of current entity
	*/
	@task(function* () {
		yield this.model.fetchWatchers().then((resp) => {
			if(resp.watcher_ids) {
				this.watcherUserIds = resp.watcher_ids;
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).drop() loadWatchers;

	/*
		Adds a user to the watchers list of current entity
	*/
	@task(function* (userId) {
		yield this.model.addWatcher({ user_id: parseInt(userId) })
		.then(() => {
			let newWatcher = this.activeAgents.filterBy('id', String(userId))?.[0];
			if(newWatcher) {
				// push current user watcher in position 0, others gets pushed at end.
				if(newWatcher.id === this.currentUser.userId.toString()) {
					this.watchers = [newWatcher, ...this.watchers];
					this.watcherUserIds = [parseInt(userId), ...this.watcherUserIds];
				} else {
					this.watchers = [...this.watchers, newWatcher];
					this.watcherUserIds = [...this.watcherUserIds, parseInt(userId)];
				}
				this.newWatcherUserId && this.removeNewWatcherAnimationClass(this.newWatcherUserId);
				this.newWatcherUserId = userId;
				this.updateAvatarUrl(A([newWatcher]));
			}
			this.announcer.a(this.intl.t('fs.common.modules.quick_actions.watchers.watcher_added'));
		}).catch((e) => {
			this.watcherError(e, userId);
		});
	}).drop() addWatcher;

	/*
		Removes a user from the watchers list of current entity
	*/
	@task(function* (userId) {
		if(this.model?.removeWatcher) {
			yield this.model.removeWatcher({ user_id: parseInt(userId) })
			.then(() => {
				this.removeWatcherCallback(userId);
			}).catch((e) => {
				this.watcherError(e, userId);
			});
		} else {
			// member action not possible as we have nested url
			const url = `${pluralize(this.module)}/${this.model.id}/unwatch?user_id=${userId}`;
			yield this.fetch.request(url, { method: 'DELETE' })
			.then(() => {
				this.removeWatcherCallback(userId);
			}).catch((e) => {
				this.watcherError(e, userId);		
			});
		}
	}).drop() removeWatcher;

	@action
	watcherError(e, userId) {
		const errorCode = e?.errors[0]?.detail?.code || e?.errors[0]?.code;
		if(errorCode === 'user_not_subscribed' || errorCode === 'user_already_subscribed') {
			const existingWatcher = this.activeAgents.filterBy('id', String(userId))?.[0];
			this.flashMessages.danger(this.intl.t(`fs.common.modules.quick_actions.watchers.${errorCode}_to_${this.module}`, {
				name: existingWatcher.fullName
			}));
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@action
	removeWatcherCallback(userId) {
		this.watchers = this.watchers.filter((agent) => agent.id !== userId);
		this.watcherUserIds = this.watcherUserIds.filter((agentId) => agentId !== parseInt(userId));
		this.announcer.a(this.intl.t('fs.common.modules.quick_actions.watchers.watcher_removed'));
	}

	@action
	populateWatchers() {
		let watcherIds = this.watcherUserIds;
		let isCurrentUserWatcher = false;
		if(watcherIds.includes(this.currentUser.userId)) {
			watcherIds = watcherIds.filter((id) => id !== this.currentUser.userId);
			isCurrentUserWatcher = true;
		}
		// Frame watchers list filtering current user.
		this.watchers = this.allAgents.filter((agent) => watcherIds.includes(parseInt(agent.id)));

		// current user should be always at first in the watchers list rendered.
		if(isCurrentUserWatcher) {
			let currentAgent = this.activeAgents.filterBy('id', this.currentUser.userId.toString())?.[0];
			currentAgent && this.watchers?.splice(0, 0, currentAgent);
		}
		this.updateAvatarUrl(this.watchers);

		this.preparePopup();
	}

	preparePopup() {
		next(() => {
			const focusDiv = document.querySelector('.entity-watchers-container');
			focusDiv?.focus?.();
			const popoverElem = document.querySelector('.watcher-popover');
			popoverElem.role='presentation';
		})
	}

	removeNewWatcherAnimationClass(watcherId){
		document.querySelector(`.watcher-${watcherId}`)?.classList?.remove('new-watcher-animation');
	}

	/*
		Common action to add an agent from list as well as add me option.
		agent & dropdown will be nil when add me triggers this action.
	*/
	@action
	addNewWatcher(agent) {
		agent = agent[0];
		this.addWatcher.perform(agent && agent?.id);
	}

	@action
	toggleOpen() {
		if(this.isOpen) {
			this.onClose();
		} else {
			this.onOpen();
		}
	}

	@action
	onOpen() {
		this.isOpen = true;
		(this.isOpen) && document.querySelector('[data-test-id="entity-watchers-dropdown-content"]')?.focus();
	}

	@action
	onClose() {
		if(this.isOpen) {
			if(this.newWatcherUserId) {
				document.querySelector(`.watcher-${this.newWatcherUserId}`)?.classList?.remove('new-watcher-animation');
				this.newWatcherUserId = null;
			}
			this.isOpen = false;
			document.querySelector('[data-test-id="entity-toggle-watcher"]')?.focus();
		}
	}

	@action
	checkAndClose() {
		(window.keyboardUser) && this.onClose();
	}

	@action
	reloadWatchersComponent() {
		this.loadWatchers.perform();
	}

	// TODO: The Avatar URL fetching should be removed once handled inside in `<AppComponents::AvatarUser>`
	async updateAvatarUrl(watchers) {
		let agentObj = null;
		let watchersList = watchers || this.watchers;
		for(agentObj of watchersList?.toArray()) {
			let imgURL = await this.agentsGroups.getAvatarUrl.perform(agentObj.id);
			agentObj.avatarUrl = imgURL;
		}
	}
}
