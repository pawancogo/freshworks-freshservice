import { create, collection } from 'ember-cli-page-object';

const modalConfirmFooterButtons = {
	scope: '.ember-modal-footer',
	confirm: {
		scope: '[data-test-id="modal-submit"]'
	},
	cancel: {
		scope: '[data-test-id="modal-cancel"]'
	}
};

const serviceAssociationModal = create({
	scope: '.service-map-exiting-mtool',
	footer: modalConfirmFooterButtons,
	mapAssociation: collection('[name="map-integration"]'),
	serviceAlert: {
		scope: '[data-test-id="fs-alert-id"]',
		close: {
			scope: '[data-test-id="fs-alert-close"]'
		}
	}
});

const serviceAssociationConfirmModal = create({
	footer: modalConfirmFooterButtons
});

export {
	serviceAssociationConfirmModal,
	serviceAssociationModal
}
