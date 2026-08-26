
export default {
	singleWorkspace: {
		data: {
			id: '10',
			type: 'canned-response',
			attributes: {
				title: 'Hello',
				content: 'Body',
				contentHtml: '<b>Body</b>',
				folderId: 1,
				hasValidationErrors: false
			},
			relationships: {
				workspace: {
					data: { type: 'workspace', id: '8' }
				}
			}
		},
		included: [
			{
				id: '8',
				type: 'workspace',
				attributes: {
					id: 8,
					name: 'Alpha WS',
					logo_url: null,
					state: 'active'
				}
			}
		]
	},
	multipleWorkspaces: {
		data: {
			id: '11',
			type: 'canned-response',
			attributes: {
				title: 'Multi Workspace Response',
				content: 'Content for multiple workspaces',
				contentHtml: '<p>Content for multiple workspaces</p>',
				folderId: 2,
				hasValidationErrors: false,
				workspaces: [
					{ id: 1,
						name: 'Global',
						logo_url: null,
						state: 'active'
					},
					{ id: 8,
						name: 'WS-8',
						logo_url: null,
						state: 'active'
					},
					{
						id: 11,
						name: 'WS-11',
						logo_url: null,
						state: 'active'
					}
				]
			}
		}
	},
	mixedWorkspaces: {
		data: {
			id: '12',
			type: 'canned-response',
			attributes: {
				title: 'Mixed Workspace Response',
				content: 'Content with both single and multiple workspaces',
				contentHtml: '<p>Mixed content</p>',
				folderId: 3,
				hasValidationErrors: false,
				workspaces: [
					{
						id: 1,
						name: 'Global',
						logo_url: null,
						state: 'active'
					},
					{
						id: 8,
						name: 'Primary WS',
						logo_url: null,
						state: 'active'
					}
				]
			},
			relationships: {
				workspace: {
					data: { type: 'workspace', id: '8' }
				},
				folder: {
					data: { type: 'canned-response-folder', id: '8' }
				}
			}
		},
		included: [
			{
				id: 3,
				type: 'canned-response-folder',
				attributes: {
					name: 'Folder 1',
					createdAt: '2021-01-01',
					updatedAt: '2021-01-01'
				}
			},
			{
				id: '8',
				type: 'workspace',
				attributes: {
					id: 8,
					name: 'Primary WS',
					logo_url: null,
					state: 'active'
				}
			}
		]
	},
	noWorkspaces: {
		data: {
			id: '13',
			type: 'canned-response',
			attributes: {
				title: 'No Workspace Response',
				content: 'Content without workspace info',
				contentHtml: '<p>No workspace content</p>',
				folderId: 4,
				hasValidationErrors: false,
			}
		}
	}
};
