import Component from '@glimmer/component';
import { getOwner } from '@ember/application';

import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { pluralize } from 'ember-inflector';
import { task } from 'ember-concurrency';

import { MODULE_CLOSE_CONFIG } from 'freshservice/constants/tcpr/details/common';
import { handleTicketFormSubmitFailure as handleModuleFormSubmitFailure } from 'freshservice/utils/ticket-details-util';

export default class AppComponentsTcprCommonCloseComponent extends Component {
	@service intl;
	@service propertyForm;
	@service flashMessages;
	@service('module-fields') moduleFieldsService;

	closeConfig = MODULE_CLOSE_CONFIG[this.args.module];
	moduleService = null;

	@tracked prevModelStatus;

	get model() {
		return this.args.model;
	}

	// Default text: 'Close' unless configured
	get btnText() {
		return this.args.btnTextKey
			? this.intl.t(this.args.btnTextKey)
			: this.intl.t('fs.common.close');
	}

	get isCloseActionRunning() {
		return this.closeClick.isRunning;
	}

	constructor() {
		super(...arguments);
		this.moduleService = getOwner(this).lookup(`service:${pluralize(this.args.module)}`);
	}

	@action
	async closeAction() {
		// set customFields has to model to make it dirty
		this.propertyForm.triggerResetCustomFields();

		await this.model
			.save({ adapterOptions: { set_status: this.closeConfig.statusValue } })
			.then(() => {
				this.flashMessages.success(this.intl.t(this.closeConfig.successMessage));
				// After success update the customFieldsObj for comparing custom field change in property form
				this.propertyForm.resetDataAfterUpdateSuccess();
				this.args.redirectCB?.();
			})
			.catch(errorResponse => {
				this.propertyForm.resetStatusOnFailure(this.model, this.prevModelStatus);
				this.prevModelStatus = null;
				handleModuleFormSubmitFailure({
					flashMessages: this.flashMessages,
					intl: this.intl,
					errorResponse,
					statusName: this.intl.t('fs.common.closed').toLowerCase(),
					formFieldsHash: this.moduleFieldsService[`${this.args.module}FormFieldHash`],
					closureRuleNavigation: this.args.closureRuleNavigation,
					moduleName: this.args.module,
					changeLifecycleNavigation: this.args.changeLifecycleNavigation
				});
			});
	}

	@action
	setCloseActionStatus(isBtnDisabled) {
		set(this.model, 'closeBtnDisabled', isBtnDisabled);
	}

	// Release module:
	// -- Status = 'X' -> 'Completion' value change, has to throw user confirmation modal
	// 		allowing to update work start and end date, and delegates the next action (close action)
	// 		to it, as a callback.
	// -- Same applies to property form 'Status' field change handler in details page
	@action
	handleReleaseCompletionStatus() {
		const prevModelStatus = this.prevModelStatus;
		this.model.status = parseInt(this.closeConfig.statusValue);

		// on confirm
		const next = async () => {
			const modelValidation = await this.propertyForm.modelValidation(this.model, this.closeConfig.statusValue, this.closeConfig.triggerMandateFields);

			if (modelValidation) {
				await this.closeAction();
			} else {
				this.propertyForm.triggerValidationFailure(this.model);
			}
	};

		// on cancel
		const rollback = () => {
			this.model.status = prevModelStatus;
		};

		/**
		 * Delegate the confirmation modal handling flow to the details page component,
		 * ensuring it receives the current component's contextual data, for both success and failure cases.
		*/
		this.moduleService?.triggerCompletionConfirmationFlow(this.model, { next, rollback });
	}

	@(task(function * () {
		this.prevModelStatus = this.model.changedAttributes()?.status?.[0] || this.model.status;

		if (this.args.module === 'release') {
			/**
			 * Displays the confirmation modal
			 *   - Cancel: Safe rollback to the previous status and close the modal
			 *   - Confirm:
			 *       - Perform model validation to check reqd_for_closure & reqd_for_submit fields
			 *       - If valid, proceed with the close action
			 *       - Else, trigger validation failure msg on those fields (then prop form's Update btn will take care of save action)
			 */
			this.handleReleaseCompletionStatus();
		} else {
			const modelValidation = yield this.propertyForm.modelValidation(this.model, this.closeConfig.statusValue, this.closeConfig.triggerMandateFields);

			if (modelValidation) {
				yield this.closeAction();
			} else {
				this.propertyForm.triggerValidationFailure(this.model);
			}
		}
	}).drop()) closeClick;

	willDestroy() {
		super.willDestroy(...arguments);
		this.prevModelStatus = null;
	}
}
