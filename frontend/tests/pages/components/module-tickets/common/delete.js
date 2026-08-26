import { create, isPresent, text, clickable } from 'ember-cli-page-object';

const restoreBtn = '[data-test-id="delete-restore-btn"]';
const deleteForeverBtn = '[data-test-id="delete-forever-btn"]';
const commonDeleteBtn = '[data-test-id="delete-common-btn"]';
const deleteBtn = '[data-test-id="delete-button"]';
const emptyTrash = '[data-test-id="delete-empty-trash"]';

export default create({
	restore: {
		isBtnPresent: isPresent(restoreBtn),
		text: text(restoreBtn),
		click: clickable(restoreBtn),
	},
	deleteForever: {
		isBtnPresent: isPresent(deleteForeverBtn),
		text: text(deleteForeverBtn),
		click: clickable(deleteForeverBtn),
	},
	commonDelete: {
		isBtnPresent: isPresent(commonDeleteBtn),
		text: text(commonDeleteBtn),
		click: clickable(commonDeleteBtn),
	},
	delete: {
		isBtnPresent: isPresent(deleteBtn),
		text: text(deleteBtn),
		click: clickable(deleteBtn),
	},
	emptyTrash: {
		isBtnPresent: isPresent(emptyTrash),
		text: text(emptyTrash),
		click: clickable(emptyTrash),
	}
});
