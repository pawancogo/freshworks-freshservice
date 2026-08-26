import moment from 'moment';
import { SERVICE_STATUS_NAMES } from 'freshservice/constants/admin/status-page/common';
import { getStatusPageWithComponents, getStatusServices } from './index';
import { set } from '@ember/object';
import AgentsGroups from 'freshservice/mirage/fixtures/agents_groups';

/**
 * -> Getting the status page, ticket and new/edit status incident
 * @param {*} context -> this context
 * @param {*} isNewStatusIncident -> flag for new/edit
 */
const getStatusIncidentData = async (context, isNewStatusIncident) => {
	const store = context.owner.lookup('service:store');

	// Create a status incident associated with the status page
	const ticket = context.server.create(
		'ticket',
		{
			type: 'Incident',
			status: 1,
			source: 2,
			priority: 2,
		},
		'withStatusPageRef'
	);

	const statusPage = await getStatusPageWithComponents(context);

	let statusIncident;
	if (isNewStatusIncident) {
		statusIncident = store.createRecord('status-incident', {
			startedAt: moment().startOf('minute').toDate(),
			externalDisplayId: ticket.displayId,
			externalId: ticket.id,
		});
	} else {
		statusIncident = await store.findRecord(
			'status-incident',
			ticket.statusPageRefId,
			{
				adapterOptions: {
					page_id: statusPage.id,
				},
			}
		);
	}
	return {
		statusIncident,
		ticket,
		statusPage,
	};
};

/**
 * Creating the associated impacted services using status page components (i.e status services)
 * -> Fetching status page service components
 * -> Getting service from the status service (@belongsTo Service)
 * -> Fetching the service from schema w.r.t displayId of service (From status service)
 * -> Creating the associated impacted services using ticketId and service (@belongsTo relationship with Associated Impacted Services)
 * @param {*} context -> this context
 * @param {*} components -> status page service components
 * @param {*} ticket -> ticket (source)
 */
const createTicketImpactedServicesForStatusServices = (
	context,
	components,
	ticket
) => {
	const statusServices = getStatusServices(components);
	// Creating associated impacted services for the odd index status services in the array
	statusServices.forEach((statusService, index) => {
		if (index % 2) {
			let serviceId = +statusService.service.content.id;
			let service = context.server.schema.services.findBy({
				display_id: serviceId,
			});
			context.server.create('associated-impacted-service', {
				ticketId: ticket.id,
				service: service,
			});
		}
	});
};

/**
 * Set impacted services in status incident model
 * -> Fetching status page service components
 * -> Updating the status of each status service to OPERATIONAL(1)
 * -> Adding the status services to impactedServices array
 * @param {*} components -> status page service components
 * @param {*} statusIncident -> status incident model
 */
const createIncidentImpactedServices = (components, statusIncident) => {
	const statusServices = getStatusServices(components);
	let impactedServices = [];
	// Creating associated impacted services for the odd index status services in the array
	statusServices.forEach((statusService, index) => {
		if (index % 2) {
			statusService.status = SERVICE_STATUS_NAMES.OPERATIONAL;
			impactedServices.push(statusService);
		}
	});
	set(statusIncident, 'impactedServices', impactedServices);
};

/**
 * Get ticket associated impacted services
 */
const addTicketImpactedServicesEndpoint = (context) => {
	context.server.get('/api/_/tickets/:id/impacted-services', function (schema) {
		return schema.associatedImpactedServices.all();
	});
}

/**
 *
 * @param { Object } context this of the test case where mirage is enabled
 * @param { Boolean } isForgottenUser If user is a forgotten or not
 * @returns {
 * 	statusUpdate => Status Update record,
 * 	userMR => User Mirage record,
 * 	ticket => Ticket record,
 * 	statusPage => Status Page record,
 * 	statusIncident => Status Incident record
 * }
 */
const getStatusUpdateData = async (context, isForgottenUser = false) => {
	const store = context.owner.lookup('service:store'),
		{ statusIncident, ticket, statusPage } = await getStatusIncidentData(context),
		incident = context.server.schema.statusIncidents.find(statusIncident.id);

	let user;

	if (isForgottenUser) {
		user = context.server.create('agent', { id: 99999 });
	} else {
		// Using an agent from the fixture as /api/_/bootstrap/agents_groups returns fixture data
		const userData = AgentsGroups.agents[0];
		user = context.server.create('agent', userData);
	}

	const statusUpdateMR = context.server.create('status-update', { user, incident });

	await store.query('status-update', {
		page_id: statusPage.id,
		incident_id: statusIncident.id,
		channel_id: ticket.id,
	});

	return {
		statusUpdate: store.peekRecord('status-update', statusUpdateMR.id),
		userMR: user,
		ticket,
		statusPage,
		statusIncident
	}
}

export {
	getStatusIncidentData,
	createTicketImpactedServicesForStatusServices,
	createIncidentImpactedServices,
	addTicketImpactedServicesEndpoint,
	getStatusUpdateData
};
