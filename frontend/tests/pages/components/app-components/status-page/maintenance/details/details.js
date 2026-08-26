import impactedServicesList from 'freshservice/tests/pages/components/app-components/status-page/impacted-services/pills-list';
import maintenanceUpdates from 'freshservice/tests/pages/components/app-components/status-page/incident/details/updates';
import timelineList from 'freshservice/tests/pages/components/app-components/timeline-list';

export default {
	statusMaintenanceDetailsModal: {
		scope: '.status-maintenance-details-container',
		maintenanceTitle: {
			scope: '[data-test-id="maintenance-title"]'
		},
		moreBtn: {
			scope: '[data-test-id="more-options"]'
		},
		editBtn: { 
			scope: '[data-test-id="edit-btn"]'
		},
		deleteBtn: {
			scope: '[data-test-id="delete-btn"]',
		},
		maintenanceDuration: {
			scope: '[data-test-id="maintenance-duration"]',
		},
		timelineList : {
			...timelineList
		},
		updateList: {
			...maintenanceUpdates
		},
		impactedServices: {
			...impactedServicesList
		},
		scroll: {
			scope: '[data-test-id="ui-modal-body"]',
			scrollToBottom() {
				let element = document.querySelector(this.scope);
				element.scrollTop = element.scrollHeight - 50; 
			},
		},
		endMaintenanceBtn: {
			scope: '[data-test-id="end-maintenance-btn"]'
		},
		viewStatusPageBtn: {
			scope: '[data-test-id="view-on-status-page"]'
		}
	}
};
