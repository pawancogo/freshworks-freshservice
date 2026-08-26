import { PIR_APPROVAL_API_URLS } from 'freshservice/constants/post-incident-report';
import {
	UPDATE_APPROVAL_URL,
	UPDATE_APPROVAL_MODULE_URL,
} from 'freshservice/constants/app-components/summary-constants';

const APPROVALS = [
    {
        id: 1,  
        name: 'fs.approvals.approvalTypes.all',
        class: 'my-approvals',
        value: 'all'
    },
    {
      id: 2,  
      name: 'fs.approvals.approvalTypes.service_request',
      class: 'service-request',
      value: 'ticket'
    },
    {
      id: 3,
      name: 'fs.approvals.approvalTypes.change_request',
      class: 'change-request',
      value: 'change'
    }
]

const PRIORITY = {
	"1": "Low",
	"2": "Medium",
	"3": "High",
	"4": "Urgent"
};

const SORTLISTTYPE = [
	{
		name: 'fs.approvals.approvalOrder.date',
		value: 'created_at'
	},
	{
		name: 'fs.common.priority',
		value: 'priority',
	},
	{
		name: 'fs.common.status',
		value: 'status'
	}];

const SORTLISTORDER = [
	{
		name: 'fs.common.dir_asc',
		value: 'asc'
	}, {
		name: 'fs.common.dir_desc',
		value: 'desc'
	}];

const URL = {
	// remove approvalContent and approvalList during approvals_writes_to_service flag cleanup
	approvalContent : `approvals/%@/approval_content`,
	newApprovalContent : `approvals-platform/approvals/%@/approval-content`,
	approvalList: `approvals/approval_list?approval_view=%@&order_by=%@&approval_filter=%@&order_type=%@&page=%@&count=%@`,
	newApprovalList: `approvals-platform/approvals/approval_list?approval_view=%@&order_by=%@&approval_filter=%@&order_type=%@&page=%@&count=%@`
}

const APPROVAL_CONFIG_BY_TYPE = {
	'post-incident-report': {
		apiUrls: PIR_APPROVAL_API_URLS,
		extraParams: (approvable) => ({
			sourceModuleName: 'tickets',
			sourceId: approvable?.ticket_id,
		}),
		approvalURLBuilder: (approval) =>
			`/a/tickets/${approval?.approvable?.ticket_id}/post-incident-report`,
		isMessageSectionHidden: true,
		showCreatedDetails: true,
		isV2Api: true,
	},
	default: {
		approvalURLBuilder: (approval) => approval.approval_url,
		isMessageSectionHidden: false,
		showCreatedDetails: false,
		isV2Api: false,
		apiUrls: {
			UPDATE_APPROVAL_URL,
			UPDATE_APPROVAL_MODULE_URL,
		},
		extraParams: () => ({}),
	},
};

export { APPROVALS, SORTLISTTYPE, SORTLISTORDER, PRIORITY, URL, APPROVAL_CONFIG_BY_TYPE }