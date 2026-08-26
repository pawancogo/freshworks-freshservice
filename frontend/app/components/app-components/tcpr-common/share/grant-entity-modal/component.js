import Component from '@glimmer/component';

import { A } from '@ember/array';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class AppComponentsTcprCommonShareGrantEntityModalComponent extends Component {
	@service intl;
	@service flashMessages;
	@service shareableEntity;

	@tracked showShareModal = false;
	@tracked inaccessibleTicketUsers  = A([]);
	@tracked sharedWithUsers = A([]);

	get model() {
		return this.args.model;
	}

	get conversation() {
		return this.args.conversation;
	}

	get isDisabledShareButton() {
		return !this.sharedWithUsers.length || this.grantingSharedAccessToUserIsRunning;
	}

	get grantingSharedAccessToUserIsRunning() {
		return this.grantSharedAccessToUser.isRunning;
	}

	get submitBtnLabel() {
		return this.grantingSharedAccessToUserIsRunning ? this.intl.t('fs.common.shared_entity.share_action.sharing') : this.intl.t('fs.common.shared_entity.share_action.label');
	}


	constructor() {
		super(...arguments);
		this.suggestSharers.perform();
	}

	@task(function* () {
		try {
			let response = yield this.model.autoSuggestSharers({ conversation_id: this.conversation.id });
			this.inaccessibleTicketUsers = response.users;
			let isComponentActive = !(this.isDestroyed || this.isDestroying);
			// show the modal, if inaccessibleTicketUsers is not empty
			// and  if component is not in isDestroying nor in isDestroyed state
			if(this.inaccessibleTicketUsers.length && isComponentActive ) {
				this.showShareModal = true;
				return this.inaccessibleTicketUsers;
			} else {
				this.modalClosedCb();
			}
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			this.modalClosedCb();
		}
	}).restartable() suggestSharers;

	@task(function* () {
		if(this.sharedWithUsers.length) {
			try {
				let params = { sharer_ids : this.sharedWithUsers.map(user => user.id).join(',') };
				yield this.model.addSharers(params);
				this.modalClosedCb();
				this.flashMessages.success(this.intl.t('fs.common.shared_entity.share_action.success_message'));
			} catch(e) {
				let errorMessage = this.intl.t('fs.errors.something_went_wrong');
				if(e?.errors?.length) {
					if(e.errors[0].detail?.code === 'max_sharer_emails_added') {
						errorMessage = this.intl.t('fs.common.shared_entity.share_action.max_sharer_emails_added');
					}
				}
				this.flashMessages.danger(errorMessage);
			}
		}
	}).restartable() grantSharedAccessToUser;

	/**
	 * Method to invoke, modalClosed callback to update the parent state
	 * */
	@action
	modalClosedCb() {
		this.args.modalClosed();
	}

	/**
	 * skip share action
	 * */
	@action
	skipShare() {
		this.modalClosedCb();
	}

	/**
	 * On checkbox selection change, update the sharedWithUser array
	 * @param {*} user  - checkbox row selected user
	 * @param {*} event
	 */
	@action
	updateSelection(user, event) {
		user.isSelected = event.target.checked;
		if(user.isSelected) {
			this.sharedWithUsers.addObject(user);
		} else {
			this.sharedWithUsers.removeObject(user);
		}
	}
}
