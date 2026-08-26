import { inject as service } from '@ember/service';
import Service from '@ember/service';
import { tracked } from '@glimmer/tracking';
import EmberObject from '@ember/object';
import { getOwner } from '@ember/application';
import { validator, buildValidations } from 'ember-cp-validations';
import { DISRUPTION_TYPE } from 'freshservice/constants/admin/status-page/common';
import { A } from '@ember/array';

// Define the validation schema
const StatusesValidations = buildValidations({
	incidentStatuses: validator('has-many'),
	maintenanceStatuses: validator('has-many'),
});

// Create an EmberObject with validations
const StatusGroups = EmberObject.extend(StatusesValidations);

export default class StatusPageService extends Service {
	@tracked statusGroups;
	@service store;

	constructor() {
		super(...arguments);
		this.setStatusGroups();
  }
	/**
	 * Creates a new instance of Statuses
	 */
	setStatusGroups({ incidentStatuses, maintenanceStatuses } = {}) {
		this.statusGroups = StatusGroups.create(getOwner(this).ownerInjection(), {
			incidentStatuses: incidentStatuses ?? this.statusGroups?.incidentStatuses ?? [],
			maintenanceStatuses: maintenanceStatuses ?? this.statusGroups?.maintenanceStatuses ?? [],
		});
	}

	/**
	 * Sets custom statuses and Limits
	 */
	setStatusGroupsAndLimits(model) {
		this.setStatusGroups({
			incidentStatuses: A(model.disruptionStatuses.filterBy('type', DISRUPTION_TYPE.INCIDENT)),
			maintenanceStatuses: A(model.disruptionStatuses.filterBy('type', DISRUPTION_TYPE.MAINTENANCE))
		});

		const limits = {};
		model.statusesLimits?.forEach((item) => {
			if (item.type === DISRUPTION_TYPE.INCIDENT) {
				limits.incident = item;
			} else if (item.type === DISRUPTION_TYPE.MAINTENANCE) {
				limits.maintenance = item;
			}
		});
		
		this.incidentLimits = limits.incident;
		this.maintenanceLimits = limits.maintenance;

		this.originalIncidentStatusesIds = this.statusGroups.incidentStatuses.mapBy('id') || [];
		this.originalMaintenanceStatusesIds = this.statusGroups.maintenanceStatuses.mapBy('id') || [];
		
	}

	/**
	 * Check if custom statuses have changed
	 */
	get hasCustomStatusChanges() {
		const { incidentStatuses, maintenanceStatuses } = this.statusGroups;
		
		const isDeletedOrAdded =
			incidentStatuses.length !== this.originalIncidentStatusesIds.length ||
			maintenanceStatuses.length !== this.originalMaintenanceStatusesIds.length;
		const hasChanges = [...incidentStatuses, ...maintenanceStatuses].some(status => status.hasDirtyAttributes);
		
		return isDeletedOrAdded || hasChanges;
	}

	/**
	 * Reset custom statuses back to the original state
	 */
	resetCustomStatuses() {
		let incidentStatuses = this.originalIncidentStatusesIds.map((statusId) =>
			this.store.peekRecord('status-page/disruption-status', statusId)
		);
		
		let maintenanceStatuses = this.originalMaintenanceStatusesIds.map((statusId) =>
			this.store.peekRecord('status-page/disruption-status', statusId)
		);
		
		this.setStatusGroups({incidentStatuses, maintenanceStatuses});
	}
}
