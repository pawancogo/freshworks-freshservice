import StatusDisruptionAdapter from './status-disruption';
import { interpolation } from 'freshservice/utils/string';
import { getActualDisruptionId } from 'freshservice/utils/status-page';

export default class StatusUpdateAdapter extends StatusDisruptionAdapter {
	/**
	 * Based on maintenance update/status update, URI will change
	 * TODO: change 'incident_id' which is being used for both URI //FS-151734
	 */
	STATUS_UPDATE_URI = '${host}/tickets/${channel_id}/status-pages/${page_id}/incidents/${incident_id}/${path_for_type}';
	MAINTENANCE_UPDATE_URI = '${host}/${channel_name}/${channel_id}/status-pages/${page_id}/maintenances/${incident_id}/${path_for_type}';

	pathForType() {
		return 'updates';
	}

	getURI(snapshot, id) {
		/**
		 * isMaintenanceUpdate - {Boolean} : Using to select MAINTENANCE_UPDATE_URI to create/edit status-maintenance updates
		 * maintenanceId - {Number}
		 */
		const { page_id, channel_id, channel_name } = snapshot.adapterOptions;
		const incidentId = snapshot.adapterOptions['incident_id'] || snapshot.adapterOptions['maintenanceId'];
		const isMaintenanceUpdate = snapshot.adapterOptions.isMaintenanceUpdate;

		const reqURI = interpolation(
			isMaintenanceUpdate
				? this.MAINTENANCE_UPDATE_URI
				: this.STATUS_UPDATE_URI,
			{
				host: this.host,
				page_id,
				incident_id: getActualDisruptionId(incidentId),
				channel_id,
				channel_name,
				path_for_type: this.pathForType(),
			}
		);

		return id ? `${reqURI}/${id}` : reqURI;
	}

	urlForQuery(query /**, modelName */) {
		const { page_id, isMaintenanceUpdate, channel_id, channel_name } = query;
		const incident_id = query.incident_id || query.maintenanceId;
		delete query.isMaintenanceUpdate;
		delete query.maintenanceId;
		delete query.page_id;
		delete query.incident_id;
		delete query.channel_id;
		delete query.channel_name;
		return this.getURI(
			{
				adapterOptions: {
					page_id,
					incident_id: getActualDisruptionId(incident_id),
					isMaintenanceUpdate,
					channel_id,
					channel_name
				}});
	}
}
