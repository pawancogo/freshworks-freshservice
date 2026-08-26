import { inject as service } from '@ember/service';
import { later } from '@ember/runloop';
import CommonCollaborationService from './common-collaboration';

export default class CollaborationService extends CommonCollaborationService {
	@service fetch;
	@service intl;
	@service store;

	async getCollabListAPI(request) {
		try {
			let response = await this.fetch.request(
				`collaboration/threads?context_id=${request.context_id}&context=${request.context}&tool=${request.tool}`
			);
				const listByGroupId = {};
				if (Array.isArray(response.data?.items)) {
					response.data.items.forEach(item => {
						if (
							!listByGroupId[item.conversation.group_id] ||
							Number(item.id) >
								Number(listByGroupId[item.conversation.group_id].id)
						) {
							listByGroupId[item.conversation.group_id] = {
								id: item.id,
								group_id: item.conversation.group_id,
								group_parent_id: item.conversation.group_parent_id,
								realm_thread_url: item.realm_thread_url,
								realm_channel_name: item.conversation.realm_channel_name,
								realm_channel_url: item.conversation.realm_channel_url,
								members: item.members?.items || [],
								member_count: item.members?.count || 0,
								initiator: item.initiator
							};
						}
					});
				}
				const sortedCollabList = Object.values(listByGroupId).sort((a,b) => Number(b.id) - Number(a.id));
				return sortedCollabList;
		} catch {
			throw this.intl.t('fs.errors.something_went_wrong');
		}
	}

	async getGroupParents(request) {
		try {
			let response = await this.fetch.request(`collaboration/group-parents?tool=${request.tool}`);
			let groupParents = response.data.items;
			if(!groupParents) {
				throw this.intl.t('fs.errors.something_went_wrong');
			}
			return groupParents
		}
		catch(err) {
			super.handleOperationNotAllowed(err, request.tool);
		}
	}

	async getGroups(request) {
		try {
			let response = await this.fetch.request(`collaboration/groups?tool=${request.tool}&group_parent_id=${request.group_parent_id}`);
			let groups = response.data.items;
			if(!groups) {
				throw this.intl.t('fs.errors.something_went_wrong');
			}
			return groups
		}
		 catch(err) {
			super.handleOperationNotAllowed(err, request.tool);
		}
	}

	delay(time) {
		return new Promise(function (resolve) {
			later(this, resolve, time);
		});
	}

	async executeWithRetries(callback, maxAttempts, attemptCompleted = 0) {
		try {
			const delayTime = 1000 + (attemptCompleted * 1000);
			attemptCompleted++;
			await this.delay(delayTime);
			return await callback();
		} catch(err) {
			if(attemptCompleted < maxAttempts) {
				return await this.executeWithRetries(callback, maxAttempts, attemptCompleted);
			}
			else {
				throw new Error(err);
			}
		}
	}

	async postMessage(request) {
		try {
			await this.fetch.request('collaboration/thread', {
				method: 'POST',
				body: request
			})
			return await this.executeWithRetries(async () => {
				const collaborationListResponse = await this.getCollabListAPI({
					tool: request.tool,
					context: request.context,
					context_id: request.context_id
				});
				const newCollab = collaborationListResponse.find(collab => {
					return collab.group_id === request.group_id
				});
				if (!newCollab || !newCollab.realm_thread_url) {
					throw 'Collab thread not started'
				}
				let formattedResponse = {
					id: newCollab.id,
					type: 'ms-teams-collaboration',
					attributes: {
						groupId: newCollab.group_id,
						groupParentId: newCollab.group_parent_id,
						realmThreadUrl: newCollab.realm_thread_url,
						realmChannelName: newCollab.realm_channel_name,
						realmChannelUrl: newCollab.realm_channel_url,
						members: newCollab.members?.items || [],
						memberCount: newCollab.members?.count || 0,
						initiator: newCollab.initiator
					}
				}

				let existingCollab = this.store.peekAll('ms-teams-collaboration').findBy('groupId', formattedResponse.attributes.groupId);
				existingCollab && existingCollab.unloadRecord();

				return this.store.push({ data: formattedResponse });
			}, 2);
		} catch(err) {

				if (err.errors?.[0]?.code === 'access_denied') {
					throw this.intl.t('fs.tickets.errors.invalid_privilege');
				}

				super.handleOperationNotAllowed(err, request.tool);
		}
	}

	async createNewGroup(request, context) {
		try {
			await this.fetch.request(`collaboration/group?context=${context}`, {
				method: 'POST',
				body: request
			})
			return await this.executeWithRetries(async() => {
				let groups = await this.getGroups(request);
				let createdGroup = groups.find(group => group.realm_channel_name === request.realm_channel_name);
				if(!createdGroup) {
					throw 'Group not created'
				}
				return createdGroup
			}, 2)
		} catch (err) {
			super.handleOperationNotAllowed(err, request.tool);
		}
	}

	async getMeetings(request) {
		try {
			let response =  await this.fetch.request(
				`collaboration/meetings?context_id=${request.context_id}&context=${request.context}&tool=${request.tool}`
			);
			if (!response.meetings) return []
			return response.meetings;
		} catch(err) {
			this.handleOperationNotAllowed(err);
		}
	}

	async createMeeting(request) {
		try {
			let response =  await this.fetch.request('collaboration/meeting', {
				method: 'POST',
				body: request
			})
			return response.data?.item;
		} catch (err) {
			this.handleOperationNotAllowed(err);
		}
	}

	async removeMeeting(request) {
		try {
			return await this.fetch.request(
				`collaboration/meeting?meeting_id=${request.meeting_id}&tool=${request.tool}&context_id=${request.context_id}&context=${request.context}`, {
					method: 'DELETE'
				}
			);
		} catch(err) {
			this.handleOperationNotAllowed(err);
		}
	}

	formatTeamsUsers(users) {
		const modifiedArr = [];
		users.forEach((user) => {
			const userDetails = user.realms.ms_teams;
			const obj = {
				name: `${userDetails.first_name} ${userDetails.last_name || ''}`,
				email: user.email,
			};
			modifiedArr.push(obj);
		});
		return modifiedArr;
	}

	async getUsers(search) {
		return await this.fetch
			.request(`servicebot/filter-user?search_term=${search}&tool=ms_teams`)
			.then((res) => {
				if (Array.isArray(res?.data?.items)) {
					return this.formatTeamsUsers(res.data.items);
				}
			})
			.catch(() => {
				throw this.intl.t('fs.errors.something_went_wrong');
			});
	}
}
