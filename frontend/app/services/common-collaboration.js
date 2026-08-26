import Service from '@ember/service';
import { inject as service } from '@ember/service';
import { later } from '@ember/runloop';
import { APP_LIST, OPERATION_NOT_ALLOWED } from 'freshservice/constants/collaboration';
import { htmlSafe } from '@ember/template';
export default class CommonCollaborationService extends Service {

	@service fetch;
	@service intl;
	@service store;

	delay(time) {
		return new Promise(function (resolve) {
			later(this, resolve, time);
		});
	}

	handleOperationNotAllowed(err, tool) {
		if(err.errors?.[0]?.code === OPERATION_NOT_ALLOWED || err.error_type === 'NOT_AUTHORIZED') {
			let app  = APP_LIST.find(app => app.key === tool);
			throw htmlSafe(this.intl.t('fs.collaborate.collab_widget.channel_user_err', {app: app.title || ''}));
		}
		if(err.errors?.[0]?.message) {
			throw (htmlSafe(err.errors?.[0]?.message))
		} else {
			throw (this.intl.t('fs.errors.something_went_wrong'))
		}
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

	async getGroups(request) {
		try {
			let response = await this.fetch.request(`collaboration/groups?tool=${request.tool}${request.group_parent_id ? `&group_parent_id=${request.group_parent_id}` : ''}`);
			let groups = response.data.items;
			if(!groups) {
				throw this.intl.t('fs.errors.something_went_wrong');
			}
			return groups
		}
		catch(err) {
			this.handleOperationNotAllowed(err, request.tool);
		}
	}

	async createCollaboration(request) {
			return await this.fetch.request('collaboration/thread', {
				method: 'POST',
				body: request
			})
	}

	async createNewGroup(request) {
		return await this.fetch.request('collaboration/group', {
			method: 'POST',
			body: request
		})
	}

	async removeCollabThread(request) {
		try {
			await this.fetch.request(
				`collaboration/threads?context_id=${request.context_id}&context=${request.context}&tool=${request.tool}&thread_id=${request.thread_id}&group_id=${request.group_id}`, {
					method: 'DELETE',
				}
			);
			await this.executeWithRetries(async () => {
				const collaborationListResponse = await this.getCollabListAPI({
					tool: request.tool,
					context: request.context,
					context_id: request.context_id,
				});   
				const deletedCollab = collaborationListResponse.find(collab => {
					return collab.id === request.thread_id
				});

				if (deletedCollab) {
					throw 'thread not deleted'
				}
			}, 2);
		} catch (err) {
			if(err.error_type === 'THREAD_NOT_FOUND') {
				throw this.intl.t('fs.collaborate.collab_widget.not_allowed');
			}
			this.handleOperationNotAllowed(err);
		}
	}

	async getThreadReplies(request) {
		try {
			let apiUrl = `collaboration/${request.threadId}/conversations?context_id=${request.contextId}&tool=${request.tool}&context=${request.context}&group_id=${request.groupId}`;
			if(request.nextCursor) {
				apiUrl = apiUrl + `&next_cursor=${request.nextCursor}`;
			}
			return await this.fetch.request(apiUrl);
		} catch (err) {
			if (err.error_type === 'FORBIDDEN' || err.error_type === 'GROUP_MEMBER_NOT_FOUND') {
				throw this.intl.t('fs.collaborate.collab_widget.import.access_denied');
			}
			this.handleOperationNotAllowed(err, request.tool);
		}
	}

	async addThreadAsNote(request) {
		try {
			if(request.conversation_thread_info.context === 'tickets') {
				return await this.fetch.request(`tickets/${request.conversation_thread_info.context_id}/collab-note`, {
					method: 'POST',
					body: request
				})
			}
		} catch (err) {
			this.handleOperationNotAllowed(err, request.tool);
		}
	}

	async generateThreadSummary(request) {
		try {
			return await this.fetch.request(`collaboration/${request.threadId}/conv-summary?tool=${request.tool}&context=${request.context}&context_id=${request.contextId}&group_id=${request.groupId}`, {
				method: 'GET'
			})
		} catch (err) {
			this.handleOperationNotAllowed(err, request.tool);
		}
	}

	/**
	 *  Prepare the appropriate endpoint and return.
	 *  If the operation is not allowed, it handles the error accordingly.
	 * @param {*} requestPayload
	 * @returns
	 */
	async importCommunicationAsNote(requestPayload) {
		const { communication } = requestPayload;
		try {
			return await this.fetch.request(
				`${communication.context}/${communication.context_id}/communication-note`,
				{
					method: 'POST',
					body: requestPayload,
				}
			);
		} catch (error) {
			this.handleOperationNotAllowed(error, requestPayload.tool);
		}
	}
}
