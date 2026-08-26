import Component from '@glimmer/component';

import { A } from '@ember/array';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { pluralize } from 'ember-inflector';
import { tracked } from '@glimmer/tracking';
import { getOwner } from '@ember/application';
import { inject as service } from '@ember/service';
import { SHORTCUT_SERVICE_MAPPING } from 'freshservice/constants/module-details';

const POPUP= {
	width: 520,
	offsetRight: 8
}
export default class AppComponentsTcprCommonShareActionModalComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service shareableEntity;

	@tracked isPopoverOpen = false;

	sharers  = A([]);

	popperOptions =  {
		modifiers: {
			computeStyle: {
				enabled: false
			},
			applyStyle: {
				enabled: true,
				fn: (data) => {
					this.setPopoverPosition(data);
				}
			}
		}
	}

	get model() {
		return this.args.model;
	}

	get moduleName() {
		return this.args.moduleName;
	}

	get actionTitle() {
		return this.intl.t('fs.common.shared_entity.share_action.modal_title');
	}

	get actionDesc() {
		return this.canAddNewSharer ? this.intl.t('fs.common.shared_entity.share_action.modal_desc_with_permission') : this.intl.t('fs.common.shared_entity.share_action.modal_desc_without_permission');
	}

	get canAddNewSharer() {
		return this.shareableEntity.canAddNewSharer(this.model, this.moduleName);
	}

	get entitySharingSecurityConfig() {
		return  this.currentAccount[`${this.moduleName}SharingConfigs`];
	}

	get isShareRestrictedEntityOutsideEnabled() {
		return this.entitySharingSecurityConfig && this.entitySharingSecurityConfig[`${this.moduleName}_sharing_restricted_group_or_workspace`];
	}

	get canShowCopyPublicLink() {
		return this.entitySharingSecurityConfig && this.entitySharingSecurityConfig[`${this.moduleName}_sharing_public_url`];
	}

	get shortcutCallbacks() {
		return {
			closeSharePopover:() => this.closePopover(),
			isSharePopoverOpen: () => this.isPopoverOpen
		}
	}

	get isCopilotSidebarEnabled() {
		return this.currentUser.isCopilotSidebarEnabled(this.model);
	}

	constructor() {
		super(...arguments);
		this.moduleService = getOwner(this).lookup(`service:keyboard-shortcuts.${SHORTCUT_SERVICE_MAPPING[this.moduleName]}-details`);
		if(this.moduleService) {
			this.moduleService.context = this.shortcutCallbacks;
		}
	}

	@task(function* () {
		try {
			let response =  yield this.store.query('sharer', { parentEntityId: this.model.id, parentModuleName: this.moduleName });
			this.sharers = response.toArray();
			return this.sharers;
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).restartable() fetchSharerList;

	@action
	async togglePopover() {
		this.isPopoverOpen ? this.closePopover(): this.openPopover();
	}

	@action
	openPopover() {
		this.isPopoverOpen = true;
	}

	@action
	closePopover() {
		if(!this.isPopoverOpen) {
			return;
		}
		this.isPopoverOpen = false;
	}

	@action
	checkAndClose() {
		if(window.keyboardUser) {
			this.closePopover();
			// set focus to share popover trigger
			document.querySelector('[data-test-id="share-action-dropdown-trigger"]')?.focus();
		}
	}

	@action
	setPopoverPosition(data) {
		let { reference, popper } = data.instance;
		let { height: triggerHeight, width: triggerWidth } = reference.getBoundingClientRect();
		let position = `-${POPUP.width - (triggerWidth - POPUP.offsetRight)}px`;
		if(this.currentUser.isRtl) {
			popper.style.right = position;
		} else {
			popper.style.left = position;
		}
		popper.style.top = `${triggerHeight}px`;
	}

	@action
	async addSharer(users) {
		let params = { sharer_ids : users.map(user => user.id).join(',') };
		let response = await this.model.addSharers(params);
		this.store.pushPayload(response);
		let asEmberRecords = response.sharers.map((sharer) => this.store.peekRecord('sharer', sharer.id));
		this.sharers.unshiftObjects(asEmberRecords);
		return response;
	}

	@action
	async removeSharer(sharer) {
		let adapterOptions = { parentEntityId: this.model.id, parentModuleName: this.moduleName }
		await sharer.destroyRecord({ adapterOptions });
		// unload from store
		this.store.unloadRecord(sharer);
		// remove from lists
		this.sharers.removeObject(sharer);
		return true;
	}

	@action
	async toggleNotification(sharer) {
		try {
			let url = `${pluralize(this.moduleName)}/${this.model.id}/sharers/${sharer.id}/email-notification`;
			let options = {
				method: 'PUT',
				body: {
					enabled: !sharer.emailSubscription
				}
			}
			let response = await this.fetch.request(url, options);
			// push payload to store and replace in array
			this.store.pushPayload(response);
			let idx = this.sharers.indexOf(sharer);
			this.sharers.replace(idx, 1, [this.store.peekRecord('sharer', sharer.id)]);
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}
}
