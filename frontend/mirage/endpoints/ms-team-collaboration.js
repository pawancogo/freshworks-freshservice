import { aggregatedList, groupParents, channels, meetings } from 'freshservice/mirage/fixtures/ms-teams-collaboration';
import conversations from "freshservice/mirage/fixtures/ms-teams-thread-conversation";
import AgentGroups from 'freshservice/mirage/fixtures/agents_groups';
import collaborationConfig from 'freshservice/mirage/constants/collaboration-config';

export default function msTeamCollaborationRoutes(server) {
	server.get('api/_/collaboration/threads', () => {
		return aggregatedList;
	})

	server.post('api/_/collaboration/thread', () => {
		return;
	})

	server.get('api/_/collaboration/group-parents', () => {
		if (server.serviceBotInstalled) {
			let groupParentsArr = groupParents.data.items;
			let modifiedArr = groupParentsArr.map((groupParent) => {
				return {...groupParent, is_bot_present: true}
			})
			return {
				data: {
					items: modifiedArr
				}
			}
		}
		return groupParents;
	})

	server.get('api/_/collaboration/groups', () => {
		if (server.singleGroupOnly) {
			return {
				data: {
					items: [channels.data.items[0]]
				}
			}
		}
		return channels;
	})

	server.post('api/_/collaboration/group-parent/:realm_team_id/add-bot', () => {
		return;
	});

	server.post('api/_/collaboration/group', () => {
		return;
	})

	server.post('api/_/tickets/:ticket_id/collab-note', (schema, request) => {
		let requestObj = JSON.parse(request.requestBody);
		return {
			conversation: {
				id: 123,
				body: requestObj.body,
				private: requestObj.private
			}
		}
	})

	server.get('api/_/collaboration/:id/conversations', { data: { items: conversations } }, 200);

	server.get('api/_/collaboration/meetings', () => {
		return { meetings }
	})

	server.get('api/_/servicebot/filter-user', (schema) => {
		server.createList('ms-team-user', 3);
		const teamsUsers = schema.db.msTeamUsers;
		return {
			data: { items: teamsUsers }
		}
	})

	server.get('api/_/collaboration/123/conv-summary', () => {
		return;
	})

	server.get('api/_/bootstrap/agents_groups', () => {
		return { ...AgentGroups }
	})

	server.get('api/_/collaboration-config', () => {
		return collaborationConfig;
	})

}
