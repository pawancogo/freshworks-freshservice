import {
	collection, create, isVisible, text, attribute
} from 'ember-cli-page-object';
import UsersGroupsSelectPageObject from 'freshservice/tests/pages/components/app-components/users-groups-select';

const SHIFT_DETAILS = {
	scope: '.oncall-responder-shift-details-container',
	showMore: {
		scope: '[data-test-id="oncall-shift-view-more"]',
		hover: ()=>{
			const element = document.querySelector('[data-test-id="oncall-shift-view-more"]');
			const event = new MouseEvent('mouseenter', { bubbles: true, cancelable: true });
			element.dispatchEvent(event);
		}
	},
	isShowMoreShiftsTooltipVisible: isVisible('.tippy-content'),
}

const RESPONDER_LIST = {
	list: collection('.responder-container', {
		icon: {
			scope: '.responder-icon'
		},
		name: {
			scope: '.responder-group h5'
		},
		details: {
			scope: '.responder-details'
		},
		status: {
			scope: '.ember-badge'
		},
		shiftDetails: {...SHIFT_DETAILS}
	})
};

export default create({
	scope: '.oncall-details-tab-container',
	assigneeHeader: {
		scope: '[data-test-id="assignee-header"]'
	},
	ticketAssignmentContainer: {
		scope: ".ticket-assignment-details",
		assigneeLabel: {
			scope: '[data-test-id="assignee-to-label"]'
		},
		groupAssigneeLabel: collection('[data-test-id="oncall-responder-field-label"]'),
		agentAssigneeLabel: collection('[data-test-id="oncall-responder-field-value"]'),
		shiftDetails:	{...SHIFT_DETAILS}
	},
	respondersHeader: {
		scope: '[data-test-id="responders-header"]'
	},
	addResponderList: {
		scope: '.responder-list',
		addResponderDropdown: {
			scope: '[data-test-id="add-responder-dropdown"]',
			error: text('.form-field--errors'),
			...UsersGroupsSelectPageObject
		},
		addResponderBtn: {
			scope: '[data-test-id="add-responder-btn"]',
		},
		isAddResponderBtnDisabled: attribute('disabled', '[data-test-id="add-responder-btn"]'),
	},
	...RESPONDER_LIST
});

