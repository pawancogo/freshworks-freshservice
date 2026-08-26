import UiComponentsCommonModuleViewQueryForm from 'freshservice/components/ui-components/common-module/view-query-form/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspUiComponentsViewQueryFormComponent extends UiComponentsCommonModuleViewQueryForm {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	includePrivilegedWorkspacesForAgents = true;

	@extendForMSP(EXTENSION_TYPE.CHILD)
	getSelectedWorkspace(id) {
		return this.store.peekRecord('workspace', id);
	}
}
