import StatusDisruptionAdapter from './status-disruption';

export default class StatusMaintenanceAdapter extends StatusDisruptionAdapter {
	pathForType() {
		return 'maintenances';
	}
}
