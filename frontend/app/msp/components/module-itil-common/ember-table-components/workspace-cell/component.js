import WorkspaceCellComponent from 'freshservice/components/module-itil-common/ember-table-components/workspace-cell/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';

export default class MSPWorkspaceCellComponent extends WorkspaceCellComponent {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	get showWorkspaceInactiveStatus() {
		return (
			(this.args.options.module === 'task' || this.args.options.module === 'ticket') &&
			CLIENT_STATES.inactive === this.workspace.state
		);
	}
}
