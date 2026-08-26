import TasksListComponent from 'freshservice/components/module-tasks/list/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MSPTasksListComponent extends TasksListComponent {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	includePrivilegedWorkspacesForAgents = true;

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get canShowParentWorkspace() {
		return false;
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get taskHint() {
		return '';
	}
}
