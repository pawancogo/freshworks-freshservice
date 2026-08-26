import {
	create,
	isVisible,
	clickable,
	text
} from 'ember-cli-page-object';

const filterTriggerBtn = '[data-test-id="devops-filter-dropdown-container"] .filter-btn';
const filterSecondChoice = '[data-test-id="devops-filter-dropdown-list"] .filter-choice:nth-child(2)';
const selectedFilter = '[data-test-id="devops-filter-dropdown-container"]  .filter-btn span.default-action';
const addNewTriggerBtn = '[data-test-id="devops-add-new-dropdown-container"] .add-new-btn';
const addNewFirstOption = '[data-test-id="devops-add-new-dropdown-list"] .btn-list-item:nth-child(1)';
const workItemSection = '[data-test-id="work-item-entity-section"]';
const prSection = '[data-test-id="pull-request-entity-section"]';
const dissociateBtn = '.card .dissociate-btn';
const dissciationPopup = '.confirmation-side-modal-content';
const dissociateConfirmBtn = '.confirmation-side-modal-content [data-test-id="cancel-confirmation-submit"]';
const dissociateCancelBtn = '.confirmation-side-modal-content [data-test-id="cancel-confirmation-cancel"]'

export default create({
	clickFilterTriggerBtn: clickable(filterTriggerBtn),
	clickFilterSecondChoice: clickable(filterSecondChoice),
	selectedFilterText: text(selectedFilter),
	clickAddNewTriggerBtn: clickable(addNewTriggerBtn),
	clickAddNewFirstOption: clickable(addNewFirstOption),
	isWorkItemSectionVisible: isVisible(workItemSection),
	isPullREquestSectionVisible: isVisible(prSection),
	clickDissociate: clickable(dissociateBtn),
	isdissciationPopupVisible: isVisible(dissciationPopup),
	clickConfirmInDissociatePopup: clickable(dissociateConfirmBtn),
	clickCancelInDissociatePopup: clickable(dissociateCancelBtn)
});
