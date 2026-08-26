import {attribute, clickable, collection, create, isVisible, text, focusable} from "ember-cli-page-object";
import { triggerEvent } from "@ember/test-helpers";

export default create({
	scope: '.bulk-actions-modal',
	isTitleVisible: isVisible('[data-test-id="title"]'),
	isSubtitleVisible: isVisible('[data-test-id="subtitle"]'),
	isAddReplyCheckboxVisible: isVisible('[data-test-field-name="replyEnabled"]'),
	isBulkReplyFormVisible: isVisible('[data-test-id="bulk-reply-form"]'),
	isCannedResponseVisible: isVisible('[data-test-id="bulk-response"]'),
	ticketCount: text('[data-test-id="item-count"]'),
	dynamicForm: {
			scope: '[data-test-id="bulk-form-field"] .fieldset-wrapper',
			bulkFormFields: collection('.form-field', {
					labelName: attribute('data-test-field-name'),
			}),
	},
	checkReplyEnabled: clickable('[data-test-field-name="replyEnabled"] label'),
	clickInsertCannedResponseBtn: clickable('[data-test-id="insert-response-btn"]'),
	replyNote: { scope: '[data-test-field-name="replyNote"] .fr-element' },
	focusReplyNote: focusable('[data-test-field-name="replyNote"] .fr-element'),
	isReplyNoteErrorVisible: { scope: '[data-test-field-name="reply-model-errors"]' },
	attachments: {
			scope: '[data-test-id="article-form-attached-files"]',
			list: collection(' [data-test-id="attached-file"]', {
					deleteFile: clickable('.delete-file')
			}),
			async addAttachment(fileName, type) {
					await triggerEvent('input#attach_file', 'change', { files: [new File([fileName], fileName, { type: type })] });
			}
	},
	clickSubmit: clickable('[data-test-id="bulk-form-submit"]')
})
