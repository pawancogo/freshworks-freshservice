import { APPROVAL_STATUS_AS_ID_NAME, APPROVAL_TYPE_BY_ID } from "freshservice/constants/common/approvals";
import approvals from "freshservice/mirage/fixtures/ticket_approvals";
import approvalChains from "freshservice/mirage/fixtures/approval_chains";

export default function approvalRoutes(server) {

	// Relationship approval list api
	server.get('/api/_/approvals/approval_list', (schema) => {
        return {
			approvals: schema.db.agentApprovals[0],
			meta : { count: 10}
		};
    });

	// Approval Chains list of a ticket
	server.get('/api/_/tickets/:id/approval-chains', () => {
		return { approval_chains: approvalChains };
	});

	// Approval Chains list of a change
	server.get('/api/_/changes/:id/approval-chains', () => {
		return { approval_chains: approvalChains };
	});

	// Update Approval Chain
	server.put("/api/_/tickets/:ticket_id/approval-chains/:id", () => {
		return { approval_chain: approvalChains[0] };
	});

	// Update Approval (Approve/Reject)
	server.put("/api/_/changes/:change_id/approvals/:id", () => {
		return { approval_chain: approvalChains[0] };
	});

	// Cancel approval group
	server.put('/api/_/changes/:change_id/approval-groups/:id/cancel', () => ({}));

	// Approval Group - Create
	server.post('/api/_/changes/:id/approval-groups', () => {
		let approvalChain = approvalChains[0];
		approvalChain.id++;
		return { approval_chain: approvalChains[0] };
	});

	// Approval Group - Edit
	server.put('/api/_/changes/:id/approval-groups/:id', () => {
		return { approval_chain: approvalChains[0] };
	});
	
    server.get("/api/_/tickets/:id/approvals/query-approval", () => {
		let resp = approvals[16];
		return { "approval": resp };
	});

	server.put("/api/_/approvals/:id", (schema, request) => {
		const id = request.params.id;

		const payload = JSON.parse(request.requestBody);
		
		const updatedStatus = APPROVAL_STATUS_AS_ID_NAME.find((status) => status.id == payload.approval_status);
		const approval = schema.db.approvals.find(id);
		
		const updatedApproval = schema.db.approvals.update(id, {
			approval_status: updatedStatus, status: updatedStatus,
			remark: [{
				status: payload.approval_status,
				data: payload.remark,
				delegatee_id: approval?.delegate?.id
			}]
		});

		return { approvals: [updatedApproval], meta: { approval_status: payload.approval_status } };
	});

	server.get("/api/_/approvals/approval_template", () => '');
	server.get("/api/_/ws/:ws_id/email-templates/99", () => { return { email_template: { body: 'Template' } } }); // Default approval email content for ticket
	server.get("/api/_/ws/:ws_id/email-templates/313", () => { return { email_template: { body: 'Template' } } }); // Default approval email content for change
	server.get("/api/_/ws/:ws_id/email-templates/104", () => { return { email_template: { body: 'Template' } } }); // Default approval email content for pir

	server.post('/api/_/tickets/:ticket_id/approvals', (schema, request) => {
		const data = JSON.parse(request.requestBody);
		const notifiedTo = data.notified_to[0];
		const agentData = schema.db.agents.find(notifiedTo);
		const agent = schema.create('agent', agentData);

		const approval = schema.create('approval', {
			ticket_id: request.params.ticket_id,
			level_id: 1,
			member_id: notifiedTo,
			user_id: notifiedTo,
			member: agent,
			user: agent,
			status: { id: 0, name: 'requested' },
			type: { id: data.approval_type, name: APPROVAL_TYPE_BY_ID[data.approval_type],
			email_content: data.email_content 
		}
		});

		return { approvals: [approval] };
	});

	server.put('api/_/tickets/:ticket_id/approvals/:id/resend', (schema, request) => {
		const approval = server.db.approvals.find(request.params.id);

		return { approval };
	});

	server.put('api/_/tickets/:ticket_id/approvals/:id/cancel', (schema, request) => {
		const approval = server.db.approvals.find(request.params.id);
		approval.status = { id: 3, name: 'cancelled' }
		return { approvals: [approval] };
	});

	server.get('api/_/tickets/:ticket_id/approvals/:id/approval-content', (schema, request) => {
		const approval = server.db.approvals.find(request.params.id);
		return { content:  approval.type.email_content };
	});

	server.put('api/_/changes/:change_id/approvals/:id/cancel', (schema, request) => {
		const approval = server.db.approvals.find(request.params.id);
		approval.status = { id: 3, name: 'cancelled' }
		return { approvals: [approval] };
	});
}