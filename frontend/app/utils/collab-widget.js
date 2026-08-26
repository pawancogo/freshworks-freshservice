import { set } from '@ember/object';
import { A } from '@ember/array';

import {
	CUSTOM_EMAIL_TYPE, OPTION_LABEL_PATH, getCustomEmailObj
} from 'freshservice/constants/common/groups-users-field';
import { NOTIFIER_TYPES } from 'freshservice/constants/common/communication';
import { EMAIL_REGEX } from 'freshservice/constants/app-constants';

/**
 * -> Fetching all communication notifiers name with respect to ID
 * -> For Agents: we have added forgotten user text in else part as agentsGroups service not provide forgotten users
 * @param {*} communication -> single communication
 * @param {*} agentsGroups -> service
 * @param {*} requesters -> All requesters (Already loaded and searched)
 * @param {*} intl -> service
 */
const setNotifiers = (communication, agentsGroups, requesters, intl) => {
	communication.communication_channels?.forEach((channel) => {
		channel.notifiers?.forEach((notifier) => {
			let returnObj;
			let forgottenUserText = intl.t('collab_widget.email.forgotten_user_text');
			let agent;
			let requester;
			let group;
			switch (notifier.type) {
				case NOTIFIER_TYPES.agent:
					agent = agentsGroups.agents?.find(agent => +agent.id === notifier.id);
					if (agent) {
						returnObj = agent;
					} else {
						notifier.displayName = forgottenUserText;
						returnObj = notifier;
					}
					break;
				case NOTIFIER_TYPES.requester:
					requester = requesters?.find(requester => requester.id == notifier.id);
					if (requester) {
						returnObj = requester;
					}
					break;
				case NOTIFIER_TYPES.agent_group:
					group = agentsGroups.groups?.find(group => +group.id === notifier.id);
					if (group) {
						returnObj = group;
					}
					break;
				case NOTIFIER_TYPES.custom_email:
					returnObj = getCustomEmailObj(notifier.address);
					break;
			}
			returnObj && communication.notifiers.push(returnObj);
		});
	});
};

const setUser = (communication, agentGroups, intl) => {
	const agent = agentGroups.agents?.find(agent => agent.email === communication.senderEmail);
  set(communication, 'sender', agent ? agent : { forgottenUser: true, displayName: intl.t('collab_widget.email.forgotten_user_text') });
};

/**
 * -> Get all requesters from requesters API (count 30) & users API
 * @param {*} store -> service
 * @param {*} requesterIds -> all requester notifiers IDs
 */
const getAllRequesters = async (store, requesterIds) => {
	let requesters = store.peekAll('requester');
	let loadedRequesterIds = requesters?.map(req => parseInt(req.id));
	let userIds = requesterIds?.filter(id => !loadedRequesterIds.includes(id)).join().toString();
	let users = userIds ? await store.query('requester', { id: userIds, reqType: 'userIds' }) : A([]);
	return [...users?.toArray(), ...requesters?.toArray()];
}

/**
 * -> Get all requester notifiers IDs
 * @param {*} communicationsList -> all communications
 */
const getRequesterIds = (communicationsList) => {
	let requesterNotifierIds = A([]);
	communicationsList.forEach((communication) => {
		communication.communication_channels?.forEach((channel) => {
			channel.notifiers?.forEach((notifier) => {
				if (notifier.type === 2) {
					requesterNotifierIds.push(notifier.id);
				}
			});
		});
	});
	return requesterNotifierIds.uniq();
}

const isValidNotifyItem = (notifyObj) => {
	return ['group', 'agent', 'requester'].includes(notifyObj?.constructor?.modelName) ||
		(notifyObj?.type === CUSTOM_EMAIL_TYPE && EMAIL_REGEX.test(notifyObj[OPTION_LABEL_PATH]))
}

const getMemberText = (members, count, intl) => {
	const membersFirstName = members.map(
		(member) => member.member_user_realm_name.split(' ')[0]
	);
	if (count > 2) {
		return intl.t('collab_widget.channel_members_text', {
			member1: membersFirstName[0],
			member2: membersFirstName[1],
			count: count - 2,
		});
	}
	if (count > 1) {
		return intl.t('collab_widget.channel_two_members_text', {
			member1: membersFirstName[0],
			member2: membersFirstName[1],
		});
	}
	return membersFirstName[0] || '';
};

export {
	setNotifiers,
	setUser,
	getAllRequesters,
	getRequesterIds,
	isValidNotifyItem,
	getMemberText
};
