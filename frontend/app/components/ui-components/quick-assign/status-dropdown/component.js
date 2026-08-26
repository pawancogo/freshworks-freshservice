import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { getOwner } from '@ember/application';
import { A, isArray } from '@ember/array';
import { isPresent } from '@ember/utils';
import { reads , equal } from '@ember/object/computed';
import { inject as service } from '@ember/service';
import { action, computed, set } from '@ember/object';
import { htmlSafe } from '@ember/template';

import { task } from 'ember-concurrency';
import { pluralize } from 'ember-inflector';

import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

import constructBusinessRuleErrorMessage from 'freshservice/utils/handle-business-rule-errors';
import { addIndexToCell, removeIndexToCell } from 'freshservice/utils/table-utils/add-remove-index-to-cells';
import { getShowPageRoute } from 'freshservice/utils/common';

const SIDEBAR_WIDTH	= 350;
const MODULE_INCLUDES = {
	'ticket': 'stats'
};

/**
 * @class StatusDropdownComponent
 * @extends Component
 *
 * @argument args.row --> entity table row data
 * @argument args.options.canEdit --> user have an ability to edit
 * @argument args.options.module --> module name (singular)
 * @argument args.container --> specify container name to stop horizontal scrolling
 */
export default class StatusDropdownComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service flashMessages;
	@service moduleFields;
	@service currentUser;
	@service currentAccount;
	@service router;

	@tracked searchName = '';
	@tracked updatedChangeStatuses = A([]);

	@reads('currentUser.isRtl') isRtl;
	@reads('args.options.module') module;
	@equal('args.options.module', 'ticket') isTicketModule;
	@equal('args.options.module', 'task') isTaskModule;
	@equal('args.options.module', 'change') isChangeModule;

	containerElement = document.querySelector(this.args.container);
	statusAriaLabel =
		this.isTaskModule || this.isTicketModule
			? this.intl.t('fs.tickets.select_ticket_status')
			: this.intl.t(`fs.${this.module}s.select_${this.module}_status`); //TODO: [FS-132789] Do cleanup after problem translation done

	@computed('moduleFields.moduleFieldsUpdated')
	get statusChoices() {
		return this.moduleFields[`${this.args.options.module}FormFieldHash`].status.choices;
	}

	get canRenderTrigger() {
		const canEdit = this.args.options?.canEdit;

		if(isPresent(this.args.row)) {
			return canEdit && this.args.row.isEditable;
		}
		return canEdit;
	}

	get statusValue() {
		let status = this.statusChoices?.find(
			(status) => status.id === this.args.row.status
		);
		return status?.value || (this.args.row.statusName ?? this.intl.t('fs.common.open'));
	}

	get showSearchBox() {
		return this.statusChoicesToDisplay.length > 10;
	}

	// FOR Change Lifecycle statuses loading & INITIAL SHIMMER
	get isChangeStatusesLoading() {
		return this.fetchChangeStatuses.isRunning;
	}

	get canShowShimmer() {
		return this.isChangeModule && this.isChangeStatusesLoading;
	}

	get statusChoicesToDisplay() {
		let statusChoices;
		if(this.isChangeModule){
			statusChoices = this.updatedChangeStatuses;
		} else {
			statusChoices = this.statusChoices;
		}

		return statusChoices;
	}

	get updatedStatusChoices() {
		let statusChoices = this.statusChoicesToDisplay;

		if (this.searchName.trim().length > 0) {
			const searchTerm = this.searchName.trim().toLowerCase();
			const includesCheck = (s) => s.value.toLowerCase().includes(searchTerm);
			return statusChoices.filter(includesCheck);
		}
		return statusChoices;
	}

	constructor(){
		super(...arguments);

		/**
		 * File specific per-module temp data holding on the moduleFields service
		 * this.moduleFields = {
		 * 		<module_name_1>: { allStatusChoices : [], allStatusChoicesFetched: Boolean }
		 * }
		 */
		this.moduleFields[this.module] = {};

		// Expects module service (services/tickets.js, services/problems.js) to be present,
		// to hold the dropdown reference for later use.
		this.moduleService = getOwner(this).lookup(`service:${pluralize(this.module)}`);
	}

	@(task(function* () {
		let response = yield this.args.row.fetchChangeStatuses().catch(() => {
			this.flashMessages.danger(this.intl.t('fs.changes.errors.fetch_change_statuses_error'));
		});
		if (isArray(response) && response.length) {
			this.updatedChangeStatuses = response.map(({ id, name }) => ({ id, value: name }));
		}
	}).drop())
	fetchChangeStatuses;

	@(task(function* (statusId, dropdown) {
		event?.stopImmediatePropagation();

		if (statusId !== this.args.row.status) {
			let params = {
				id: this.args.row.displayId ?? Number(this.args.row.id),
				assign: 'status',
				value: +statusId,
			}

			const include = MODULE_INCLUDES[this.module];
			if (include) {
				params.include = include;
			}

			yield this.args.row
				.updateProperties(params)
				.then((entity) => {
					this.store.pushPayload(entity);
					this.args.callback?.(entity);
				})
				.catch(this.handleFailureResponse);
		}
		dropdown?.actions?.close();
	}).drop())
	updateStatus;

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

		// Fetch change lifecycle statuses on dropdown open
		if (this.isChangeModule) {
			this.fetchChangeStatuses.perform();
		}
	}

	@action
	setContainerScroll() {
		if (this.containerElement) {
			this.containerElement.style.overflowX = 'visible';
		}
	}

	@action
	transitionToShowPage(id) {
		let modPlural, emberRoute;
		modPlural = pluralize(this.module);
		emberRoute = getShowPageRoute(modPlural);

		return this.router.transitionTo(emberRoute, id);
	}

	@action
	handleFailureResponse(errorResponse) {
		this.flashMessages.clearMessages();

		let error = errorResponse?.errors?.[0]?.detail;
		let errorStatus = errorResponse?.errors[0]?.status;

		if (error?.code === 'violated_business_rules') {

			let errorMsg = constructBusinessRuleErrorMessage(errorResponse.errors[0].detail, this.intl);
			this.flashMessages.danger(errorMsg);

		} else if (error?.code === 'violated_closure_rules') {

			let errorMsg =
				this.isTicketModule
					? this.intl.t('fs.bulk_actions.error_heading.violated_closure_rules')
					: this.intl.t(`fs.bulk_actions.error_heading.${this.module}.violated_closure_rules`); //TODO: [FS-132789] Do cleanup after problem translation done
			let errorKeys = Object.keys(error.description);

			if(errorKeys.length === 1) {
				errorMsg = `${errorMsg} - ${this.intl.t(
					`fs.${this.module}s.errors.${this.module}_closure_code.${errorKeys[0]}`
				)}`;
			} else {
				errorMsg = this.intl.t(`fs.${this.module}s.errors.violated_closure_multiple_rules`);
				errorMsg += `<ul>`;
				errorKeys.forEach((errorKey) => {
					errorMsg += `<li>${this.intl.t(
						`fs.${this.module}s.errors.${this.module}_closure_code.${errorKey}`
					)}</li>`;
				});
				errorMsg += `</ul>`;

			}

			let errorMsgList = [{
				text: htmlSafe(errorMsg),
			},
			{
				link: {
					text: this.intl.t('fs.common.module_views.default_views.open', { module: this.intl.moduleName(this.module, { capital: true }) }),
					action: () => this.transitionToShowPage(this.args.row.displayId),
				},
			}];

			this.flashMessages.danger(null, { messages: errorMsgList, sticky: true });

		} else if (error?.code === 'task_sequencing_status_failure') {
			this.flashMessages.danger(this.intl.t(`fs.errors.task_sequencing_status_failure`));
		} else if (error?.code === 'task_sequencing_blocked_status') {
			this.flashMessages.danger(this.intl.t(`fs.errors.task_sequencing_blocked_status`));
		} else if (['closed_ticket', 'closed_problem', 'closed_change', 'closed_release', 'mandatory_fields', 'deleted_parent'].includes(error?.field)) {
			//	Task list view inline errors
			this.flashMessages.danger(this.intl.t(`fs.tasks.bulk_actions.error_codes.${error.field}`));

		} else if (errorStatus === HTTP_STATUS_CODES.Forbidden.toString()) {
			this.flashMessages.danger(this.intl.t('fs.tickets.errors.invalid_privilege'));

		} else if (this.isChangeModule) {
			// Show generic popup for `change` module related errors
			let errorMsgDescription = `<p class="change-status-error-text">
								${this.intl.t(`fs.changes.errors.change_status_error_description`)}
							</p>`;

			let errorMsgList = [
				{
					text: this.intl.t(`fs.changes.errors.change_status_error_title`),
				},
				{
					text: htmlSafe(errorMsgDescription),
				},
				{
					link: {
						text: this.intl.t('fs.changes.open_change_request'),
						action: () => this.transitionToShowPage(this.args.row.displayId),
					},
				}
			];

			this.flashMessages.danger(null, { messages: errorMsgList, sticky: true });

		} else if (error?.code === 'mandatory_field_missing') {
			// Triggered from tickets modules
			let errorMsg = this.intl.t('fs.tickets.errors.violated_update_rules_mandatory_fields')
			let errorMsgList = [{
				text: htmlSafe(errorMsg),
			},
				{
					link: {
						text: this.intl.t('fs.common.module_views.default_views.open', { module: this.intl.moduleName(this.module, { capital: true }) }),
						action: () => this.transitionToShowPage(this.args.row.displayId),
					},
				}];

			this.flashMessages.danger(null, { messages: errorMsgList, sticky: true });

		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}


	@action
	handleInputKeyPress(dropdown) {
		let searchResultElement = Array.from(document.querySelectorAll('.status-list .status-option'))[0];

		if(searchResultElement) {
			let searchText = searchResultElement.innerText.trim();
			let statusChoice = this.statusChoices.find(choice => choice.value === searchText);
			this.updateStatus.perform(statusChoice.id, dropdown);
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
	closeDropdown(dropdown) {
		let triggerElement = document.getElementById(dropdown?.uniqueId);

		this.searchName = '';
		this.setContainerScroll();
		removeIndexToCell(triggerElement);
		if (this.moduleService) {
			this.moduleService['listDropdownValue'] = null;
		}
	}
}
