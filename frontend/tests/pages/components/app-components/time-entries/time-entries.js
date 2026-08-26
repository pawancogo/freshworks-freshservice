import {
	attribute, create, clickable, count, collection,
	fillable, isVisible, property, text, value
} from 'ember-cli-page-object';

const SELECTORS = {
	accordion: {
		icon: '#time-entries-widget .ui-accordion-item .ui-accordion-header-trigger .accordion-svg svg.time-entry-icon',
		title: '#time-entries-widget .ui-accordion-item .ui-accordion-header-trigger .accordion-title',
		totalTimeSpent: '#time-entries-widget .ui-accordion-item .ui-accordion-header-trigger .total-time-spent ',
		trigger: '#time-entries-widget .ui-accordion-item .ui-accordion-header-trigger',
		content: {
			emptyState: {
				text: '#time-entries-widget .ui-accordion-item .ui-accordion-panel-content .empty-text',
				addBtn: '#time-entries-widget .ui-accordion-item .ui-accordion-panel-content .add-time-btn',
			},
			validState: {
				totalTimeSection: {
					label: '#time-entries-widget .ui-accordion-item .ui-accordion-panel-content [data-test-id=total-time-label]',
					value: '#time-entries-widget .ui-accordion-item .ui-accordion-panel-content [data-test-id=total-time-spent]',
					addBtn: '#time-entries-widget .ui-accordion-item .ui-accordion-panel-content .add-time-btn',
				},
				list: {
					card: {
						el: '#time-entries-widget .ui-accordion-item .ui-accordion-panel-content .time-entry-list .time-entry-content-container',

						// Top
						runningState: '[data-test-id="timer-state-running"]',
						timeSpent: '[data-test-id="time-spent-value"]',
						billableTag: '[data-test-id="billable-tag"]',

						// Mid
						actionBtns: {
							el: '[data-test-id="time-entry-action-btns"]',
							stopBtn: '[data-test-id="time-entry-stop-btn"]',
							startBtn: '[data-test-id="time-entry-start-btn"]',
							editBtn: '[data-test-id="time-entry-edit-btn"]',
							deleteBtn: '[data-test-id="time-entry-delete-btn"]',
							viewDetailsBtn: '[data-test-id="time-entry-view-details-btn"]' // Model = archived
						},

						// Bottom
						agentDetails: {
							avatar: '[data-test-id="time-entry-agent-details"] .avatar-container .avatar__icon',
							agentName: '[data-test-id="time-entry-agent-details"] .details-container .agent-name',
							executedOn: '[data-test-id="time-entry-agent-details"] .details-container .executed-on',
						},
						note: {
							el: '[data-test-id="time-entry-note"] .view-more-body'
						}
					},
					infinityLoader: '[data-test-infinity-loader]'
				},
				deleteConfirmationModal: {
					el: '.ember-modal-dialog.delete-modal',
					text: '.ember-modal-dialog.delete-modal [data-test-id="ui-modal-body"]',
					deleteBtn: '.ember-modal-dialog.delete-modal [data-test-id="modal-submit"]'
				},
				formModal: {
					el: '.ember-modal-dialog.time-entry-form-modal',
					title: '.ember-modal-dialog.time-entry-form-modal .ember-modal-header h2',
					taskDd: '.ember-modal-dialog.time-entry-form-modal .time-entry-form [data-test-field-name="task"] .ember-basic-dropdown',
					firstTaskDdOption: '.ember-modal-dialog.time-entry-form-modal .time-entry-form [data-test-field-name="task"] .ember-basic-dropdown ul.ember-power-select-options li[data-option-index="0"]',
					agentDd: '.ember-modal-dialog.time-entry-form-modal .time-entry-form [data-test-field-name="agentId"] .ember-basic-dropdown-trigger',
					hoursInput: '.ember-modal-dialog.time-entry-form-modal .time-entry-form [data-test-field-name="timeSpent"] input[type=text]',
					billableCb: '.ember-modal-dialog.time-entry-form-modal .time-entry-form [data-test-field-name="billable"] input[type=checkbox]',
					noteTextArea: '.ember-modal-dialog.time-entry-form-modal .time-entry-form [data-test-field-name="note"] textarea',
					customCb: '.ember-modal-dialog.time-entry-form-modal .time-entry-form [data-test-field-name="customFields.custom_cb_1"] input[type=checkbox]',
					customCbError: '.ember-modal-dialog.time-entry-form-modal .time-entry-form [data-test-field-name="customFields.custom_cb_1"] .form-field--errors',
					executedAtDateInput: '.ember-modal-dialog.time-entry-form-modal .time-entry-form [data-test-field-name="executedAt"] input[type=text]',
					submitButton: '[data-test-time-entry-form-modal-submit]',
					allFields: '.ember-modal-dialog.time-entry-form-modal .form-field',
					disabledInputs: '.ember-modal-dialog.time-entry-form-modal .form-field input[disabled]',
					disabledTextAreas: '.ember-modal-dialog.time-entry-form-modal .form-field textarea[disabled]',
					disabledDropdowns: '.ember-modal-dialog.time-entry-form-modal .form-field > .ember-basic-dropdown > .ember-basic-dropdown-trigger[aria-disabled=true]'
				}
			}
		}
	},
	reactWidget : {
		container: '[data-test-id="advanced-time-entries-widget"] #time-entries-widget',
	}
};

export default create({
  // visible
	isAccordionVisible: isVisible(SELECTORS.accordion.trigger),
	hasAccordionIcon: isVisible(SELECTORS.accordion.icon),
	accordionTitle: text(SELECTORS.accordion.title),
	accordionTotalTimeSpent: text(SELECTORS.accordion.totalTimeSpent),
	isAccordionTotalTimeSpentVisible: isVisible(SELECTORS.accordion.totalTimeSpent),

	toggleAccordion: clickable(SELECTORS.accordion.trigger),

	accordionContent: {
		emptyState: {
			text: text(SELECTORS.accordion.content.emptyState.text),
			addBtnText: text(SELECTORS.accordion.content.emptyState.addBtn),
			clickAddBtn: clickable(SELECTORS.accordion.content.emptyState.addBtn)
		},
		validState: {
			totalTimeSection: {
				label: text(SELECTORS.accordion.content.validState.totalTimeSection.label),
				value: text(SELECTORS.accordion.content.validState.totalTimeSection.value),
				hasAddBtn: isVisible(SELECTORS.accordion.content.validState.totalTimeSection.addBtn),
				isAddBtnDisabled: attribute('disabled', SELECTORS.accordion.content.validState.totalTimeSection.addBtn),
			},
			list: {
				count: count(SELECTORS.accordion.content.validState.list.card.el),
				cards: collection(SELECTORS.accordion.content.validState.list.card.el, {
					totalTimeSpent: text(SELECTORS.accordion.content.validState.list.card.timeSpent),
					isRunning: isVisible(SELECTORS.accordion.content.validState.list.card.runningState),
					hasBillableTag: isVisible(SELECTORS.accordion.content.validState.list.card.billableTag),
					hasActionBtns: isVisible(SELECTORS.accordion.content.validState.list.card.actionBtns.el),
					numActionBtns: count(SELECTORS.accordion.content.validState.list.card.actionBtns.el + ' button.time-entry-action'),
					actionBtns: {
						hasStopBtn: isVisible(SELECTORS.accordion.content.validState.list.card.actionBtns.stopBtn),
						clickStop: clickable(SELECTORS.accordion.content.validState.list.card.actionBtns.stopBtn),

						hasStartBtn: isVisible(SELECTORS.accordion.content.validState.list.card.actionBtns.startBtn),
						clickStart: clickable(SELECTORS.accordion.content.validState.list.card.actionBtns.startBtn),

						clickEdit: clickable(SELECTORS.accordion.content.validState.list.card.actionBtns.editBtn),

						hasDeleteBtn: isVisible(SELECTORS.accordion.content.validState.list.card.actionBtns.deleteBtn),
						clickDelete: clickable(SELECTORS.accordion.content.validState.list.card.actionBtns.deleteBtn),

						hasViewDetailsBtn: isVisible(SELECTORS.accordion.content.validState.list.card.actionBtns.viewDetailsBtn),
						clickViewDetailsBtn: clickable(SELECTORS.accordion.content.validState.list.card.actionBtns.viewDetailsBtn)
					},
					hasAgentAvatar: isVisible(SELECTORS.accordion.content.validState.list.card.agentDetails.avatar),
					agentName: text(SELECTORS.accordion.content.validState.list.card.agentDetails.agentName),
					executedOn: text(SELECTORS.accordion.content.validState.list.card.agentDetails.executedOn),
					note: text(SELECTORS.accordion.content.validState.list.card.note.el)
				}),
				isInfinityLoaderVisible: isVisible(SELECTORS.accordion.content.validState.list.infinityLoader)
			},
			formModal: {
				isVisible: isVisible(SELECTORS.accordion.content.validState.formModal.el),
				title: text(SELECTORS.accordion.content.validState.formModal.title),
				form: {
					isTaskFieldVisible: isVisible(SELECTORS.accordion.content.validState.formModal.taskDd),
					clickTaskDd: clickable(SELECTORS.accordion.content.validState.formModal.taskDd + ' .ember-basic-dropdown-trigger'),
					selectFirstChoiceFromTaskDd: clickable(SELECTORS.accordion.content.validState.formModal.firstTaskDdOption),
					agentDdValue: text(SELECTORS.accordion.content.validState.formModal.agentDd),
					agentDdDisabledState: attribute('aria-disabled', SELECTORS.accordion.content.validState.formModal.agentDd),
					hoursValue: value(SELECTORS.accordion.content.validState.formModal.hoursInput),
					fillHours: fillable(SELECTORS.accordion.content.validState.formModal.hoursInput),
					isBillableCbChecked: property('checked', SELECTORS.accordion.content.validState.formModal.billableCb),
					isCustomCbChecked: property('checked', SELECTORS.accordion.content.validState.formModal.customCb),
					hasCustomCbFieldError: text(SELECTORS.accordion.content.validState.formModal.customCbError),
					noteValue: value(SELECTORS.accordion.content.validState.formModal.noteTextArea),
					clickBillableCb: clickable(SELECTORS.accordion.content.validState.formModal.billableCb),
					clickCustomCb: clickable(SELECTORS.accordion.content.validState.formModal.customCb),
					fillNote: fillable(SELECTORS.accordion.content.validState.formModal.noteTextArea),
					executedAtDateValue: value(SELECTORS.accordion.content.validState.formModal.executedAtDateInput),
					clickSubmit: clickable(SELECTORS.accordion.content.validState.formModal.submitButton),
					numAllFields: count(SELECTORS.accordion.content.validState.formModal.allFields),
					numDisabledInputs: count(SELECTORS.accordion.content.validState.formModal.disabledInputs),
					numDisabledTextarea: count(SELECTORS.accordion.content.validState.formModal.disabledTextAreas),
					numDisabledDropdowns: count(SELECTORS.accordion.content.validState.formModal.disabledDropdowns),
				}
			},
			deleteConfirmationModal: {
				isVisible: isVisible(SELECTORS.accordion.content.validState.deleteConfirmationModal.el),
				text: text(SELECTORS.accordion.content.validState.deleteConfirmationModal.text),
				clickDeleteBtn: clickable(SELECTORS.accordion.content.validState.deleteConfirmationModal.deleteBtn)
			}
		}
	},
	isReactWidgetVisible: isVisible(SELECTORS.reactWidget.container),
});