import { deepCloneNestedObject } from 'freshservice/utils/common';
import { handleFormSubmitFailure, handleLifecycleRulesError } from 'freshservice/utils/form-field-utils/common';
import constructBusinessRuleErrorMessage from 'freshservice/utils/handle-business-rule-errors';
import { APPROVAL_STATUS_KEY, PLACEHOLDER_EXCLUDED_TICKET_FORM_FIELDS, DYNAMIC_PLACEHOLDERS_DROPDOWN_TICKET_FORM_FIELDS } from 'freshservice/constants/ticket';

/**
 * handleTicketFormSubmitFailure
 *
 * @description
 * 	 - Shows appropriate flash messages based on the error response.
 * 	 - Handles closure rules, business rules, 500, 403, 400 API errors.
 *   - Used for handling form submit API errors in property form, send and set as form, quick action's close in details page.
 *
 * @param {object} options
 * @param {object} options.flashMessages - flashMessages service
 * @param {object} options.intl - intl service
 * @param {string} options.statusName - current model's status name
 * @param {object} options.errorResponse - contains array of API errors from BE
 * @param {object} options.formFieldsHash - form fields in hash format
 * @param {function} options.closureRuleNavigation - used to navigate to respective modules for closure rule errors.
 * @param {string} options.moduleName - tcpr singular module name for translation references
 * @param {function} options.changeLifecycleNavigation - used to navigate to respective modules for change lifecycle errors.
 * @param {array} options.dynamicNFSFields - dynamic non form schema fields
 * @returns {void}
 */
const handleTicketFormSubmitFailure = function (options) {
	let {
		flashMessages, intl, errorResponse, statusName = '',
		formFieldsHash = {}, closureRuleNavigation = null,
		moduleName = 'ticket', changeLifecycleNavigation = null,
		dynamicNFSFields = []
	} = options;
	const error = errorResponse?.errors ? errorResponse.errors[0] : {};
	const code = error?.detail?.code;

	if (code === 'violated_closure_rules') {
		_handleClosureRulesError(errorResponse, statusName, closureRuleNavigation, intl, flashMessages, moduleName);
	} else if (code === 'violated_business_rules') {
		_handleBusinessRulesError(errorResponse, formFieldsHash, flashMessages, intl, dynamicNFSFields);
	} else if (code === 'violated_change_lifecycle') {
		handleLifecycleRulesError(errorResponse, flashMessages, intl, changeLifecycleNavigation, moduleName);
	}
	else {
		handleFormSubmitFailure(flashMessages, intl, errorResponse, formFieldsHash);
	}
}

// To handle the promote demote api failure
const handlePromoteDemoteApiFailure = function(flashMessages, errorResponse) {
	flashMessages.clearMessages();
	const error = errorResponse?.errors ? errorResponse.errors[0] : {};
	const errorMsg = error?.detail?.message;
	const flashMessageOptions = { destroyOnClick: false};
	flashMessages.danger(errorMsg, flashMessageOptions);
}

function _handleClosureRulesError(errorResponse, statusName, closureRuleNavigation, intl, flashMessages, moduleName) {
	flashMessages.clearMessages();
	let errorKeys = Object.keys(errorResponse.errors[0].detail.description);
	if (errorKeys.length) {
		let messagesList = [];

		errorKeys.forEach((errorKey) => {
			messagesList.push({
				link: {
					text: `${intl.t(`fs.${moduleName}s.errors.${moduleName}_closure_code.${errorKey}`)}`,
					action: closureRuleNavigation?.bind(this, errorKey)
				}
			});
		});

		flashMessages.danger({
			text: intl.t(`fs.${moduleName}s.errors.violated_closure_multiple_rules_by_status`,
				{ status: statusName })
		}, {
			messages: messagesList,
			renderAsList: true,
			destroyOnClick: false,
			classForLi: 'bullet',
			htmlSafe: true,
			sticky: true
		});
	}
}

function _handleBusinessRulesError(errorResponse, formFieldsHash, flashMessages, intl, dynamicNFSFields) {
	flashMessages.clearMessages();
	let errorMsg = constructBusinessRuleErrorMessage(errorResponse.errors[0].detail, intl, formFieldsHash, dynamicNFSFields);
	flashMessages.danger(errorMsg, { destroyOnClick: false, sticky: true });
}

function getFroalaVisiblePopup(froalaEditorInstance) {
	return froalaEditorInstance?.editor?.popups?.areVisible?.();
}

function closeAllFroalaPopup(froalaEditorInstance) {
	froalaEditorInstance?.editor?.popups?.hideAll?.();
}

function executeBROnApprovalStatusChange(model) {
	if(model?.brExecutor) {
		model.brExecutor.services.currentEntity = deepCloneNestedObject(model);
		model.brExecutor.execute(model.brExecutor.formSchema, model, APPROVAL_STATUS_KEY);
	}
}

/**
 * -> Get transformed child tickets payload
 * @param {*} childTickets -> childTickets data
 * @param {*} agentsGroups -> service
 */
 const transformRelatedTicketsData = (childTickets, agentsGroups) => {
	return childTickets.map((childTicket) => {
		let responderName = '';
		if (childTicket.responder_id) {
			responderName = agentsGroups.agents?.find(agent => parseInt(agent.id) === childTicket.responder_id)?.name;
		}
		return {
			id: childTicket.id,
			archived: childTicket.archived,
			humanDisplayId: childTicket.human_display_id,
			subject: childTicket.subject,
			dueBy: childTicket.due_by,
			requester: childTicket.requester,
			status: childTicket.status,
			priority: childTicket.priority,
			state: childTicket.state,
			createdAt: childTicket.created_at,
			workspaceId: childTicket.workspace_id,
			responderName: responderName,
			slaPaused: childTicket.status_stop_sla_timer,
			predecessorTicket: childTicket.predecessor_ticket
		};
	});
};

/**
 * -> Get all ticket form fields dynamic placeholders
 * @param {*} intl -> service
 * @param {*} ticketFormFields -> ticket form fields data to create placeholders
 */

 const getTicketFormFieldsPlaceholders = (ticketFormFields, intl) => {
	ticketFormFields = ticketFormFields.filter((placeholder) => !PLACEHOLDER_EXCLUDED_TICKET_FORM_FIELDS.includes(placeholder.name));
	if (ticketFormFields?.length) {
		const isFieldInArray = (fieldName) => {
			return DYNAMIC_PLACEHOLDERS_DROPDOWN_TICKET_FORM_FIELDS.some(
				(field) => field.name === fieldName
			);
		};

		return {
			name: 'ticket_fields',
			label: intl.t('fs.common.placeholder.nav_tabs.ticket_fields'),
			placeholders: ticketFormFields.map((field) => {
				/*
				 * Appending the _def suffix to the field name for dynamic placeholders
				 * because changes to the ticket form fields API cannot be made from the backend.
				*/
        const fieldName = isFieldInArray(field.name) ? `${field.name}_def` : field.name;
				return {
					name: field.name,
					label: field.label,
					lookupConfig: field?.lookupConfig,
					nestedFields: field?.nestedFields,
					value: `{{ticket.${/cf_(.*)/.exec(fieldName)?.[1] || fieldName}}}`
				}
			})
		}
	}
}

/**
 * Generates a URL link to a user's profile or client page based on the given conditions.
 *
 * @param {Object} model - The data model containing workspace and requester information.
 * @param {string|number} userId - The ID of the user for whom the link is generated.
 * @param {boolean} isPrimaryContactColumn - A flag indicating if the current column is for primary contact.
 * @param {Object} router - Router instance used to generate URLs.
 * @returns {string|null} - Returns a URL string if conditions are met, otherwise null.
 */
const getUserLink = (model, userId, isPrimaryContactColumn, router, currentAccount) => {
	const clientId = model?.workspaceId;
	const options = {
			queryParams: {
					current_tab: 'contacts',
					selected_item: userId,
			},
	};
	
	return isPrimaryContactColumn
			? null
			: ((!currentAccount.msp || model?.requester?.helpdeskAgent)
			? `/users/${userId}`
			: clientId && router?.urlFor('clients.show', clientId, options));
}

export {
	handleTicketFormSubmitFailure,
	handlePromoteDemoteApiFailure,
	getFroalaVisiblePopup,
	closeAllFroalaPopup,
	executeBROnApprovalStatusChange,
	transformRelatedTicketsData,
	getTicketFormFieldsPlaceholders,
	getUserLink
}
