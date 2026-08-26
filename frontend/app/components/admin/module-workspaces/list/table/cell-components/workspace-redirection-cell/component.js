import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class WorkspaceCellComponent extends Component {
	@service currentUser;
	@service store;

	get createdWorkspaceCount() {
		return this.args.options.config.createdWorkspaces.length;
	}

	get primaryTagOffset() {
		const workspaceConstainer = document.getElementsByClassName('created-workspaces')[0]; // primary workspace
		return workspaceConstainer.getBoundingClientRect().top - 20; // excluding the padding
	}
}
