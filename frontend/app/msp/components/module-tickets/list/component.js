import TicketListComponent from 'freshservice/components/module-tickets/list/component';
import { action } from '@ember/object';
import { DEFAULT_CLIENT_ID } from 'freshservice/constants/clients/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import {
	TICKET_ADV_FILTER_MSP_FIELDS,
} from 'freshservice/constants/common/export_module_fields';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class MSPTicketListComponent extends TicketListComponent {
	// added this to fix the helptext issue in bulk actions modal
	bulkActionsModalClassBindings = 'msp-bulk-actions-modal';

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get exportAdditionalFields() {

		let additionalFields = super.exportAdditionalFields;
		additionalFields = [
			...additionalFields,
			...translatePaths(TICKET_ADV_FILTER_MSP_FIELDS, this.intl),
		];
		return additionalFields;
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get isShowExecuteBtn() {
		return false;
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get showExportButton() {
		if(this.hasClientAclEnabled ? !this.canExportTicket : (this.workspaceId != GLOBAL_WORKSPACE_DISPLAY_ID && !this.canExportTicket)) return false;
		return this.model?.length && !['spam', 'deleted'].includes(this.args.modelParams.view) && !this.fallbackDb;
	}

	@action
	canMoveWorkspace(selectedRows) {
		return this.isMultiWorkspaceMode && selectedRows.every(row => (!row.isServiceRequest && row.workspaceId === DEFAULT_CLIENT_ID));
	}
}
