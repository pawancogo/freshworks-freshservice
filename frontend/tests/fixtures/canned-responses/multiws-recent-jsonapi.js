export default [
	{ id: '8', type: 'workspace', attributes: { name: 'WS-8', logo_url: null, state: 'active' } },
	{ id: '1', type: 'workspace', attributes: { name: 'Global', logo_url: null, state: 'active' } },
	{ id: '11', type: 'workspace', attributes: { name: 'WS-11', logo_url: null, state: 'active' } },
	{
		id: '1',
		type: 'canned-response-folder',
		attributes: { name: 'F-8', type: 'personal', responsesCount: 1, workspaceId: 8, workspaceIds: [8] },
		relationships: {
			workspace: { data: { type: 'workspace', id: '8' } },
			workspaces: { data: [{ type: 'workspace', id: '8' }] }
		}
	},
	{
		id: '2',
		type: 'canned-response-folder',
		attributes: { name: 'F-0', type: 'general', responsesCount: 1, workspaceId: 1, workspaceIds: [1] },
		relationships: {
			workspace: { data: { type: 'workspace', id: '1' } },
			workspaces: { data: [{ type: 'workspace', id: '1' }] }
		}
	},
	{
		id: '3',
		type: 'canned-response-folder',
		attributes: { name: 'F-11', type: 'personal', responsesCount: 1, workspaceId: 11, workspaceIds: [11] },
		relationships: {
			workspace: { data: { type: 'workspace', id: '11' } },
			workspaces: { data: [{ type: 'workspace', id: '11' }] }
		}
	},
	{
		id: '101',
		type: 'canned-response',
		attributes: {
			title: 'R-WS8',
			content: 'Response from WS-8',
			workspaceId: 8,
			folderId: 1
		},
		relationships: {
			folder: { data: { type: 'canned-response-folder', id: '1' } },
			workspace: { data: { type: 'workspace', id: '8' } },
			workspaces: { data: [{ type: 'workspace', id: '8' }] }
		}
	},
	{
		id: '102',
		type: 'canned-response',
		attributes: {
			title: 'R-Global',
			content: 'Global response',
			workspaceId: 1,
			folderId: 2
		},
		relationships: {
			folder: { data: { type: 'canned-response-folder', id: '2' } },
			workspace: { data: { type: 'workspace', id: '1' } },
			workspaces: { data: [{ type: 'workspace', id: '1' }] }
		}
	},
	{
		id: '103',
		type: 'canned-response',
		attributes: {
			title: 'R-WS11',
			content: 'Response from WS-11',
			workspaceId: 11,
			folderId: 3
		},
		relationships: {
			folder: { data: { type: 'canned-response-folder', id: '3' } },
			workspace: { data: { type: 'workspace', id: '11' } },
			workspaces: { data: [{ type: 'workspace', id: '11' }] }
		}
	},
];


