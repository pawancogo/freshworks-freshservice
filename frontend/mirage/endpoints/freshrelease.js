import projects from 'freshservice/mirage/fixtures/freshrelease/projects';
import issues from 'freshservice/mirage/fixtures/freshrelease/issues';
import priorities from 'freshservice/mirage/fixtures/freshrelease/priorities';
import usersList from 'freshservice/mirage/fixtures/freshrelease/users';
import issueTypes from 'freshservice/mirage/fixtures/freshrelease/issue_types';

export default function freshreleaseRoutes(server) {
	server.get('/api/_/freshrelease/settings/fetch_linked_fr_projects', () => ({
		body: {
			projects: [],
			meta: {
				"total": 0,
				"total_pages": 0,
				"page": 1
			}
		},
		status: 200
	}));

  server.get('/api/_/freshrelease/settings/linked_issues', () => ({
		body: {
			issues: [],
			meta: {
				"total": 0,
				"total_pages": 0,
				"page": 1
			}
		},
		status: 200
	}));

	server.get('/api/_/freshrelease/settings/suggest_reporters', () => ({
		users: usersList,
		meta: {
			"total": 1,
			"total_pages": 1,
			"page": 1
		},
		status: 200
	}));

	server.get('/api/_/freshrelease/settings/suggest_assignees', () => ({
		body: {
			meta: {
				"total": 1,
				"total_pages": 1,
				"page": 1
			},
			users: usersList
		},
		status: 200
	}));

	server.get('/api/_/freshrelease/settings/fetch_issue_priorities', () => ({
		body: {
			"priorities": priorities
		}
	}));

	server.get('/api/_/freshrelease/settings/fetch_issue_types', () => ({
		body: {
			"issue_types": issueTypes
		}
	}));

	server.get('/api/_/freshrelease/settings/list_project_templates', () => ({
		"projects": [],
		"meta": {
				"total": 0,
				"total_pages": 0,
				"page": 1
		},
		status: 200
	}));

	server.get('/api/_/freshrelease/settings/fetch_projects', () => ({
		body: {
			"projects": projects,
			"users": usersList
		},
		status: 200
	}));

	server.get('/api/_/freshrelease/settings/suggest_issues', () => ({
		body: {
			issues: [issues],
			issue_types: issueTypes
		},
		status: 200
	}));

	server.post('/api/_/freshrelease/settings/link_fr_project', () => ({
		body: { users: [], project: projects[0] },
		status: 200
	}));

	server.post('/api/_/freshrelease/settings/unlink_issue', () => ({
		body: { success: true },
		status: 200
	}));

	server.post('/api/_/freshrelease/settings/unlink_fr_project', () => ({
		body: { success: true },
		status: 200
	}));

	server.post('/api/_/freshrelease/settings/create_fr_project', () => {
		return {
			body: {
				project: {
					"id": 1,
					"name": "Test ticket (With all custom fields set)",
					"key": "RFADM1",
					"description": null,
					"start_date": "2022-08-18T05:00:00.000Z",
					"end_date": "2022-08-28T04:59:59.000Z",
					"progress": {
						"todo": 0,
						"in_progress": 0,
						"done": 0
					},
					"created_at": "2022-08-18T17:46:01.000Z",
					"archived_at": null,
					"actual_start_date": null,
					"actual_end_date": null,
					"template_flag": false,
					"project_category": 1,
					"priority": "medium",
					"state": "Initializing",
					"status": "Yet to start",
					"owner_id": 1000000002,
					"user_ids": [
						1000000002
					]
				},
				users: usersList
			},
			status: 200
		}
	});

	server.post('/api/_/freshrelease/settings/create_issue', () => {
		return {
			body: {
				'issue': issues
			},
			status: 200
		}
	});

	server.get('/api/_/freshrelease/settings/slack-channels', () => {
		return {
			collab_enabled: false,
			slack_channels: []
		}
	});

	server.put('/api/_/freshrelease/settings/assign_multiple', () => {
		return { errors: [] }
	});
}
