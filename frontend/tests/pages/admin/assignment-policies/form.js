import {
	create,
	fillable,
	clickable,
	text,
	isVisible,
	value,
	collection,
	attribute,
} from 'ember-cli-page-object';

export default create({
	title: text('.title'),
	nameInput: fillable('.policy-name-input'),
	nameText: value('.policy-name-input'),
	descText: value('.desc-input'),
	addDescButton: clickable('.add-desc-btn'),
	descriptionInput: fillable('.desc-input'),
	saveButton: {
		scope: '.btn-primary',
		click: clickable(),
		isVisible: isVisible(),
	},
	cancelButton: {
		scope: '.btn:not(.btn-primary)',
		click: clickable(),
	},
	loadingSpinner: {
		scope: '[data-test-loading-spinner]',
		isVisible: isVisible(),
	},
	filterAddbtn: clickable('[data-test-id="add-condition"]'),
	clickFirstOption: clickable('.ember-power-select-option:first'),
	triggerDropdown: clickable('.ember-power-select-trigger'),
	clickLoadToggle: clickable('.load-toggle input'),
	clickSkillToggle: clickable('.skill-toggle input'),
	skillToggle: {
		scope: '.skill-toggle',
		isVisible: isVisible(),
		isDisabled: isVisible('input[disabled]'),
	},
	dragHandles: collection('.btn-drag.handle', {
		isVisible: isVisible(),
		disabled: attribute('disabled'),
	}),
	gotoButton: {
		scope: '.goto-btn',
		isVisible: isVisible(),
		click: clickable(),
	},
	settingWrp: collection('.setting-wrp', {
        isVisible: isVisible(),
    }),
	clickManageSkill: clickable('.btn-link.manage-btn'),
	manageSkillSlider: isVisible('.manage-skills-list-dialog'),
	filterFieldErrorMsg: isVisible('.condition-filter-section .error-label'),
	clickAllAgents: clickable('.radio-field.all-agents input'),
	clickDltFieldRow: clickable('.btn-delete-condition'),
	clickParentFieldBackBtn: clickable('.back-to-parent-field-options.btn'),
	clickSelectedField: clickable('[data-test-id="textfeild-multiselect-container"] button[data-test-id="textfeild-multiselect-pill"]'),
	clickManageSettingsBtn: clickable('.manage-section .setting-box:first-child .manage-btn'),
	isSettingsModalOpen: isVisible('.manage-setting-modal'),
	emptyConditionError: {
		scope: '[data-test-id="empty-condition-error"]',
		isVisible: isVisible()
	},
	previewPolicyBtn: clickable('[data-test-id="preview-policy-btn"]'),
	isPolicyPreviewOpen: isVisible('.preview-policy-modal'),
	disabledConditionFilterSection: isVisible('.condition-filter-section.disabled-section'),
	deactivatedPolicyBanner: isVisible('.no-edit-msg')
});
