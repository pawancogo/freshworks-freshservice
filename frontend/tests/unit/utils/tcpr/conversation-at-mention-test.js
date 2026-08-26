import { module, test } from 'qunit';
import { A } from '@ember/array';
import {
	onGroupExpand,
	onAtMentionAdded,
	onAtMentionRemoved,
} from 'freshservice/utils/tcpr/conversation-at-mention';

function convertSetsToArrays(obj) {
	const result = {
		groupToAgentMap: {},
		agentToGroupMap: {},
	};
	for (let key in obj.groupToAgentMap) {
			result.groupToAgentMap[key] = Array.from(obj.groupToAgentMap[key]).sort();
	}
	for (let key in obj.agentToGroupMap) {
		result.agentToGroupMap[key] = Array.from(obj.agentToGroupMap[key]).sort();
}
	return result;
}

module('Unit | tcpr/conversation-at-mention', (hooks) => {
	hooks.beforeEach(function () {
		this.user1 = { id: "1", details: 'User One <user1@example.com>', email: 'user1@example.com', name: 'User One' };
		this.user2 = { id: "2", details: 'User Two <user2@example.com>', email: 'user2@example.com', name: 'User Two' };
		this.group1 = { id: 'g1', name: 'Group One', details: 'Group One', isGroup: true };
		this.group2 = { id: 'g2', name: 'Group Two', details: 'Group Two', isGroup: true };

		this.existingEmail1 = { id: '3', name: 'Existing User One', details: 'Existing User One <existing1@example.com>', email: 'existing1@example.com', addedViaMention: false };
		this.existingEmail2 = { ...this.user2, addedViaMention: false };

		this.existingGroups1 = { id: 'g3', name: 'Group Existing 1', details: 'Group Existing 1', isGroup: true, addedViaMention: true };
		this.existingGroups2 = { id: 'g2', name: 'Group Two', details: 'Group Two', isGroup: true, addedViaMention: true };

		this.currentEmails = A([this.existingEmail1, this.existingEmail2]);
		this.currentGroups = A([this.existingGroups1, this.existingGroups2]);

		this.groupToAgentMap = {
			[this.existingGroups2.id]: new Set([this.existingEmail1.email, this.existingEmail2.email])
		};

		this.agentToGroupMap = {
			[this.existingEmail1.email]: new Set([this.existingGroups2.id]),
			[this.existingEmail2.email]: new Set([this.existingGroups2.id]),
		};
	});

	test('it adds users in bulk with correct properties', function (assert) {
		const userEmails = [this.user1, this.user2];
		let result = onGroupExpand({ userEmails, fromGroup: '1' });

		assert.equal(result.emails.length, 2, 'Should add both new users');
		assert.ok(result.emails.findBy('email', this.user1.email).isValid, 'User 1 should be valid');
		assert.ok(result.emails.findBy('id', this.user2.id).isValid, 'User 2 should be valid');

		// Handle potential duplicates correctly
		const duplicateUserEmails = userEmails;
		result = onGroupExpand({ userEmails: duplicateUserEmails, fromGroup: 'myGroup', currentEmails: A([this.user1]) });
		assert.equal(result.emails.length, 2, 'Should not add duplicates');

		result = onGroupExpand({
			userEmails: userEmails,
			fromGroup: 'myGroup',
			currentEmails: A(this.currentEmails.map(i => i.details)),
			isNotes: true,
		});
		assert.equal(result.emails.length, 3, 'Should add items');

		result = onGroupExpand({
			userEmails,
			fromGroup: '1',
			notesAtMentionedEmails: {},
			isNotes: true
		});
		assert.deepEqual(result.notesAtMentionedEmails, userEmails.reduce((acc, item) => ({
			...acc,
			[item.email]: true,
		}), {}))
	});

	test('it adds a single user with correct properties (CC open)', function (assert) {
		let result = onAtMentionAdded({
			item: this.user1,
			currentEmails: this.currentEmails,
			currentGroups: this.currentGroups,
			hasCc: true
		});

		assert.equal(result.emails.length, 3, 'Should add the user');
		assert.ok(result.emails.findBy('email', this.user1.email).isValid, 'User should be valid');
		assert.ok(result.emails.findBy('email', this.user1.email).addedViaMention, 'User should be marked as added via mention');

		result = onAtMentionAdded({
			item: this.group1,
			currentEmails: this.currentEmails,
			currentGroups: this.currentGroups,
			hasCc: true
		});
		assert.ok(result.emails.findBy('details', this.group1.details).isValid, 'group should be valid');
		assert.ok(result.emails.findBy('details', this.group1.details).addedViaMention, 'group should be marked as added via mention');
	});

	test('it adds a single user/group with correct properties (CC new)', function (assert) {
		let result = onAtMentionAdded({ item: this.user2, hasCc: false });

		assert.equal(result.emails.length, 1, 'Should add the user');
		assert.ok(result.emails.findBy('id', this.user2.id).isValid, 'User should be valid');
		assert.ok(result.emails.findBy('id', this.user2.id).addedViaMention, 'User should be marked as added via mention');

		result = onAtMentionAdded({ item: this.group2, hasCc: false });

		assert.equal(result.emails.length, 1, 'Should add to groups');
		assert.ok(result.emails.findBy('id', this.group2.id).isValid, 'group should be valid');
		assert.ok(result.emails.findBy('id', this.group2.id).addedViaMention, 'group should be marked as added via mention');

		result = onAtMentionAdded({ item: this.user2, hasCc: false, isNotes: true });
		assert.equal(result.emails.length, 1, 'Should add the user');
		assert.ok(result.emails.find(email => email === this.user2.details), 'User should be inserted');

		result = onAtMentionAdded({ item: this.group2, hasCc: false, isNotes: true });
		assert.equal(result.groups.length, 1, 'Should add the group');
		assert.ok(result.groups.find(group => group.id === this.group2.id).isValid, 'group should be valid');
		assert.ok(result.groups.find(group => group.id === this.group2.id).addedViaMention, 'group should be marked as added via mention');
	});

	test('it handles duplicate emails/groups', function (assert) {
		let result = onAtMentionAdded({ item: this.user1, currentEmails: this.currentEmails });
		let duplicateResult = onAtMentionAdded({ item: this.user1, currentEmails: result.emails });
		assert.equal(duplicateResult.emails.length, 3, 'Should not add duplicate');

		result = onAtMentionAdded({ item: this.group1, currentEmails: A([...result.emails, ...this.currentGroups]), currentGroups: this.currentGroups });
		duplicateResult = onAtMentionAdded({ item: this.group1, currentEmails: result.emails, currentGroups: result.groups });
		assert.equal(duplicateResult.emails.length, 6, 'Should not add duplicate');

		// Testing for notes
		result = onAtMentionAdded({ item: this.user1, currentEmails: A(this.currentEmails.map(i => i.details)), isNotes: true });
		duplicateResult = onAtMentionAdded({ item: this.user1, currentEmails: result.emails, isNotes: true });
		assert.equal(duplicateResult.emails.length, 3, 'Should not add duplicate');

		result = onAtMentionAdded({
			item: this.group1,
			currentEmails: A(duplicateResult.emails.map(i => i.details)),
			currentGroups: this.currentGroups,
			hasCc: true,
			isNotes: true
		});
		duplicateResult = onAtMentionAdded({
			item: this.group1,
			currentEmails: result.emails,
			currentGroups: result.groups,
			hasCc: true,
			isNotes: true
		});
		assert.equal(duplicateResult.groups.length, 3, 'Should not add duplicate');
	});

	test('it removes users from the currentEmails list', function (assert) {
		const removeEmailList = new Set([this.user2.email]);
		const result = onAtMentionRemoved({
			removeEmailList,
			currentEmails: this.currentEmails,
			groupToAgentMap: {},
			agentToGroupMap: {},
			cachedAtMentionedEmails: new Set([this.user1.email]),
			cachedAtMentionedGroups: new Set(),
		 });
		assert.equal(result.emails.length, 2, 'Should remove the user');
		assert.notOk(result.emails.includes(this.user1.email), 'User 1 should be removed');
	});

	test('it removes groups from the currentEmails list', function (assert) {
		const removeGroupList = new Set([`${this.existingGroups2.id}`]);
		let result = onAtMentionRemoved({
			removeGroupList,
			currentEmails: this.currentGroups,
			groupToAgentMap: {},
			agentToGroupMap: {},
		});

		assert.equal(result.emails.length, 1, 'Should remove the group');
		assert.notOk(result.emails.map(i => i.email).includes(this.existingEmail2.email), 'Group should be removed');
	});

	test('it removes emails from the currentEmails list when group is removed', function (assert) {
		const removeGroupList = new Set([`${this.existingGroups2.id}`]);
		let result = onAtMentionRemoved({
			removeGroupList,
			currentEmails: this.currentEmails,
			groupToAgentMap: Object.assign({}, this.groupToAgentMap),
			agentToGroupMap: Object.assign({}, this.agentToGroupMap),
		});

		assert.equal(result.emails.length, 2, 'Should not remove the emails since its not added via at-mention');

		result = onAtMentionRemoved({
			removeGroupList,
			currentEmails: A(this.currentEmails.map(i => ({ ...i, addedViaMention: true }))),
			groupToAgentMap: Object.assign({}, this.groupToAgentMap),
			agentToGroupMap: Object.assign({}, this.agentToGroupMap),
		});
		assert.equal(result.emails.length, 0, 'Should remove all emails');
		result = onAtMentionRemoved({
			removeGroupList,
			currentEmails: A([...this.currentEmails, this.user1].map(i => ({ ...i, addedViaMention: true }))),
			groupToAgentMap: Object.assign({}, this.groupToAgentMap),
			agentToGroupMap: Object.assign({}, this.agentToGroupMap),
		});
		assert.equal(result.emails.length, 1, 'Should not remove user 1');
		assert.equal(result.emails[0].email, this.user1.email, 'Match user 1');
	});

	test('Validate based on cached at mentions', function (assert) {
		const removeGroupList = new Set([this.existingGroups2.id]);
		let result;
		// Remove group and clean up the agent-group maps
		result = onAtMentionRemoved({
			removeGroupList: new Set([this.existingGroups2.id]),
			currentEmails: this.currentEmails,
			groupToAgentMap: {
				[this.existingGroups2.id]: new Set([this.existingEmail1.email, this.existingEmail2.email])
			},
			agentToGroupMap: {
				[this.existingEmail1.email]: new Set([this.existingGroups2.id]),
				[this.existingEmail2.email]: new Set([this.existingGroups2.id]),
			},
			cachedAtMentionedEmails: new Set(),
		});

		assert.deepEqual(convertSetsToArrays(result.agentGroupMaps), convertSetsToArrays({
			groupToAgentMap: {},
			agentToGroupMap: {},
		}));

		result = onAtMentionRemoved({
			removeGroupList,
			currentEmails: A(this.currentEmails.map(i => ({ ...i, addedViaMention: true }))),
			groupToAgentMap: {
				[this.existingGroups2.id]: new Set([this.existingEmail1.email, this.existingEmail2.email])
			},
			agentToGroupMap: {
				[this.existingEmail1.email]: new Set([this.existingGroups2.id]),
				[this.existingEmail2.email]: new Set([this.existingGroups2.id]),
			},
			cachedAtMentionedEmails: new Set([this.currentEmails[0].email]),
		});

		assert.deepEqual(convertSetsToArrays({
			groupToAgentMap: {},
			agentToGroupMap: {},
		}), convertSetsToArrays(result.agentGroupMaps));
		assert.equal(result.emails.length, 1, 'Should have one email');

		result = onAtMentionRemoved({
			removeGroupList,
			currentEmails: A([
				this.existingGroups2,
				...this.currentEmails
			].map(i => ({ ...i, addedViaMention: true }))),
			groupToAgentMap: Object.assign({}, this.groupToAgentMap),
			agentToGroupMap: Object.assign({}, this.agentToGroupMap),
			cachedAtMentionedEmails: new Set(this.currentEmails.map(i => i.email)),
		});

		assert.deepEqual(convertSetsToArrays(result.agentGroupMaps), convertSetsToArrays({
			groupToAgentMap: {},
			agentToGroupMap: {},
		}));

		assert.equal(result.emails.length, 2, 'Should have 2 email');

		result = onAtMentionRemoved({
			removeGroupList,
			currentEmails: A(this.currentEmails.map(i => ({ ...i, addedViaMention: true }))),
			groupToAgentMap: Object.assign({}, this.groupToAgentMap),
			agentToGroupMap: Object.assign({}, this.agentToGroupMap),
			cachedAtMentionedEmails: new Set([this.existingEmail1.email]),
		});

		assert.deepEqual(convertSetsToArrays(result.agentGroupMaps), convertSetsToArrays({
			groupToAgentMap: {
			},
			agentToGroupMap: this.currentEmails.reduce((acc, i) => ({
				...acc,
				[i.email]: new Set([]),
			}), {}),
		}));

		assert.equal(result.emails.length, 1, 'Should have 1 email');
		const notesEmails = A(this.currentEmails.map(i => i.email));
		/*** FOR NOTES ***/
		result = onAtMentionRemoved({
			removeGroupList,
			isNotes: true,
			currentEmails: notesEmails,
			currentGroups: A([]),
			groupToAgentMap: Object.assign({}, this.groupToAgentMap),
			agentToGroupMap: Object.assign({}, this.agentToGroupMap),
			cachedAtMentionedEmails: new Set(),
		});

		assert.deepEqual(convertSetsToArrays(result.agentGroupMaps), convertSetsToArrays({
			groupToAgentMap: {},
			agentToGroupMap: this.currentEmails.reduce((acc, i) => ({
				...acc,
				[i.email]: new Set([]),
			}), {}),
		}));

		result = onAtMentionRemoved({
			removeGroupList,
			isNotes: true,
			currentEmails: notesEmails,
			currentGroups: A([this.existingGroups2]),
			groupToAgentMap: Object.assign({}, this.groupToAgentMap),
			agentToGroupMap: Object.assign({}, this.agentToGroupMap),
			cachedAtMentionedEmails: new Set([this.currentEmails[0].email]),
			notesAtMentionedEmails: {
				[this.user2.email]: true
			}
		});

		assert.deepEqual(convertSetsToArrays(result.agentGroupMaps), convertSetsToArrays({
			groupToAgentMap: {},
			agentToGroupMap: this.currentEmails.reduce((acc, i) => ({
				...acc,
				[i.email]: new Set([]),
			}), {}),
		}));
		assert.equal(result.emails.length, 1, 'Should have one email');

		result = onAtMentionRemoved({
			removeGroupList,
			isNotes: true,
			currentEmails: A(this.currentEmails.map(i => i.email)),
			currentGroups: A([this.existingGroups2]),
			groupToAgentMap: Object.assign({}, this.groupToAgentMap),
			agentToGroupMap: Object.assign({}, this.agentToGroupMap),
			cachedAtMentionedEmails: new Set([
				this.existingEmail1.email,
				this.existingEmail2.email
			]),
			notesAtMentionedEmails: {
				[this.user2.email]: true,
				[this.existingEmail1.email]: true
			}
		});

		assert.deepEqual(convertSetsToArrays(result.agentGroupMaps), convertSetsToArrays({
			groupToAgentMap: {
			},
			agentToGroupMap: this.currentEmails.reduce((acc, i) => ({
				...acc,
				[i.email]: new Set(),
			}), {}),
		}));

		assert.equal(result.emails.length, 2, 'Should have 2 email');
		result = onAtMentionRemoved({
			removeGroupList,
			isNotes: true,
			currentEmails: notesEmails,
			currentGroups: A([]),
			groupToAgentMap: Object.assign({}, this.groupToAgentMap),
			agentToGroupMap: Object.assign({}, this.agentToGroupMap),
			cachedAtMentionedEmails: new Set([this.existingEmail1.email]),
			notesAtMentionedEmails: {
						[this.user2.email]: true,
						[this.existingEmail1.email]: true
				}
		});

		assert.deepEqual(convertSetsToArrays(result.agentGroupMaps), convertSetsToArrays({
			groupToAgentMap: {
			},
			agentToGroupMap: this.currentEmails.reduce((acc, i) => ({
				...acc,
				[i.email]: new Set([]),
			}), {}),
		}));

		assert.equal(result.emails.length, 1, 'Should have 1 email');

	});

	test('it handles empty remove lists', function (assert) {
		const result = onAtMentionRemoved({ removeEmailList: new Set(), currentEmails: this.currentEmails });
		assert.equal(result.emails.length, 2, 'Should not remove anything');
	});

	test('it handles empty currentEmails list', function (assert) {
		const result = onAtMentionRemoved({ removeEmailList: new Set([this.user1.email]), currentEmails: A([]) });
		assert.equal(result.emails.length, 0, 'Should return an empty array');
	});

	test('it handles removing both users and groups', function (assert) {
		const removeEmailList = new Set([this.existingEmail1.email]);
		const removeGroupList = new Set([`${this.existingGroups1.id}`]);
		let result = onAtMentionRemoved({
			removeEmailList,
			removeGroupList,
			currentEmails: this.currentEmails,
			currentGroups: this.currentGroups
		});
		assert.equal(result.emails.length, 2, 'Should not remove emails when added manually');
		assert.equal(result.groups.length, 2, 'Should not remove groups when added manually');

		result = onAtMentionRemoved({
			removeEmailList,
			removeGroupList,
			currentEmails: A(([...this.currentEmails, ...this.currentGroups]).map(i => ({ ...i, addedViaMention: true }))),
			agentToGroupMap: {
				[this.currentEmails[0].email]: new Set([this.existingGroups1.id]),
			},
			groupToAgentMap: {
				[this.existingGroups1.id]: new Set([this.currentEmails[0].email])
			},
		});
		assert.equal(result.emails.length, 2, 'Should remove emails');
		assert.notOk(result.emails.includes(this.existingEmail1.email), 'User 1 should be removed');
		assert.notOk(result.emails.includes(this.existingGroups1.id), 'Group 1 should be removed');
	});
});
