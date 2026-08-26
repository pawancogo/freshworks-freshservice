import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class ModuleAmsServicesListManagedByGroupCellComponent extends Component {

	@service('agents-groups') agentsGroupsService;

	get groupName() {
		const group = this.agentsGroupsService.groups.findBy('id', String(this.args.row.groupId));
		return group?.name || '-';
	}
}
