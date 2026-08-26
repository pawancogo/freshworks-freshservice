import {
	create, collection, fillable, hasClass, 
	property, clickable, isVisible, text
} from 'ember-cli-page-object';

const selectors = {
	jiraAccordion : '[data-test-id=jira-collapsible]',
	jiraAccordionTrigger : '[data-test-id=ui-accordion-trigger]',
	linkButton : '[data-test-id=btn-jira-integration]',
	unlinkButton : '[data-test-id=unlink-jira-btn]',
	deleteButton : '[data-test-id=delete-jira-btn]',
	createIssueRdButton : '[data-test-id=create-issue-radio-btn]',
	linkExistingIssueRdButton : '[data-test-id=link-issue-radio-btn]',
	linkForm : '[data-test-id=jira-link-form]',
	jiraCreateForm : '[data-test-id=jira-create-form]',
	createFormProjectDd : '[data-test-id=jira-createform-project]',
	createFormIssueTypeDd : '[data-test-id=jira-createform-task]',
	createFormFields : '[data-test-id=jira-create-form] .form-field',
	linkIssueSideModalFormSubmit : '[data-test-id=jira-link-submit-btn]',
	noIssueLinkedContainer : '.jira-no-issue-linked',
	noIssueLinkedTitle : '.jira-no-issue-linked [data-test-id=no-issue-linked-text]',
	noIssueLinkedDesc : '.jira-no-issue-linked .sub-title.info',
	linkedIssueContainer : '[data-test-id=jira-collapsible] .linked-issue',
	linkedIssueMissingMessage : '.linked-issue .linked-issue-missing-message',
	linkedIssueTitle : '.linked-issue .title a',
	linkedIssueSubject : '.linked-issue .jira-subject',
	linkedIssueType : '[data-test-id=jira-issue-type-value]',
	linkedIssueStatus : '[data-test-id=jira-issue-status-value]',
	linkedIssueCreatedDate : '[data-test-id=jira-issue-createdon-value]',
	struckThruItems : '.linked-issue .strike-through',
	createFormSubject : '[data-test-field-name=summary] input[type=text]',
	createFormDescription : '[data-test-field-name=description] input[type=text]',
	createFormLabel : '[data-test-field-name="customfield_10118"] input',
	createCustomField :  '[data-test-field-name="customfield_10112"] input',
	createFormErrors : '.form-field .form-field--errors',
	linkFormContainer : '[data-test-field-name=linkIssue]',
	linkFormProjectIdField : '[data-test-field-name=linkIssue] input[type=text]',
	linkFormError : '[formserv-field-name="linkIssue"] + .error',
	maxLengthValidation : '[data-test-field-name="summary"] .form-field--errors',
	summaryInputField : '[data-test-field-name="summary"] input',
	maxLengthValidationCustom : '[data-test-field-name="customfield_10118"] .form-field--errors'
}

const page =  create({
	accordionIsVisible: isVisible(selectors.jiraAccordion),
	toggleAccordion: clickable(selectors.jiraAccordionTrigger),
	noLinkedIssueAccordionContent: {
		isVisible: isVisible(selectors.noIssueLinkedContainer),
		isLinkIssueBtnVisible: isVisible(selectors.linkButton),
		text: {
			title: text(selectors.noIssueLinkedTitle),
			description: text(selectors.noIssueLinkedDesc)
		}
	},
	linkedIssueAccordionContent: {
		isVisible: isVisible(selectors.linkedIssueContainer),
		missingInJiraMessage: text(selectors.linkedIssueMissingMessage),
		text: {
			title: text(selectors.linkedIssueTitle),
			isTitleStruckThru : hasClass('strike-through', '.linked-issue .title'),
			subject: text(selectors.linkedIssueSubject),
			type : text(selectors.linkedIssueType),
			status: text(selectors.linkedIssueStatus),
			createdDate: text(selectors.linkedIssueCreatedDate),
			struckThruItems: collection(selectors.struckThruItems)
		},
		buttons: {
			isUnlinkVisible: isVisible(selectors.unlinkButton),
			clickUnlink: clickable(selectors.unlinkButton),
			isDeleteFromJiraVisible: isVisible(selectors.deleteButton),
			clickDelete: clickable(selectors.deleteButton)
		}
	},
	createNewIssueRdButtonIsVisible: isVisible(selectors.createIssueRdButton),
	isCreateNewIssueRdButtonChecked: property('checked', selectors.createIssueRdButton),
	linkExistingIssueRdButtonIsVisible: isVisible(selectors.linkExistingIssueRdButton),
	createForm: {
		isVisible: isVisible(selectors.jiraCreateForm),
		isProjectDdVisible: isVisible(selectors.createFormProjectDd),
		isIssueTypeDdVisible: isVisible(selectors.createFormIssueTypeDd),
		formFields: collection(selectors.createFormFields),
		fillSubject: fillable(selectors.createFormSubject),
		fillDescription: fillable(selectors.createFormDescription),
		fillLabel: fillable(selectors.createFormLabel),
		fillCustom: fillable(selectors.createCustomField),
		errors: collection(selectors.createFormErrors)
	},
	linkExistingIssueForm: {
		isVisible: isVisible(selectors.linkForm),
		isIssueIdTextFieldVisible: isVisible(selectors.linkFormContainer),
		fillTextValue: fillable(selectors.linkFormProjectIdField),
		hasError: isVisible(selectors.linkFormError),
		errorText: text(selectors.linkFormError)
	},
	clickLinkIssue: clickable(selectors.linkButton), // `Link issue` btn in JIRA accordion
	clickCreateIssueRadioBtn: clickable(selectors.createIssueRdButton),
	clickLinkIssueRadioBtn: clickable(selectors.linkExistingIssueRdButton),
	clickLinkIssueSideModalFormSubmit: clickable(selectors.linkIssueSideModalFormSubmit)
});

export {page, selectors}