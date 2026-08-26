import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class ModuleAmsServicesListManagedByCellComponent extends Component {

	@service('agents-groups') agentsGroupsService;

	get agentName() {
		const agent = this.agentsGroupsService.agents.findBy('id', String(this.args.row.agentId));
		return agent?.displayName || '-';
	}
}
