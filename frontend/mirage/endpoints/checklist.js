import { Response } from 'miragejs';

const now = new Date().toISOString();

const CHECKLIST_DB = {
	'cl-normal': {
		id: 'cl-normal',
		checklistable_type: 'ServiceItem',
		checklistable_id: 10,
		status: 'active',
		frozen: false,
		created_at: now,
		updated_at: now,
		items: [
			{ id: 'item-1', title: 'Verify requester identity', position: 1, mandatory: true,  checked: false, completed_at: null, created_at: now, updated_at: now },
			{ id: 'item-2', title: 'Check license availability',  position: 2, mandatory: false, checked: true,  completed_at: now, created_at: now, updated_at: now },
			{ id: 'item-3', title: 'Confirm manager approval',    position: 3, mandatory: true,  checked: false, completed_at: null, created_at: now, updated_at: now },
			{ id: 'item-4', title: 'Run security scan',           position: 4, mandatory: false, checked: false, completed_at: null, created_at: now, updated_at: now },
			{ id: 'item-5', title: 'Update asset inventory',      position: 5, mandatory: false, checked: true,  completed_at: now, created_at: now, updated_at: now },
		],
	},
	'cl-fulfilled': {
		id: 'cl-fulfilled',
		checklistable_type: 'ServiceItem',
		checklistable_id: 10,
		status: 'active',
		frozen: true,
		created_at: now,
		updated_at: now,
		items: [
			{ id: 'item-f1', title: 'Provision software license', position: 1, mandatory: true,  checked: true, completed_at: now, created_at: now, updated_at: now },
			{ id: 'item-f2', title: 'Assign to requester',        position: 2, mandatory: true,  checked: true, completed_at: now, created_at: now, updated_at: now },
			{ id: 'item-f3', title: 'Send access credentials',    position: 3, mandatory: false, checked: true, completed_at: now, created_at: now, updated_at: now },
		],
	},
	// Dell Monitor checklist for ticket 3 (SR-3) - aligned with requested-items.js DELL_MONITOR_TICKET_3
	'cl-dell-monitor': {
		id: 'cl-dell-monitor',
		checklistable_type: 'ServiceItem',
		checklistable_id: 500,
		status: 'active',
		frozen: false,
		created_at: now,
		updated_at: now,
		items: [
			{ id: 'item-dm-1', title: 'Verify employee details and department allocation', position: 1, mandatory: true,  checked: true,  completed_at: now, created_at: now, updated_at: now },
			{ id: 'item-dm-2', title: 'Confirm laptop model and configuration with requester', position: 2, mandatory: true,  checked: true,  completed_at: now, created_at: now, updated_at: now },
			{ id: 'item-dm-3', title: 'Check asset availability in inventory', position: 3, mandatory: true,  checked: false, completed_at: null, created_at: now, updated_at: now },
			{ id: 'item-dm-4', title: 'Install required software and security tools', position: 4, mandatory: true,  checked: false, completed_at: null, created_at: now, updated_at: now },
			{ id: 'item-dm-5', title: 'Configure VPN and email access', position: 5, mandatory: false, checked: false, completed_at: null, created_at: now, updated_at: now },
			{ id: 'item-dm-6', title: 'Schedule handover with employee', position: 6, mandatory: false, checked: false, completed_at: null, created_at: now, updated_at: now },
		],
	},
};

export default function checklistRoutes(server) {
	server.get('/api/_/task-management/checklists/:checklistId', (schema, request) => {
		const { checklistId } = request.params;

		if (checklistId === 'cl-error') {
			return new Response(500, {}, { error: 'Internal Server Error' });
		}

		const checklist = CHECKLIST_DB[checklistId];
		if (!checklist) {
			return new Response(404, {}, { error: 'Checklist not found' });
		}

		return { checklist };
	});

	server.patch('/api/_/task-management/checklists/:checklistId', (schema, request) => {
		const { checklistId } = request.params;
		const body = JSON.parse(request.requestBody);
		const checklist = CHECKLIST_DB[checklistId];

		if (!checklist) {
			return new Response(404, {}, { error: 'Checklist not found' });
		}

		const updates = body?.checklist?.items ?? [];
		for (const update of updates) {
			const item = checklist.items.find((i) => i.id === update.id);
			if (item) {
				item.checked = update.checked;
				item.completed_at = update.checked ? new Date().toISOString() : null;
				item.updated_at = new Date().toISOString();
			}
		}
		checklist.updated_at = new Date().toISOString();

		return { checklist };
	});
}
