import {
	create,
	collection,
	triggerable
} from 'ember-cli-page-object';

const deleteConfirmationModal = create({
	scope: '.ember-modal-confirm',
	confirm: {
		scope: '[data-test-id="modal-submit"]'
	},
	dismiss: {
		scope: '[data-test-id="modal-cancel"]'
	}
});

const serviceDeleteModal = create({
	scope: '.service-delete-modal',
	confirm: {
		scope: '[data-test-id="service-delete-btn"]'
	},
	dismiss: {
		scope: '[data-test-id="modal-cancel"]'
	},
	integrations: collection('.integration-tile'),
	scrollableBody: triggerable('scroll', '.ember-modal-body'),
	body: {
		scope: '.ember-modal-body'
	}
});

export {
	serviceDeleteModal,
	deleteConfirmationModal
}
