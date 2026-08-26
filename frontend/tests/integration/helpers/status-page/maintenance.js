import { SERVICE_STATUS_NAMES } from 'freshservice/constants/admin/status-page/common';
import { getStatusPageWithComponents , getStatusServices} from '.';
import { set } from '@ember/object';

/**
 * -> Getting the status page, ticket and new/edit status incident
 * @param {*} options -> this context and isNewStatusMaintenance flag for new/edit
 */
const getStatusMaintenanceData = async function(options) {
	const store = this.owner.lookup('service:store');

	const [statusPage , changeServerData] = await Promise.all([getStatusPageWithComponents(this), this.server.create(
		'change',
		'withRequester',
		'withMaintenanceWindow',
		'withPlannedStartDate',
		'withPlannedEndDate'
	)]);

	const changeModel = await store.findRecord(
		'change',
		changeServerData.id,
		{ include: 'requester' }
	);

	const maintenanceWindowData = this.server.create(
		'maintenance-window',
		{},
		'withStatusPageRefId'
	);

	const maintenanceWindow = await store.findRecord(
		'maintenance-window',
		maintenanceWindowData.id
	);


	let statusMaintenance;

	if (options.isNewStatusMaintenance) {
		statusMaintenance = store.createRecord(
			'status-maintenance',
			{
				maintenanceWindow: maintenanceWindow,
			}
		);
	} else {
		statusMaintenance = await store.findRecord(
			'status-maintenance',
			maintenanceWindow.statusPageRefId,
			{ adapterOptions: {
				page_id: statusPage.id,
				channel_name: 'maintenance-windows',
				channel_id: maintenanceWindow.id
			} }
		);
	}

	return {
		statusPage,
		changeModel,
		maintenanceWindow,
		statusMaintenance
	};
};

/**
 * Create impacted services
 * Get the service components from status page model
 * Create associated-impacted-service with same external_display_id in status page service components
 * @param {*} context -> this context
 * @param {*} components -> status page components
 * @param {*} change model
 */

const createChangeImpactedServicesByComponents = (
	context,
	components,
	change
) => {
	const statusServices = getStatusServices(components);
	// Creating associated impacted services for the odd index status services in the array
	statusServices.forEach((statusService, index) => {
		if (index % 2) {
			let serviceId = +statusService.settings.external_display_id;
			let service = context.server.schema.services.findBy({
				display_id: serviceId,
			});
			context.server.create('associated-impacted-service', {
				changeId: change.id,
				service: service,
			});
		}
	});
};

/**
 * Set impacted services in status maintenance model
 * -> Fetching status page service components
 * -> Updating the status of each status service to UNDER_MAINTENANCE(5)
 * -> Adding the status services to impactedServices array
 * @param {*} components -> status page service components
 * @param {*} statusMaintenance -> status maintenance model
 */
const createStatusMaintenanceImpactedServices = (components, statusMaintenance) => {
	const statusServices = getStatusServices(components);
	let impactedServices = [];
	// Creating associated impacted services for the odd index status services in the array
	statusServices.forEach((statusService, index) => {
		if (index % 2) {
			statusService.status = SERVICE_STATUS_NAMES.UNDER_MAINTENANCE;
			impactedServices.push(statusService);
		}
	});
	set(statusMaintenance, 'impactedServices', impactedServices);
};

export {
	createChangeImpactedServicesByComponents,
	getStatusMaintenanceData,
	createStatusMaintenanceImpactedServices
};
