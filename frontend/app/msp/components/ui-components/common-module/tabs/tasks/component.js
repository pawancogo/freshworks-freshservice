import TaskTabsComponent from 'freshservice/components/ui-components/common-module/tabs/tasks/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';
import { WORKSPACE_STATES } from 'freshservice/constants/workspace/common';

export default class MSPTaskTabsComponent extends TaskTabsComponent {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	get showAddTaskButton() {
		const parentCondition = super.showAddTaskButton;
		const clientState = CLIENT_STATES[this.parentModel?.workspace?.state]
		const isClientActive = clientState === WORKSPACE_STATES.ACTIVE;

		return this.args.moduleName === 'ticket'
			? parentCondition && isClientActive
			: parentCondition;
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get showAddTaskButtonInEmptyState() {
		const parentCondition = super.showAddTaskButtonInEmptyState;
		const clientState = CLIENT_STATES[this.parentModel?.workspace?.state]
		const isClientActive = clientState === WORKSPACE_STATES.ACTIVE;

		return this.args.moduleName === 'ticket'
			? parentCondition && isClientActive
			: parentCondition;
	}
}
