import { set } from '@ember/object';
import { run } from '@ember/runloop';
import { isPresent } from '@ember/utils';
import { underscore } from '@ember/string';

import { scrollFieldToFocus } from "../common";
import { parseFieldsRecursive } from 'freshservice/utils/form-field-utils/common';
import { HTTP_STATUS_CODES } from "freshservice/constants/http-status-codes";

const triggerOpenPlanningFieldEditor = (field) => {
	const fieldEditorTrigger = document.querySelector(`#editor-trigger-${field.id}`);

	if (fieldEditorTrigger) {
		fieldEditorTrigger.click();
	} else {
		const planningFieldContainer = document.querySelector(`#planning-field-${field.id}`) || document.querySelector(`[data-id="planning-field-${field.id}"`);
		const fieldEditorForm = planningFieldContainer?.querySelector(`.planning-field-form-${field.id} .fr-element`);

		if(planningFieldContainer) {
			scrollFieldToFocus(planningFieldContainer, 110, 0, 'smooth');

			// have to wait till smooth scroll to view VQA ask, before focusing editor
			run.later(() => fieldEditorForm?.focus(), 500);
		}
	}
};

const handleScrollToInvalidNFSField = (containerClass) => {
	let errorField = document.querySelector(`${containerClass}.field-error.form-field--has-errors`);

	if (!errorField) return;

	scrollFieldToFocus(errorField, 110, 0, 'smooth');
}

const triggerScrollToTabContainer = (containerClass) => {
	const containerElement = document.querySelector(`.${containerClass}`);
	if(containerElement) {
		scrollFieldToFocus(containerElement, 150, 0, 'smooth');
	}
}

// Not using arrow function, as we want this to be garbage collected by the browser instance when the element is removed from the DOM
function addStickyClass(ev) {
	ev.currentTarget.classList.toggle('sticky-status', ev.detail.shouldToggle);
}

const attachStickyStatusEventCb = (moduleName, showSeparatorCb) => {
	handleStickyEvent(true);

	let QASubjectContainerSelector = `.${moduleName}-summary-and-actions .subject-text`;
	let statusTextContainerWidth = document.querySelector(QASubjectContainerSelector).offsetWidth;
	let statusTextWidth = document.querySelector(`${QASubjectContainerSelector} span`).offsetWidth;

	// If the length of the status text in the quick action bar is occupying at least 85% of the space, we should show a separator
	if(statusTextWidth >= (statusTextContainerWidth * 0.85)) showSeparatorCb?.();
}

function handleStickyEvent (isAdd) {
	const eventListener = isAdd ? 'addEventListener' : 'removeEventListener';
	document.querySelector('.tcpr-summary-and-actions')?.[eventListener]('sidebarStatusToggle', addStickyClass);
}

function handleScrollEvent(sidebarSelector, toggleStatusInHeaderListener, isAdd) {
	const eventListener = isAdd ? 'addEventListener' : 'removeEventListener';
	document.querySelector(sidebarSelector)?.[eventListener]('scroll', toggleStatusInHeaderListener, true);
}

function toggleStatusInHeaderCb(sidebarSelector, visibleIdentifierSelector, scrollElemTarget) {
	const top = (sel) =>  document.querySelector(sel)?.getBoundingClientRect()?.top || 0;

	const detail = { shouldToggle : top(visibleIdentifierSelector) < top(sidebarSelector) };
	const toggleEvent = new CustomEvent('sidebarStatusToggle', { detail });

	document.querySelector(scrollElemTarget)?.dispatchEvent(toggleEvent);
}

const handleAPIFailureResponse = (errResp, {shouldClearMsg, failMsgKey, customMsg, flashMessages, intl }) => {
	if(shouldClearMsg) {
		flashMessages.clearMessages();
	}

	if (errResp.errors?.[0].code === "access_denied" ||
		errResp.errors?.[0].status === HTTP_STATUS_CODES.Forbidden.toString()) {
		let failMsg = intl.t(failMsgKey);

		let messagesList = [
			{
				text: failMsg,
			},
		];

		customMsg && messagesList.unshift(customMsg);

		flashMessages.danger(null, { messages: messagesList, sticky: true });
	} else {
		flashMessages.danger(intl.t("fs.errors.something_went_wrong"));
	}
}

/*
* @description: Transform header to API format
*	props are stored in camel case in ember store, using this method to convert them all back to underscore format(API response format)
*/
const transformHeaderToAPIFormat = (header) => {
	const entry = header.toJSON();
	const newEntry = {};
	for (const key in entry) {
		const hasKey = Object.prototype.hasOwnProperty.call(entry, key);

		if (hasKey) {
			const newKey = underscore(key);
			newEntry[newKey] = entry[key];
		}
	}
	return newEntry;
}

const getMoreActionsConfig = ({permissions, isMultiWsMode, canViewTimeEntries, canShowCloseBtn, isDeletedEntity, isClosedEntity}) => {
	return {
			canAddTime: (canViewTimeEntries && permissions.canEdit),
			canRestore: (isDeletedEntity && permissions.canDelete),
			canDelForever: (isDeletedEntity && permissions.canDelete),
			canClose: (permissions.canEdit && !isClosedEntity && !isDeletedEntity && ((isPresent(canShowCloseBtn) ? canShowCloseBtn : true))),
			canDelete: (permissions.canDelete && !isDeletedEntity),
			canMove: (isMultiWsMode && !isDeletedEntity),
			canPrint: permissions.canView && !isDeletedEntity
	}
}

/**
 * For custom dropdown fields when the selected choice is removed by BR, but the selected value is present in the model. We can the set the model
 * values to null to prevent BR violation error from API
 * 
 * @param {Object} record - Snapshot record
 *
 */
function removeValueFromModelForRemovedChoicesFromDropdowns(record, json) {
	let nulliFiedData = { customFields: {} };

	if(isPresent(record?.form_schema)) {
		let dropdowns = ['power-select-field', 'power-select-dependent-field'];
		let fields = record.form_schema?.filter(x => !x.defaultField && dropdowns.includes(x.inputType)) || [];

		if(!fields.length) return;

		fields.forEach(field => {
			let modelValue = record.get(field.name);

			if(!isPresent(modelValue) || !field.editable || field.required || field.requiredForClosure) return;

				let hasSelectedChoice = field.getChoices.find(choice => (choice[field.optionValuePath] === modelValue));

				if(!hasSelectedChoice) {
					set(nulliFiedData, field.name, null);
					field.isNested && parseFieldsRecursive(field.fields, (f) => record.set(f.name, null));
				}
		});
	}

	json['custom_fields'] = { ...record.customFields, ...nulliFiedData.customFields };
}

export {
	triggerOpenPlanningFieldEditor,
	handleScrollToInvalidNFSField,
	triggerScrollToTabContainer,
	attachStickyStatusEventCb,
	handleStickyEvent,
	handleScrollEvent,
	toggleStatusInHeaderCb,
	handleAPIFailureResponse,
	transformHeaderToAPIFormat,
	getMoreActionsConfig,
	removeValueFromModelForRemovedChoicesFromDropdowns
}
