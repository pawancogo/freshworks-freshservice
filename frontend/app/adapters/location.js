import ApplicationAdapter from './application';

export default class Location extends ApplicationAdapter {
  pathForType() {
    return 'locations/hierarchy_list';
	}

	urlForFindRecord(id /** , modelName, snapshot */) {
		return `${this.host}/locations/${id}/meta`;
	}
}
