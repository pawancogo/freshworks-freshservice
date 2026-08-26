import { clickable, hasClass, triggerable, property, text, collection, create, isPresent, attribute } from 'ember-cli-page-object';

const myTemplateTabId = '#tab_custom_templates';
const prebuildTemplateTabId = '#tab_prebuilt_templates';
const templateNameSelector = '.template-name';
const templateDescSelector = '.template-description';
const templateEmptyDescSelector = '.empty-description';
const btnGhost = '.btn.btn-ghost';
const btnPrimary = '.btn.btn-primary';

export default create({
 isFormPresent: isPresent('[data-test-id="project-new-form"]'),
 formTitle: text('.project-create-header-section .heading'),
 businessProjectCategory: isPresent('[data-test-field-name="projectCategory-business"]'),
 businessProjectCategoryInfo: text('[data-test-field-name="projectCategory-business"] p'),
 projectTemplateSelectionLabel: text('[data-test-id="new-page-template-field"]>label'),
 templateSelectionOptions: collection('[data-test-id="new-page-template-field"] .template-view-container',{
	 option: text('label', { at: 0 }),
 }),
 fromTemplateRadio: clickable('#new-template-project'),
 isFromTemplateRadioChecked: property('checked', '#new-template-project'),
 blankTemplateRadio: clickable('#new-blank-project'),
 isBlankTemplateRadioChecked: property('checked', '#new-blank-project'),
 isTemplateSliderPresent: isPresent('.project-templates-slider'),
 changeTemplateBtn: {
	 scope: '[data-test-id="change-selected-template"]',
	 isPresent: isPresent(''),
	 click: clickable('')
 },
 templateSlider: {
	scope: '.project-templates-slider',
	isPrebuiltTemplateTabPresent: isPresent(prebuildTemplateTabId),
	isMyTemplateTabPresent: isPresent(myTemplateTabId),
	prebuiltTemplatTabClick: clickable(prebuildTemplateTabId),
	myTemplateTabClick: clickable(myTemplateTabId),
	myTemplateEmptyMesssage: text('[data-test-id="project-custom-templates-modal"]'),
	isMyTemplateTabActive: hasClass('active', myTemplateTabId),
	isPrebuildTemplateTabActive: hasClass('active', prebuildTemplateTabId),
	isCloseBtnPresent: isPresent('[data-test-id="ember-modal-close"]'),
	closeBtnClick: clickable('[data-test-id="ember-modal-close"]'),
	closeBtn: {
		scope: '[data-test-id="ember-modal-close"]',
		isPresent: isPresent(''),
		click: clickable('')
	}
 },
 templateCards: collection('.custom-template-card.card', {
	 mouseover: triggerable('mouseover', ''),
	 mouseenter: triggerable('mouseenter', ''),
	 exploreBtnLabel: text(btnGhost),
	 exploreBtnHref: attribute('href', btnGhost),
	 exploreBtnClick: clickable(btnGhost),
	 useBtnLabel: text(btnPrimary),
	 useBtnClick: clickable(btnPrimary),
	 templateName: text(templateNameSelector),
	 templateDesc: text(templateDescSelector),
	 isTemplateDescPresent: isPresent(templateDescSelector),
	 emptyDesc: text(templateEmptyDescSelector)
 }),
 formSelectedTemplate: {
	 scope: '[data-test-id="selected-template"]',
	 isPresent: isPresent(''),
	 templateName: text(templateNameSelector),
	 templateDesc: text(templateDescSelector),
	 isTemplateDescPresent: isPresent(templateDescSelector),
	 emptyDesc: text(templateEmptyDescSelector)
 },
 departmentList: collection('.ui-accordion-item', {
	accordion: {
		 scope: '.ui-accordion-header',
		 name: text(''),
		 isExpanded: isPresent('[aria-expanded="true"]'),
		 toggle: clickable('.ui-accordion-header-trigger'),
	 },
	prebuilTemplateCards: collection('.prebuilt-template-card.card',{
		mouseover: triggerable('mouseover', ''),
		mouseenter: triggerable('mouseenter', ''),
		previewBtnLabel: text(btnGhost),
		previewBtnClick: clickable(btnGhost),
		useBtnLabel: text(btnPrimary),
		useBtnClick: clickable(btnPrimary)
	})
 }),
 templatePreviewModal: {
	scope: '.ember-modal-body',
	title: text('.template-title'),
	description: text('.content-info'),
	renderFeatureList: collection('.config-checklist li', {
		name: text('.checklist-item')
	}),
	backBtnLabel: text('[data-test-id="template-card-preview-back"]'),
	backBtnClick: clickable('[data-test-id="template-card-preview-back"]'),
	saveBtnLabel: text('[data-test-id="template-preview-save"]'),
	saveBtnClick: clickable('[data-test-id="template-preview-save"]'),
 },
 openTemplateSearchDropdown: clickable('[data-test-field-name="templateProjectId"] .ember-power-select-trigger')
})
