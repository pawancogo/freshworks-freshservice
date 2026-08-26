import { A } from '@ember/array';
import { extractEmailFromAngularTag } from 'freshservice/utils/common';
import { intersection } from 'freshservice/utils/set-utils';

/**
 *
 * @param {*} Object
 * @returns
 * - Adds a email/group to the current emails/group list
 * - For notes it adds group to currentGroups, for other cases it adds to currentEmails
 * - Handles duplicate
 */
export const onAtMentionAdded = ({ item, currentEmails, currentGroups, isNotes, notesAtMentionedEmails = {} }) => {
	let selectedAtMentionedUser = Object.assign({}, item, { isValid: true });

	currentGroups = currentGroups || A([]);
	currentEmails = currentEmails || A([]);
	let isDuplicate = false;
	if (isNotes && item.isGroup) {
		isDuplicate = currentGroups.find((cc) => {
			return cc.id === item.id;
		});
	} else {
		isDuplicate = currentEmails.find((cc) => {
			if (item.isGroup && cc.isGroup) return cc.id === item.id;
			if (isNotes) return selectedAtMentionedUser.email === extractEmailFromAngularTag(cc);
			return selectedAtMentionedUser.email === extractEmailFromAngularTag(cc.email);
		})
	}
	if(!isDuplicate) {
		selectedAtMentionedUser.addedViaMention = true;
		if (isNotes && item.isGroup) {
			currentGroups.pushObject(selectedAtMentionedUser);
		} else {
			currentEmails.pushObject(isNotes ? selectedAtMentionedUser.details : selectedAtMentionedUser);
		}
		if (isNotes && notesAtMentionedEmails && !item.isGroup) {
			notesAtMentionedEmails[selectedAtMentionedUser.email] = true;
		}
	}
	return {
		emails: currentEmails,
		groups: currentGroups,
		notesAtMentionedEmails,
	}
}

/**
 *
 * @param {*} Object
 * @returns emails and atmentioned emails for notes
 * - When a group has to be expanded and users are added at a bulk, we use this function
 * - which iterates through emsils and handles duplicate emails
 * - and marks addedViaMention for newly added mentions
 */
export const onGroupExpand = ({
	userEmails = [],
	currentEmails,
	isNotes,
	notesAtMentionedEmails
}) => {
	let currEmails = currentEmails || A([]);

	const emails = userEmails.reduce((acc, _user) => {
		const values = onAtMentionAdded({
			item: _user,
			currentEmails: acc,
			isNotes,
			notesAtMentionedEmails
		});
		return values.emails;
	}, currEmails);

	return { emails, notesAtMentionedEmails }
}

/**
 *
 * @param {*} Object
 * @returns returns list of emails
 * - Removes only users from the currentEmails
 * - It handles when email has been added via cc input box
 * - Handles for notes page
 */
const _removeUsers = ({ removeEmailList, currentEmails, isNotes, notesAtMentionedEmails }) => {
	if (!removeEmailList || removeEmailList?.size === 0) return currentEmails;
	const toBeRemovedCcEmails = currentEmails?.filter((cc) => {
		if (isNotes && !notesAtMentionedEmails?.[extractEmailFromAngularTag(cc)]) return false;
		if (!isNotes && !cc.addedViaMention) return false;
		if (cc.isGroup) return false;
		return removeEmailList.has(isNotes ? extractEmailFromAngularTag(cc) : cc.email);
	});
	currentEmails.removeObjects(toBeRemovedCcEmails);
	return currentEmails;
}

/**
 *
 * @param {*} Object
 * @returns emails
 * - Removes groups from currentGroups and returns the list
 */
const _removeGroups = ({ removeGroupList, currentGroups }) => {
	if (!removeGroupList?.size) return currentGroups;
	const toBeRemovedCcGroups = currentGroups?.filter((cc) => {
		return cc.isGroup && removeGroupList.has(`${cc.id}`);
	});
	return currentGroups.removeObjects(toBeRemovedCcGroups);
}

/**
 *
 * @param {*} Object
 * @returns emails
 * Iterates through each email and checks if they are not in any group or not mentioned in editor too
 */
const _filterUsersToRemove = ({
	removeEmailList = new Set(),
	removeGroupList = new Set(),
	agentToGroupMap = {},
	cachedAtMentionedEmails = new Set()
}) => {
	const newRemoveEmails = new Set();
	removeEmailList.forEach(email => {

		const groupsToRemove = intersection(agentToGroupMap[email], removeGroupList);
		const removedFromAllGroups = (agentToGroupMap[email]?.size || 0) === groupsToRemove?.size;
		// iternate through each group and delete group from `agentToGroupMap`
		groupsToRemove.forEach(group => {
			agentToGroupMap[email].delete(group);
			if (agentToGroupMap[email].size === 0) {
				delete agentToGroupMap[email];
			}
		});

		// ensure the email is not present as part of any group and user at mentions
		if (removedFromAllGroups && !cachedAtMentionedEmails.has(email)) {
			newRemoveEmails.add(email);
		}
	});
	return newRemoveEmails;
}

/**
 *
 * @param {*} Object
 * @returns list of users to remove
 * - Finds users based on the removed Email list first
 * then it iterates through each agents of each group and adds the users to the set
 */
const _findUsersToRemove = ({
	removeEmailList,
	removeGroupList,
	groupToAgentMap,
	agentToGroupMap,
	cachedAtMentionedEmails
}) => {
	// iterate through emails removed from editor and filter items to remove
	let usersToRemove = _filterUsersToRemove({
		removeEmailList,
		removeGroupList,
		agentToGroupMap,
		cachedAtMentionedEmails
	});

	if (removeGroupList?.size > 0) {
		removeGroupList.forEach(groupId => {
			// iterate through emails belonging to `groupId` and filter items to remove
			const groupsUserToRemove = _filterUsersToRemove({
				removeEmailList: groupToAgentMap?.[groupId],
				removeGroupList,
				agentToGroupMap,
				cachedAtMentionedEmails
			});

			if (groupToAgentMap?.[groupId]) {
				delete groupToAgentMap?.[groupId];
			}

			usersToRemove = new Set([...usersToRemove, ...groupsUserToRemove]);
		});
	}
	return usersToRemove;
}

/**
 *
 * @param {object} Object
 * @returns object
 * onAtMentionRemoved removes emails and agent emails based on groups that are at-mentioned in the CC
 */
export const onAtMentionRemoved = ({
	removeEmailList,
	removeGroupList,
	currentEmails,
	currentGroups,
	isNotes,
	notesAtMentionedEmails,
	groupToAgentMap = {},
	agentToGroupMap = {},
	cachedAtMentionedEmails,
}) => {
	// 1. Check if users are in more than 1 group,
	// 2. if the user is in more than 1 group then check if all the groups are in remove group list
	// **** Removing users based on group ****
	// 3. Retrieve all users from the group
	// 4. Check if the user belonging groups are being removed
	// 5. Cross check with current set of users and group in editor
	// 6. Cross check if the user is added manually
	// 7. create new map for agent-group relationship
	const usersToRemove = _findUsersToRemove({
		removeEmailList,
		removeGroupList,
		groupToAgentMap,
		agentToGroupMap,
		cachedAtMentionedEmails,
	});
	const emails = _removeUsers({
		removeEmailList: usersToRemove,
		currentEmails,
		groupToAgentMap,
		agentToGroupMap,
		isNotes,
		notesAtMentionedEmails,
	});

	const groups =  _removeGroups({
		removeGroupList,
		currentGroups: isNotes ? currentGroups : emails
	});

	return {
		emails: isNotes ? emails : groups,
		groups,
		agentGroupMaps: {
			groupToAgentMap,
			agentToGroupMap
		}
	 };
}
