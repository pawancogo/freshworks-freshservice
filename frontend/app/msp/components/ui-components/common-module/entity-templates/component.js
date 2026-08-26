import { action } from '@ember/object';
import EntityTemplatesComponent from 'freshservice/components/ui-components/common-module/entity-templates/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { TEMPLATE_SEARCH_STRATEGIES } from 'freshservice/constants/template-search-strategies';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class MSPEntityTemplatesComponent extends EntityTemplatesComponent {
	@extendForMSP(EXTENSION_TYPE.CHILD) showGlobalTemplates = true; // Show Global Templates option (overridden in MSP mode)
	@extendForMSP(EXTENSION_TYPE.CHILD) restrictOtherWorkspacesTpl = true; // filter recent templates of parent & global workspace (overridden in MSP mode)
	@extendForMSP(EXTENSION_TYPE.CHILD) templateSearchStrategy = TEMPLATE_SEARCH_STRATEGIES.SEARCH_BY_WORKSPACE_AND_TEMPLATE_NAME; // Use MSP search strategy

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get fetchTemplateQueryParam() {
		const templateQueryParams = this.args.fetchTemplateQueryParam || {};
		if (this.args?.parentWorkspaceId) {
			templateQueryParams.workspace_id = this.args.parentWorkspaceId;
		}
		return templateQueryParams;
	}

	@action
	createNewTemplate() {
		this._openCreateTemplateUrl(+this.args.workspaceId || GLOBAL_WORKSPACE_DISPLAY_ID, true);
	}
}
