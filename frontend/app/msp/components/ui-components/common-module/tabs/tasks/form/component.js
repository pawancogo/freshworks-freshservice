import TaskFormComponent from 'freshservice/components/ui-components/common-module/tabs/tasks/form/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { ENTITY_TYPE } from 'freshservice/constants/workload';

export default class MSPTaskFormComponent extends TaskFormComponent {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	isWorkspaceEditable() {
		return this.args.moduleName !== ENTITY_TYPE.TICKET;
	}
}
