import { create, isVisible, clickable, collection, text, hasClass, fillable } from 'ember-cli-page-object';

export default create({
	isReceiveBtnVisible: isVisible('[data-test-id=po-receive-btn]'),
	openReceiveModal: clickable('[data-test-id=po-receive-btn]'),
	toggleReceiveModal: clickable('[data-test-id=po-receive-btn]'),
	receiveModal: {
		scope: '.po-receive-modal-wrap',
		title: text('#modal-title'),
		isItemTableVisible: isVisible('[data-test-id=po-receive-table]'),
		itemTableHeadings: collection('[data-test-id=po-receive-table] .lt-head .lt-column'),
		itemTableRows: collection('[data-test-id=po-receive-table] .lt-row', {
			cells: collection('.lt-cell'),
		}),
		receivedFields: collection('[data-test-id^=po-received-field-]', {
			isDisabled: hasClass('disabled', ''),
			fillIn: fillable(''),
		}),
		submitError: text('[data-test-id=po-submit-error]'),
		submit: clickable('[data-test-id=modal-submit]'),
		cancel: clickable('[data-test-id="modal-cancel"]'),
		close: clickable('[data-test-id="modal-cancel"]'),
		fillReceivedField: function(index, value) {
			return this.receivedFields[index].fillIn(value);
		},
	},
	conformationModal: {
		scope: '.receive-all-confirm-modal',
		title: text('[data-test-id=received-confirmation-title]'),
		body: text('[data-test-id=received-confirmation-body]'),
		clickCloseIcon: clickable('[data-test-id=confirm-modal-close-icon]'),
	},
});
