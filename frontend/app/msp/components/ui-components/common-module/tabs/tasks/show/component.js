import TaskShowComponent from 'freshservice/components/ui-components/common-module/tabs/tasks/show/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { WORKSPACE_STATES } from 'freshservice/constants/workspace/common';

export default class MSPTaskShowComponent extends TaskShowComponent {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	get isWorkspaceInactive() {
		return this.model?.workspace?.state === WORKSPACE_STATES.INACTIVE;
	}
}
