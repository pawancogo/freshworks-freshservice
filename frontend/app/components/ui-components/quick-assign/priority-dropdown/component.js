import Component from '@glimmer/component';

import { getOwner } from '@ember/application';
import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import { action, computed } from '@ember/object';
import { reads } from '@ember/object/computed';

import { task } from 'ember-concurrency';
import { pluralize } from 'ember-inflector';

import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

import constructBusinessRuleErrorMessage from 'freshservice/utils/handle-business-rule-errors';
import { addIndexToCell, removeIndexToCell } from 'freshservice/utils/table-utils/add-remove-index-to-cells';
import { handleLifecycleRulesError } from 'freshservice/utils/form-field-utils/common';

const SIDEBAR_WIDTH	= 350;

/**
 * @class PriorityDropdownComponent
 * @extends Component
 * 
 * @argument args.row --> entity table row data
 * @argument args.options.canEdit --> user have an ability to edit
 * @argument args.options.module --> module name (singular)
 * @argument args.container --> specify container name to stop horizontal scrolling
 */
export default class PriorityDropdownComponent extends Component {
	@service intl;
	@service store;
	@service flashMessages;
	@service moduleFields;
	@service currentUser;

	@reads('currentUser.isRtl') isRtl;
	@reads('args.options.module') module;

	containerElement = document.querySelector(this.args.container);
	priorityAriaLabel =
		this.module === 'ticket'
			? this.intl.t('fs.tickets.select_ticket_priority')
			: this.intl.t(`fs.${this.module}s.select_${this.module}_priority`); //TODO: [FS-132789] Do cleanup after ember problem translation 

	@computed('moduleFields.moduleFieldsUpdated')
	get priorityChoices() {
		return this.moduleFields[`${this.args.options.module}FormFieldHash`].priority.choices;
	}

	get canRenderTrigger() {
		const canEdit = this.args.options?.canEdit;

		if(isPresent(this.args.row)) {
			return canEdit && this.args.row.isEditable;
		}
		return canEdit;
	}

	get priorityValue() {
		let priority = this.priorityChoices?.find(
			(priority) => priority.id === this.args.row.priority
		);
		return priority?.value;
	}

	get priorityId() {
		return this.args.row.priority;
	}

	constructor(){
		super(...arguments);

		// Expects module service (services/tickets.js, services/problems.js) to be present, 
		// to hold the dropdown reference for later use.
		this.moduleService = getOwner(this).lookup(`service:${pluralize(this.module)}`);
	}

	@(task(function* (priorityId, dropdown) {
		event?.stopImmediatePropagation();

		if (priorityId !== this.args.row.priority) {
			yield this.args.row
				.updateProperties({
					id: this.args.row.displayId,
					assign: 'priority',
					value: priorityId,
				})
				.then((entity) => {
					this.store.pushPayload(entity);
				})
				.catch(this.handleFailureResponse);
		}

		dropdown?.actions?.close();
	}).drop())
	updatePriority;

	@action
	setContainerUnScroll(dropdown) {
		if (this.moduleService) {
			this.moduleService['listDropdownValue'] = dropdown;
		}
		let triggerElement = document.getElementById(dropdown?.uniqueId);
		addIndexToCell(triggerElement);

		if (this.containerElement) {
			this.containerElement.style.overflowX = 'hidden';
		}
	}

	@action
	setContainerScroll() {
		if (this.containerElement) {
			this.containerElement.style.overflowX = 'visible';
		}
	}

	@action
	handleFailureResponse(errorResponse) {
		this.flashMessages.clearMessages();

		if (errorResponse.errors[0]?.detail?.code === 'violated_business_rules') {
			let errorMsg = constructBusinessRuleErrorMessage(errorResponse.errors[0].detail, this.intl);
			this.flashMessages.danger(errorMsg);
		} else if (errorResponse.errors[0]?.detail?.code === 'violated_change_lifecycle') {
			handleLifecycleRulesError(errorResponse, this.flashMessages, this.intl, null, this.module);
		} else if (
			errorResponse.errors[0]?.status === HTTP_STATUS_CODES.Forbidden.toString()
		) {
			this.flashMessages.danger(
				this.intl.t('fs.tickets.errors.invalid_privilege')
			);
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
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
      top: top + 24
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

		if(this.isRtl && width > contentPosition.width) {
			style.left = left + width - contentPosition.width
		}
		if(remainingBelowPosition < contentPosition.height) {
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
	closeDropdown(dropdown) {
		let triggerElement = document.getElementById(dropdown?.uniqueId);
		removeIndexToCell(triggerElement);
		this.setContainerScroll();
		if (this.moduleService) {
			this.moduleService['listDropdownValue'] = null;
		}
	}
}
