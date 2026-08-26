import Component from '@glimmer/component';
import extendForMSP from 'freshservice/decorators/extend-for-msp';

export default class ModuleItilCommonEmberTableComponentsWorkspaceCellComponent extends Component {

	get workspace() {
		return this.args.row.workspace;
	}

	@extendForMSP()
	get showWorkspaceInactiveStatus() {
		return false;
	}
}
