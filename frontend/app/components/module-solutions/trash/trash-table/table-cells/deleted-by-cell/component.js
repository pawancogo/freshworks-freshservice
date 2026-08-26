import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class ModuleSolutionsTrashTrashTableTableCellsDeletedByCellComponent extends Component {
  @service('agents-groups') agentsGroupsService;

  get agentName() {
    if (this.agentsGroupsService.isRunning) return '-';
    const agentId = this.args.row?.modified_by ?? this.args.value;
    if (agentId == null) return '-';
    const agent = this.agentsGroupsService.getAgent(agentId);
    return agent?.name ?? '-';
  }
}
