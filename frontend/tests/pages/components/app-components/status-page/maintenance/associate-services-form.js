import { create, property } from 'ember-cli-page-object';
import serviceGroupList from 'freshservice/tests/pages/components/admin/status-page/service-group/list';

export default create({
	scope: '.associate-services-form',
	maintenanceWindowAlert: {
		scope: '[data-test-id="mw-associated-alert"]'
	},
	associateServicesTitle: {
		scope: '[data-test-id="add-services-title"]'
	},
	impactedServices: {
		...serviceGroupList,
	},
	saveButton: {
    scope: '[data-test-id="modal-submit"]',
    isDisabled: property('disabled')
  },
  cancelButton: {
    scope: '[data-test-id="modal-cancel"]'
  }
});
