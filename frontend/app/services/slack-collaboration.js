import { inject as service } from '@ember/service';
import CommonCollaborationService from './common-collaboration';

export default class SlackCollaborationService extends CommonCollaborationService {
	@service fetch;
	@service intl;
	@service store;

	formatSlackUsers(users) {
		const modifiedArr = [];
		users.forEach((user) => {
			const userDetails = user.realms.slack;
			const obj = {
				name: `${userDetails.first_name} ${userDetails.last_name || ''}`,
				email: user.email,
			};
			modifiedArr.push(obj);
		});
		return modifiedArr;
	}

	async addBotToChannel(channelId, tool, channelType) {
			return await this.fetch.request(
				`collaboration/group-parent/${channelId}/add-bot?tool=${tool}&type=${channelType}`,
				{
					method: 'POST',
				}
			);
	}

	async getSlackChannels(request) {
			const channels = await super.getGroups(request);
			const privateChannels = [];
			const publicChannels = [];
			channels.forEach((channel) => {
				if (channel.type === 'PUBLIC') {
					publicChannels.push(channel);
				} else {
					privateChannels.push(channel);
				}
			});
			return [].concat(privateChannels, publicChannels);
	}

	async postMessage(request, isBotPresent = true) {
		try {
			if (!isBotPresent) {
				await this.addBotToChannel(
					request.realm_channel_id,
					request.tool,
					request.channel_type
				).then((res) => {
					request.group_id = res?.data?.item?.id;
				});
			}
			await super.createCollaboration(request);
			return await super.executeWithRetries(async () => {
				const collaborationListResponse = await super.getCollabListAPI({
					tool: request.tool,
					context: request.context,
					context_id: request.context_id,
				});
				const newCollab = collaborationListResponse.find((collab) => {
					return collab.group_id === request.group_id;
				});
				if (!newCollab || !newCollab.realm_thread_url) {
					throw 'Collab thread not started';
				}
				let formattedResponse = {
					id: newCollab.id,
					type: 'slack-collaboration',
					attributes: {
						groupId: newCollab.group_id,
						realmThreadUrl: newCollab.realm_thread_url,
						realmChannelName: newCollab.realm_channel_name,
						realmChannelUrl: newCollab.realm_channel_url,
						members: newCollab.members?.items || [],
						memberCount: newCollab.members?.count || 0,
						initiator: newCollab.initiator
					},
				};

				let existingCollab = this.store
					.peekAll('slack-collaboration')
					.findBy('groupId', formattedResponse.attributes.groupId);
				existingCollab && existingCollab.unloadRecord();

				return this.store.push({ data: formattedResponse });
			}, 2);
		} catch (err) {
			if (err.error_type === 'ENTITY_NOT_FOUND') {
				throw this.intl.t('fs.collaborate.slack.user_not_in_channel_error');
			}
			if (err.errors?.[0]?.code === 'access_denied') {
				throw this.intl.t('fs.tickets.errors.invalid_privilege');
			}

			super.handleOperationNotAllowed(err, request.tool);
		}
	}

	async createChannel(request) {
		try {
			const res = await super.createNewGroup(request);
			if(!res.data?.item) {
				throw Error();
			}
			return res.data.item;
		} catch (err) {
			if (err.error_type === 'RESOURCE_ALREADY_EXISTS') {
				throw this.intl.t('collab_widget.channel_name_error');
			}
			super.handleOperationNotAllowed(err, request.tool);
		}
	}

	async getSlackUsers(search) {
		return await this.fetch
			.request(`servicebot/filter-user?search_term=${search}&tool=slack`)
			.then((res) => {
				if (Array.isArray(res?.data?.items)) {
					return this.formatSlackUsers(res.data.items);
				}
			})
			.catch(() => {
				throw this.intl.t('fs.errors.something_went_wrong');
			});
	}
}
