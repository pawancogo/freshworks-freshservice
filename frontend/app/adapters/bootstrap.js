import ApplicationAdapter from './application';

export default class BootstrapAdapter extends ApplicationAdapter {
	urlForFindRecord(id, modelName, snapshot) {
		let options = snapshot.adapterOptions;
		if(options.agentGroups) {
			return `${this.host}/bootstrap/agents_groups`;
		}
		return super.urlForFindRecord(...arguments);
	}
}
