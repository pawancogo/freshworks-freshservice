import { inject as service } from '@ember/service';
import ApprovalCreateApprovalsDropdownComponent from 'freshservice/components/ui-components/common-module/tabs/approvals/approval-group-create/approvers-dropdown/component';
import { MSP_CLIENT_ID } from 'freshservice/constants/clients/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspApprovalCreateApprovalsDropdownComponent extends ApprovalCreateApprovalsDropdownComponent {
    @service currentAccount;

    @extendForMSP(EXTENSION_TYPE.CHILD)
    requesterAutoCompleteParams() {
        // Get ticket model workspace ID from args
        const ticketWorkspaceId = this.args.model?.workspaceId;
        const workspaceIds = ticketWorkspaceId === MSP_CLIENT_ID ? [MSP_CLIENT_ID] : [ticketWorkspaceId, MSP_CLIENT_ID];
        
        // Use WorkspaceStrategiesUtils.getAutoCompleteQueryParams
        if (window.WorkspaceStrategiesUtils && window.WorkspaceStrategiesUtils.getAutoCompleteQueryParams) {
            const workspaceParams = window.WorkspaceStrategiesUtils.getAutoCompleteQueryParams({
                strategy: this.currentAccount.mode,
                workspaceId: workspaceIds.join(','),
                entity: 'requesters'
            });
            return {
                ...workspaceParams,
                include_workspaces: ticketWorkspaceId !== MSP_CLIENT_ID
            }
        }

        return null;
    }
}
