import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class WorkspaceCellComponent extends Component {

	@service store;

	get workspace() {
		return this.args.row?.workspaceId ? this.store.peekRecord('workspace', this.args.row.workspaceId) : {};
	}
}
