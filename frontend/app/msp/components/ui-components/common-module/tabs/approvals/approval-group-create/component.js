import EntityDetailsApprovalsGroupCreateComponent from 'freshservice/components/ui-components/common-module/tabs/approvals/approval-group-create/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspEntityDetailsApprovalsGroupCreateComponent extends EntityDetailsApprovalsGroupCreateComponent {
    @extendForMSP(EXTENSION_TYPE.CHILD)
    getRequesterGroupsAutoCompleteParams() {
        // Use WorkspaceStrategiesUtils.getAutoCompleteQueryParams
        if (window.WorkspaceStrategiesUtils && window.WorkspaceStrategiesUtils.getAutoCompleteQueryParams) {
            return window.WorkspaceStrategiesUtils.getAutoCompleteQueryParams({
                strategy: this.currentAccount.mode,
                workspaceId: this.model?.workspaceId,
                entity: 'requester_groups'
            });
        }

        return null;
    }
}
