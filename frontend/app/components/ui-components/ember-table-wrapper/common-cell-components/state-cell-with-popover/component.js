import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { REQUEST_STATUSES } from 'freshservice/constants/employees/common';
import { set } from '@ember/object';
import { capitalize } from '@ember/string';
import { addIndexToCell, removeIndexToCell } from 'freshservice/utils/table-utils/add-remove-index-to-cells';
import { isPresent } from '@ember/utils';
import { htmlSafe } from '@ember/template';

const SIDEBAR_WIDTH	= 350;

export default class StateBadgeCellComponent extends Component {

  @service flashMessages;
	@service intl;
	@service currentAccount;
	@service currentUser;
	@service store;

	@tracked showTooltip;
	containerElement = document.querySelector('#ember-table-component');

	popperOptions = {
		modifiers: {
			computeStyle: {
				enabled: false
			},
			applyStyle: {
				enabled: true,
				fn: (data) => {
					this.setCardPosition(data);
				}
			}
		}
	};

	get entity() {
		return this.args.row;
	}

	get isRtl() {
		return this.currentUser.isRtl;
	}

	get stateObject() {
		const stateObj = {};
		stateObj.label = this.args.value;
		stateObj.hasPopover = this.entity.status === REQUEST_STATUSES.AWAITING_INFO && this.entity?.stakeholdersInfo.length > 0;	// awaiting info
		stateObj.canStatusBeChanged = [REQUEST_STATUSES.AWAITING_INFO, REQUEST_STATUSES.BEING_PROCESSED].includes(this.entity.status);
		// statusType values - info, warning
		stateObj.badgeClass = `ember-badge-${this.entity.statusType}`;
		stateObj.sinceDays = this.entity.sinceDays;
		return stateObj;
	}

	get showOverdueBadge() {
		return this.entity.status === REQUEST_STATUSES.AWAITING_INFO && this.stateObject.sinceDays >= 2;
	}

	/** Stakeholder might have delegated to some other user.
	 * As we show both in the Awaiting information popup,
	 * we are formatting an array with user object and delegatee object (if available).
	 *
	 * @param {Object} stakeholder
	 * @returns Array of user objects
	 */
	@action
	getFormattedUserList(stakeholder) {
		let stakeholderDelegateeArray = [];

		let user = {...stakeholder.user_details};
		user.title = stakeholder.actor_name;
		user.is_deleted = user.is_deleted || !stakeholder.user_details
		user.sendReminder = !stakeholder.delegatee_details;
		stakeholderDelegateeArray.push(user);

		if(stakeholder.delegatee_details) {
			let delegatee = {...stakeholder.delegatee_details};
			delegatee.title = this.intl.t(`fs.modules.${capitalize(this.args.options.module)}`) + ' ' + this.intl.t('fs.common.delegated_to');
			delegatee.sendReminder = true;
			delegatee.isDelegatee = true;
			stakeholderDelegateeArray.push(delegatee);
		}

		return stakeholderDelegateeArray;
	}

	@action
	sendReminder(stakeholder) {
		this.entity.sendReminder({ actor: stakeholder.id }).then(res => {
			set(stakeholder, 'reminderSent', true);
			this.flashMessages.success(res.message);
		}, (err) => {
			let errMessage = err?.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(errMessage);
		});
	}

	@action
	setCardPosition(cardAttribute) {

		let trigger = cardAttribute.instance.reference;
		let content = cardAttribute.instance.popper;
		let contentMaxHeight = 220;

		let { top, left, height } = trigger.getBoundingClientRect();
		let contentLeftWidth = content.getBoundingClientRect().width;

		let remainingBelowPosition = Math.abs(window.innerHeight - (top + document.querySelector('.stakeholder-card-wrapper')?.offsetHeight || height));

		let topPosition = top + 24;

		if (remainingBelowPosition < contentMaxHeight) {
			topPosition = top - contentMaxHeight - 10;
		}

		content.style.position = 'fixed';
		content.style.left = `${left - (contentLeftWidth/2)}px`;
		content.style.top = `${topPosition}px`;
	}

	@action
	calculatePosition(trigger,content) {
    let { top, left, height, width, right} = trigger.getBoundingClientRect();
		let contentPosition = content.getBoundingClientRect();
		let triggerClientTop = top + Math.abs(document.body.getBoundingClientRect().top); //get the top of trigger relative to scrolling parent
		let remainingBelowPosition = Math.abs(document.body.scrollHeight - (triggerClientTop + height));
		let rightBoundary = left + 150;
		let style = {
      left: left,
      top: top + 30
    };

		let isSideBarOpen = document.querySelector('.page-sidebar');
		let remainingPosition = Math.abs(window.innerWidth - left);
		let isModalOpen = isPresent(trigger.closest('.ember-modal-body'));

		if (isPresent(isSideBarOpen) && !isModalOpen) {
			if (this.isRtl) {
				if(left < SIDEBAR_WIDTH) {
					style.left = left + (SIDEBAR_WIDTH - left);
				}
			}
			else {
				let tableWidth = window.innerWidth - SIDEBAR_WIDTH;
				remainingPosition = Math.abs(tableWidth - left);
			}
		}

		if (remainingPosition < contentPosition.width) {
			style.left = left - (contentPosition.width - remainingPosition);
		}

		if (this.isRtl && width > contentPosition.width) {
			style.left = left + width - contentPosition.width
		}

		if (remainingBelowPosition < contentPosition.height && triggerClientTop >= contentPosition.height) {
			style.top = top - contentPosition.height - 10;
		}

		//Align Dropdown respect to trigger in RTL
		if (this.isRtl && rightBoundary > right) {
			let offset = rightBoundary - right;
			let outerBoundary = window.innerWidth - 64;
			if (right > outerBoundary) {
				offset = offset + (right - outerBoundary);
			}
			style.left = style.left - offset;
		}

    return { style };
	}

	@action
	setContainerUnScroll(dropdown) {
		let triggerElement = document.getElementById(dropdown?.uniqueId);
		addIndexToCell(triggerElement);

		if (this.containerElement) {
			this.containerElement.style.overflowX = 'hidden';
		}
	}

	@action
	handleStatusDropdownClosure(dropdown) {
		let triggerElement = document.getElementById(dropdown?.uniqueId);
		removeIndexToCell(triggerElement);

		if (this.containerElement) {
			this.containerElement.style.removeProperty('overflow');
		}
	}

	statusChangeSuccesCallback(payload) {
		this.store.pushPayload(payload);
		this.dropdownRef?.actions?.close();
		this.flashMessages.success(this.intl.t('fs.employee_journeys.request_status_update'));
	}

	statusChangeErrorCallback(err) {
		let errMessage = err?.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
		this.flashMessages.danger(htmlSafe(errMessage));
		this.dropdownRef?.actions?.close();
	}

	@action
	closeCancelRequest(action, dropdown) {
		this.dropdownRef = dropdown;
		if (action === "close") {
			this.entity.closeRequest()
				.then((res) => {
					this.statusChangeSuccesCallback(res);
				})
				.catch((err) => {
					this.statusChangeErrorCallback(err);
				});
		} else {
			this.entity.cancelRequest()
				.then((res) => {
					this.statusChangeSuccesCallback(res);
				})
				.catch((err) => {
					this.statusChangeErrorCallback(err);
				});
		}
	}

	@action
	addIndexToStatusCell(triggerElem) {
		addIndexToCell(triggerElem.target);
	}

	@action
	removeIndexFromStatusCell(triggerElem) {
		removeIndexToCell(triggerElem.target);
	}
}
