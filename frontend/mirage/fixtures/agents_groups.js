/**
 * NOTE: Always ensure that the agent_ids in the groups are valid agent ids.
 */
export default {
	agents: [
		{
			id: 1,
			name: 'Support Man',
			email: 'sample@freshservice.com',
			deleted: false,
			member_of: [],
			group_ids: [],
			business_agent: false
		},
		{
			id: 4,
			name: 'Rachel',
			email: 'rachel@freshservice.com',
			deleted: true,
			member_of: [],
			group_ids: [],
			business_agent: false
		},
		{
			id: 17,
			name: 'Agent One',
			email: 'agent1@yopmail.com',
			deleted: false,
			member_of: [9,7],
			group_ids: [9,7],
			workspace_ids: [8],
			business_agent: true
		},
		{
			id: 18,
			name: 'Agent Two',
			email: 'agent2@yopmail.com',
			deleted: false,
			member_of: [],
			group_ids: [],
			business_agent: false
		},
		{
			id: 19,
			name: 'Agent Three',
			email: 'agent3@yopmail.com',
			deleted: false,
			member_of: [9],
			group_ids: [9],
			business_agent: false
		},
		{
			id: 20,
			name: 'Agent Four',
			email: 'agent4@yopmail.com',
			deleted: false,
			member_of: [],
			group_ids: [],
			business_agent: false
		},
		{
			id: 21,
			name: 'Thomas',
			email: 'thomas@yopmail.com',
			deleted: false,
			member_of: [9, 24, 25],
			group_ids: [9, 24, 25],
			workspace_ids: [2, 8],
			business_agent: false
		},
		{
			id: 2,
			name: 'Jack',
			email: 'jack@freshservice.com',
			deleted: false,
			member_of: [],
			group_ids: [],
			business_agent: false,
			time_zone: 'Eastern Time (US & Canada)'
		},
		{
			id: 30,
			name: 'Agent Five',
			email: 'agent5@yopmail.com',
			deleted: false,
			member_of: [9,7],
			group_ids: [9,7],
			workspace_ids: [8],
			business_agent: false
		}
	],
	groups: [
		{ id: 9, name: "Capacity Management Team", agent_ids: [17, 21], ocs_schedule_id: null, workspace_id: 8 },
		{ id: 5, name: "Change Team", agent_ids: [], ocs_schedule_id: 8, workspace_id: 23 },
		{ id: 7, name: "Database Team", agent_ids: [17, 30], ocs_schedule_id: null, workspace_id: 23 },
		{ id: 8, name: "Hardware Team", agent_ids: [], ocs_schedule_id: null },
		{ id: 1, name: "Incident Team", agent_ids: [], ocs_schedule_id: null },
		{ id: 2, name: "Major Incident Team", agent_ids: [], ocs_schedule_id: null },
		{ id: 4, name: "Problem Management Team", agent_ids: [], ocs_schedule_id: null },
		{ id: 6, name: "Release Team", agent_ids: [], ocs_schedule_id: null },
		{ id: 11, name: "Service Design Team", agent_ids: [], ocs_schedule_id: null },
		{ id: 3, name: "Service Request Fulfillment Team", agent_ids: [], ocs_schedule_id: null },
		{ id: 10, name: "Supplier Management Team", agent_ids: [], ocs_schedule_id: null },
		{ id: 12, name: "Legal - Capacity Management Team", agent_ids: [], ocs_schedule_id: null, workspace_id: 12 },
		{ id: 13, name: "Legal - Change Team", agent_ids: [], ocs_schedule_id: null, workspace_id: 12},
		{ id: 14, name: "Legal - Database Team", agent_ids: [], ocs_schedule_id: null, workspace_id: 12},
		{ id: 15, name: "Legal - Hardware Team", agent_ids: [], ocs_schedule_id: null, workspace_id: 12},
		{ id: 16, name: "Legal - Incident Team", agent_ids: [], ocs_schedule_id: null, workspace_id: 12},
		{ id: 17, name: "Legal - Major Incident Team", agent_ids: [], ocs_schedule_id: null, workspace_id: 12 },
		{ id: 18, name: "Legal - Problem Management Team", agent_ids: [], ocs_schedule_id: null, workspace_id: 12 },
		{ id: 19, name: "Legal - Release Team", agent_ids: [], ocs_schedule_id: null, workspace_id: 12 },
		{ id: 20, name: "HR - Capacity Management Team", agent_ids: [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26], ocs_schedule_id: null },
		{ id: 21, name: "HR - Change Team", agent_ids: [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26], ocs_schedule_id: 8 },
		{ id: 22, name: "HR - Database Team", agent_ids: [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26], ocs_schedule_id: null },
		{ id: 23, name: "HR - Hardware Team", agent_ids: [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27], ocs_schedule_id: null },
		{ id: 24, name: "Change Team", agent_ids: [21], ocs_schedule_id: null, workspace_id: 2 },
		{ id: 25, name: "Database Team", agent_ids: [21], ocs_schedule_id: null, workspace_id: 2 },
	]
};
