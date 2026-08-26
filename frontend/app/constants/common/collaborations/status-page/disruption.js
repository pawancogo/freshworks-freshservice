const DISRUPTION_TYPE = {
	INCIDENT: 'incident',
	MAINTENANCE: 'maintenance',
};

const DISRUPTION_CONFIG = {
	[DISRUPTION_TYPE.INCIDENT]: {
		title: 'fs.status_page.incident.published_incidents',
		description: 'fs.status_page.incident.select_description_for_details',
		updateDescription: 'fs.status_page.incident.select_description_for_update',
		publishButtonText: 'fs.status_page.tickets.widget.publish_incident',
	},
	[DISRUPTION_TYPE.MAINTENANCE]: {
		title: 'fs.status_page.schedule_maintenance.published_maintenances',
		description: 'fs.status_page.schedule_maintenance.select_description_for_details',
		updateDescription: 'fs.status_page.schedule_maintenance.select_description_for_update',
		publishButtonText: 'fs.changes.maintenance_window.publish_maintenance',
	},
};



export {
	DISRUPTION_TYPE,
	DISRUPTION_CONFIG,
	
};
