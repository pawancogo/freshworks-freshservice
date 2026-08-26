import ApplicationAdapter from './application';
import { API_URLS } from 'freshservice/constants/common/time-entries';

export default class TimeEntryAdapter extends ApplicationAdapter {
	urlForQuery(query) {
		let { parentModule, parentModuleId } = query;
		delete query.parentModule;
		delete query.parentModuleId;
		return `${this.host}/${parentModule}/${parentModuleId}/${API_URLS.fetchAllTimeEntries}`;
	}

	urlForFindRecord(id, modelName, snapshot) {
		let { parentModule, parentModuleId } = snapshot.adapterOptions;
		return `${this.host}/${parentModule}/${parentModuleId}/${API_URLS.fetchAllTimeEntries}/${id}`;
	}

	urlForUpdateRecord(id, modelName, snapshot) {
		let { parentModule, parentModuleId, action } = snapshot.adapterOptions;
		if(action) {
			return `${this.host}/${parentModule}/${parentModuleId}/${API_URLS.fetchAllTimeEntries}/${id}/${API_URLS.toggleTimer}`;
		}
		return `${this.host}/${parentModule}/${parentModuleId}/${API_URLS.fetchAllTimeEntries}/${id}`;
	}

	urlForDeleteRecord(id, modelName, snapshot) {
		let { parentModule, parentModuleId } = snapshot.adapterOptions;
		return `${this.host}/${parentModule}/${parentModuleId}/${API_URLS.fetchAllTimeEntries}/${id}`;
	}	
}
