import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class StatusPagesShowEmbeds extends Route {

	@service agentsGroups;

	async beforeModel() {
		await this.agentsGroups.taskInstance;
	}
}
