import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class ModuleAmsServicesWorkspaceComponent extends Component {

	@service store;

	get option() {
		return this.store.peekRecord('workspace', this.args.workspaceId);
	}
}
