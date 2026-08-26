import Component from "@glimmer/component";
import { inject as service } from "@ember/service";
import { task } from "ember-concurrency";
import { action } from "@ember/object";
import { tracked } from '@glimmer/tracking';
import { MarketplaceConstants } from "freshservice/constants/marketplace-util";
import { TICKET_STATUS_KEY_BY_VALUE } from 'freshservice/constants/ticket';
import { openUrlInPjax } from "freshservice/utils/common";
import { handleTicketFormSubmitFailure } from 'freshservice/utils/ticket-details-util';

/*
	Close component used for ticket close from details page.
	Supports keyboard shortcut for silent close as well (disableNotification).

	Performs ticket property form model validation before making the API call to update status.
	Handles Closure, Business rules and common error message accordingly with respective toasters and actions.
*/
export default class ModuleTicketsDetailsQuickActionsCloseComponent extends Component {
	@service intl;
	@service propertyForm;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;
	@service router;
	@service marketplaceAdapter;
	@service('module-fields') moduleFieldsService;
	@service('tickets') ticketsService;

	@tracked disableNotification = false;
	@tracked prevModelStatus = null;

	// anything newly added in constructor, or direct computation when creating component instance variable, that needed to be added in withArguments also, after args assignment.
	constructor() {
		super(...arguments);
		this.setChildReference();
	}

	withArgument(args) {
		this.args = args;
		this.setChildReference();
	}

	get model() {
		return this.args.model;
	}

	get isCopilotSidebarEnabled() {
		return this.currentUser.isCopilotSidebarEnabled(this.model);
	}

	@action
	setChildReference() {
		if (this.args?.setReferenceToParent) {
			this.args?.setReferenceToParent(this);
		}
	}

	async closeTicket() {
		// CustomFields changes handling.
		this.propertyForm.triggerResetCustomFields();

		let options = {};
		if(this.disableNotification) {
			options = { disableNotification: this.disableNotification };
		}
		// Parent close from the property pane uses a confirmation modal (handleConfirmationConfigs) and then
		// calls this method directly, skipping updateModelSchema — ensure hidden BR fields are excluded from BE validation.
		this.model.brExecutor?.setFieldStates(this.model);

		// Update ticket status along with propert form changes if exists.

		/* set_status is used when the options are not available in the dropdown
			 and that partocular action is triggered in the page. Action processor will always set the first option available
			 in the dropdown this causes closure rules to fail as the status sent will be different from the action triggered.
		*/
		await this.model.save({ adapterOptions: { ...options, set_status: TICKET_STATUS_KEY_BY_VALUE.CLOSED } })
			.then(() => {
				this.flashMessages.success(null, { messages: this.messageList(), sticky: true });
				// CustomFields changes handling.
				this.propertyForm.resetDataAfterUpdateSuccess();
				this.args.onCloseActionSuccessCallback?.();
				this.toggleDisableNotification();
			}).catch((errorResponse) => {
				this.propertyForm.resetStatusOnFailure(this.model, this.prevModelStatus);
				this.prevModelStatus = null;
				handleTicketFormSubmitFailure({
					flashMessages: this.flashMessages,
					intl: this.intl,
					errorResponse,
					statusName: this.intl.t('fs.common.closed').toLowerCase(),
					formFieldsHash: this.moduleFieldsService.ticketFormFieldHash,
					closureRuleNavigation: this.args.closureRuleNavigation,
					dynamicNFSFields: this.ticketsService?.dynamicNFSFields?.fields
				});
				this.toggleDisableNotification();
			});
	}

	@(task(function* (options) {
		if((event?.shiftKey && event?.key !== '~') || options?.disableNotification) {
			this.disableNotification = true;
		}

		let ticketModelValidation = true;
		let areDynamicNFSFieldsValid = true;
		this.prevModelStatus = this.model.changedAttributes()?.status?.[0] || this.model.status;
		ticketModelValidation = yield this.propertyForm.modelValidation(this.model, TICKET_STATUS_KEY_BY_VALUE["CLOSED"]);
		this.propertyForm.triggerDynamicNFSFieldsValidation();
		areDynamicNFSFieldsValid = this.propertyForm.areDynamicNonModelSchemaFieldsValid;

		if(ticketModelValidation && areDynamicNFSFieldsValid) {
			this.model.brExecutor?.setFieldStates(this.model);
			if(this.args.showCloseConfirmation) {
				this.args.toggleShowActionConfirmation('close', "[data-test-id='close-button']");
			} else {
				yield this.closeTicket();
			}
		} else {
			this.propertyForm.triggerValidationFailure(this.model);
			this.toggleDisableNotification();
		}

		this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap[this.args.module]["closeTicket"] });
	}).drop()) closeAction;

	toggleDisableNotification() {
		this.disableNotification = false;
	}

	messageList() {
		return [
			{
				text: this.intl.t('fs.tickets.details.quick_actions.close_success_message')
			},
			{
				link: {
					text: this.intl.t('fs.tickets.details.quick_actions.view_ticket'),
					action: () => this.transitionTicketDetail(this.model.displayId)
				}
			}
		];
	}

	@action
	transitionTicketDetail(id) {
		return this.router.transitionTo('tickets.show.index', id);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.prevModelStatus = null;
	}
}
