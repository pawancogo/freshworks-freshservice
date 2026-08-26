import StatusDisruptionAdapter from './status-disruption';

export default class StatusIncidentAdapter extends StatusDisruptionAdapter {
	channelName = 'tickets';
	
	pathForType() {
		return 'incidents';
	}

}
