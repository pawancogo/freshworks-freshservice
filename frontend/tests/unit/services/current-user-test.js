import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { set } from '@ember/object';
import { WORKSPACE_STATES, GLOBAL_WORKSPACE_TEMPLATE_TYPE } from 'freshservice/constants/workspace/common';
import { MOCK_USER_DATA } from 'freshservice/tests/data/mock-user'

module('Unit | Service | current-user', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		this.storeService = this.owner.lookup('service:store');
		this.accountService = this.owner.lookup('service:current-account');
		this.userService = this.owner.lookup('service:current-user');
		set(this.userService, 'userData', { ...this.userService.userData, ...MOCK_USER_DATA });
	});

	test('service exists', function (assert) {
		assert.ok(this.userService);
	});

	test('service sets user data during initialization', function (assert) {
		assert.equal(this.userService.get('userId'), MOCK_USER_DATA.user_id, 'User ID should match');
		assert.equal(this.userService.get('userName'), MOCK_USER_DATA.user_name, 'User name should match');
		assert.equal(this.userService.get('userEmail'), MOCK_USER_DATA.user_email, 'User email should match');
	});

	test('istwentyFourHrFormat computed property returns correct value', function (assert) {
		assert.notOk(this.userService.get('istwentyFourHrFormat'), 'Should be false for 12h format');
	});

	test('userTimeFormat computed property returns correct value', function (assert) {
		assert.equal(this.userService.get('userTimeFormat'), 'hh:mm A', 'Should return hh:mm A for 12h format');
	});

	test('setStarredViews method sets the value correctly', function (assert) {
		let views = { starred_ticket_filters: [1, 2, 3] };
		this.userService.setStarredViews(views, 'ticket');

		assert.deepEqual(this.userService.get('userData.preferences.starred_ticket_filters'), [1, 2, 3], 'Starred views should be set correctly');
	});

	test('getStarredViews method gets tha value correctly', function (assert) {
		set(this.userService, 'userData.preferences.starred_ticket_filters', [1, 2, 3]);
		let starredViews = this.userService.getStarredViews('ticket');

		assert.deepEqual(starredViews, ['1', '2', '3'], 'Starred views should be returned as strings');
	});

	test('perPageCount getter and setter gets and sets the per_page_count value correctly', function (assert) {
		assert.equal(this.userService.get('perPageCount'), 20, 'Should return the correct per page count');

		this.userService.set('perPageCount', 50);
		assert.equal(this.userService.get('userData.preferences.per_page_count'), 50, 'Should update the per page count correctly');
	});

	test('getPreferredTableView method returns correct value', function (assert) {
		let preference = this.userService.getPreferredTableView('ticket');

		assert.equal(preference, 'table', 'Should return the correct table view preference');
	});

	test('setPreferredTableView method sets value correctly', function (assert) {
		this.userService.setPreferredTableView('ticket', 'compact');

		assert.equal(this.userService.get('userData.preferences.ticket_ui_preference'), 'compact', 'Should set the table view preference correctly');
	});

	test('getPrivilegedWorkspaceIds method returns correct workspace ids', function (assert) {
		assert.deepEqual(this.userService.getPrivilegedWorkspaceIds('manage_workspace'), [1], 'Should return the correct privileged workspace IDs');
		assert.deepEqual(this.userService.getPrivilegedWorkspaceIds('view_contacts'), [1], 'Should return the correct privileged workspace IDs');
		assert.deepEqual(this.userService.getPrivilegedWorkspaceIds('non_existent_privilege'), [], 'Should return an empty array for non-existent privilege');
	});

	test('getPrivilegedWorkspaces returns workspaces with specified privilege', function (assert) {
		this.storeService.pushPayload({
			workspaces: [
				{ id: '1', state: WORKSPACE_STATES.ACTIVE, template_type: 'it' }
			]
		});
		const result = this.userService.getPrivilegedWorkspaces('manage_workspace');
		assert.deepEqual(result.map(ws => ws.id), ['1'], 'Returns the correct workspaces for manage_workspace privilege');
	});

	test('getPrivilegedWorkspaces excludes archived workspaces', function (assert) {
		this.storeService.pushPayload({
			workspaces: [
				{ id: '1', state: WORKSPACE_STATES.ACTIVE, template_type: 'it' },
				{ id: '2', state: WORKSPACE_STATES.ARCHIVED, template_type: 'hr' }
			]
		});
		const result = this.userService.getPrivilegedWorkspaces('manage_workspace');
		assert.ok(result.every(ws => ws.state !== WORKSPACE_STATES.ARCHIVED), 'Excludes archived workspaces');
	});

	test('getPrivilegedWorkspaces includes draft workspaces by default', function (assert) {
		this.storeService.pushPayload({
			workspaces: [
				{ id: '2', state: WORKSPACE_STATES.ACTIVE, template_type: 'it' },
				{ id: '3', state: WORKSPACE_STATES.DRAFT, template_type: 'global' }
			]
		});
		set(this.userService, 'userData.privileged_workspaces.view_itil_advanced_reports', [2, 3]);
		const result = this.userService.getPrivilegedWorkspaces('view_itil_advanced_reports');
		assert.ok(result.some(ws => ws.state === WORKSPACE_STATES.DRAFT), 'Includes draft workspaces by default');
	});

	test('getPrivilegedWorkspaces excludes draft workspaces when includeDraft is false', function (assert) {
		this.storeService.pushPayload({
			workspaces: [
				{ id: '1', state: WORKSPACE_STATES.ACTIVE, template_type: 'it' },
				{ id: '3', state: WORKSPACE_STATES.DRAFT, template_type: 'global' }
			]
		});
		const result = this.userService.getPrivilegedWorkspaces('manage_workspace', false, false);
		assert.ok(result.every(ws => ws.state !== WORKSPACE_STATES.DRAFT), 'Excludes draft workspaces when includeDraft is false');
	});

	test('getPrivilegedWorkspaces includes global workspaces when includeGlobal is true', function (assert) {
		this.storeService.pushPayload({
			workspaces: [
				{ id: '1', state: WORKSPACE_STATES.ACTIVE, template_type: GLOBAL_WORKSPACE_TEMPLATE_TYPE },
				{ id: '2', state: WORKSPACE_STATES.ACTIVE, template_type: 'it' }
			]
		});
		set(this.userService, 'userData.privileged_workspaces.view_itil_advanced_reports', [1, 2]);
		const result = this.userService.getPrivilegedWorkspaces('view_itil_advanced_reports', true);
		assert.ok(result.some(ws => ws.templateType === GLOBAL_WORKSPACE_TEMPLATE_TYPE), 'Includes global workspaces when includeGlobal is true');
	});

	test('getPrivilegedWorkspaces excludes workspaces listed in unaccessible_workspace_ids', function (assert) {
		this.storeService.pushPayload({
			workspaces: [
				{ id: '1', state: WORKSPACE_STATES.ACTIVE, template_type: 'it' },
				{ id: '3', state: WORKSPACE_STATES.DRAFT, template_type: 'global' },
				{ id: '4', state: WORKSPACE_STATES.ACTIVE, template_type: 'hr' }
			]
		});
		set(this.userService, 'userData.privileged_workspaces.view_itil_advanced_reports', [1, 2, 4]);
		set(this.userService, 'userData.unaccessible_workspace_ids', [4]);
		const result = this.userService.getPrivilegedWorkspaces('view_itil_advanced_reports');
		assert.ok(result.every(ws => !MOCK_USER_DATA.unaccessible_workspace_ids.includes(+ws.id)), 'Excludes workspaces listed in unaccessible_workspace_ids');
	});

	test('getPrivilegedWorkspaces handles non-existent privilege correctly', function (assert) {
		this.storeService.pushPayload({
			workspaces: [
				{ id: '1', state: WORKSPACE_STATES.ACTIVE, template_type: 'it' }
			]
		});
		const result = this.userService.getPrivilegedWorkspaces('non_existent_privilege');
		assert.deepEqual(result.map(ws => ws.id), [], 'Returns an empty array for non-existent privilege');
	});

	test('hasAbility returns true if the user has the privilege in the specified workspace', function (assert) {
		assert.ok(this.userService.hasAbility('view_itil_advanced_reports', 1), 'User has the privilege in the specified workspace');
	});


	test('hasAbility returns false if the user does not have the privilege in the specified workspace', function (assert) {
		assert.notOk(this.userService.hasAbility('delete_topic', 3), 'User does not have the privilege in the specified workspace');
	});

	test('hasAbility returns true if the user has the privilege in any workspace when workspaceId is not specified', function (assert) {
		assert.ok(this.userService.hasAbility('view_itil_advanced_reports'), 'User has the privilege in any workspace');
	});

	test('hasAbility returns false if the privilege is undefined or does not exist', function (assert) {
		assert.notOk(this.userService.hasAbility('undefined_privilege', 1), 'Privilege does not exist');
	});

	test('hasAbilities returns true if the user has at least one of the abilities in the specified workspace', function (assert) {
		assert.ok(this.userService.hasAbilities(['view_itil_advanced_reports', 'manage_agents'], 1), 'User has at least one of the abilities in the specified workspace');
	});

	test('hasAbilities returns false if the user does not have any of the abilities in the specified workspace', function (assert) {
		assert.notOk(this.userService.hasAbilities(['edit_topic', 'delete_ticket'], 3), 'User does not have any of the abilities in the specified workspace');
	});

	test('hasAbilities returns true if the user has at least one of the abilities in any workspace when workspaceId is not specified', function (assert) {
		assert.ok(this.userService.hasAbilities(['view_itil_advanced_reports', 'delete_ticket']), 'User has at least one of the abilities in any workspace');
	});

	test('hasAbilities returns false if all the abilities are undefined or do not exist', function (assert) {
		assert.notOk(this.userService.hasAbilities(['undefined_privilege1', 'undefined_privilege2'], 1), 'None of the abilities exist');
	});

  test('hasAbility tests, testing default implementation', function (assert) {
    assert.expect(4);
    set(this.userService, 'userData.privileged_workspaces.create_announcements', [1]);
    assert.ok(this.userService.hasAbility('create_announcements', 2), 'Case - privilge exists only in global workspace');

    set(this.userService, 'userData.privileged_workspaces.create_announcements', [1,2]);
    assert.ok(this.userService.hasAbility('create_announcements', 2), 'Case - privilege exists in both global and specific workspace');

    set(this.userService, 'userData.privileged_workspaces.create_announcements', [2]);
    assert.ok(this.userService.hasAbility('create_announcements', 2), 'Case - privilege exists only in specific workspace');
    
    set(this.userService, 'userData.privileged_workspaces.create_announcements', []);
    assert.notOk(this.userService.hasAbility('create_announcements', 2), 'Case - privilege does not exist in any workspace');
  });

  test('hasAbility tests, with excludeGlobalWS flag', function (assert) {
    assert.expect(4);
    set(this.userService, 'userData.privileged_workspaces.create_announcements', [1]);
    assert.notOk(this.userService.hasAbility('create_announcements', 2, { excludeGlobalWS: true }), 'Case - privilge exists only in global workspace');

    set(this.userService, 'userData.privileged_workspaces.create_announcements', [1,2]);
    assert.ok(this.userService.hasAbility('create_announcements', 2, { excludeGlobalWS: true }), 'Case - privilege exists in both global and specific workspace');  

    set(this.userService, 'userData.privileged_workspaces.create_announcements', [2]);
    assert.ok(this.userService.hasAbility('create_announcements', 2, { excludeGlobalWS: true }), 'Case - privilege exists only in specific workspace');

    set(this.userService, 'userData.privileged_workspaces.create_announcements', []);
    assert.notOk(this.userService.hasAbility('create_announcements', 2, { excludeGlobalWS: true }), 'Case - privilege does not exist in any workspace');
  });

	test('hasScope returns true if the user has the specified scope', function (assert) {
		assert.ok(this.userService.hasScope('all_tickets'), 'User has the specified scope');
	});

	test('hasScope returns false if the user does not have the specified scope', function (assert) {
		assert.notOk(this.userService.hasScope('undefined_scope'), 'User does not have the specified scope');
	});

	test('hasScopes returns true if the user has at least one of the specified scopes', function (assert) {
		assert.ok(this.userService.hasScopes(['tickets', 'undefined_scope']), 'User has at least one of the specified scopes');
	});

	test('hasScopes returns true if the user has at least one of the specified scopes in esm_scopes', function (assert) {
		assert.ok(this.userService.hasScopes(['all_tickets', 'undefined_scope']), 'User has at least one of the specified scopes');
	});

	test('hasScopes returns true if the user has specified scopes in both scopes and esm_scopes', function (assert) {
		assert.ok(this.userService.hasScopes(['tickets', 'all_tickets']), 'User has at all of the specified scopes');
	});

	test('hasScopes returns false if the user does not have any of the specified scopes', function (assert) {
		assert.notOk(this.userService.hasScopes(['undefined_scope1', 'undefined_scope2']), 'User does not have any of the specified scopes');
	});

	test('hasScopes returns true if the user has all of the specified scopes', function (assert) {
		assert.ok(this.userService.hasScopes(['tickets', 'problems', 'changes']), 'User has all of the specified scopes');
	});

	test('hasGlobalAbilities returns true if the user has the specified global ability for the given model', function (assert) {
		const model = { workspaceId: 1 };
		assert.ok(this.userService.hasGlobalAbilities('manage_agents', model), 'User has the specified global ability');
	});

	test('hasGlobalAbilities returns false if the user does not have the specified global ability for the given model', function (assert) {
		const model = { workspaceId: 1 };
		assert.notOk(this.userService.hasGlobalAbilities('undefined_ability', model), 'User does not have the specified global ability');
	});

	test('hasGlobalAbilities returns false if the workspaceId does not exist in scoped_privileges', function (assert) {
		const model = { workspaceId: 999 }; // Non-existent workspaceId
		assert.notOk(this.userService.hasGlobalAbilities('manage_agents', model), 'User does not have the specified global ability for a non-existent workspaceId');
	});

	test('hasBetaFeatureEnabled returns true if the feature is enabled and user preference is set', function (assert) {
		set(this.accountService, 'accountData.temp_features', { feature1: true })
		assert.ok(this.userService.hasBetaFeatureEnabled('feature1', 'shortcuts_enabled'), 'Feature is enabled and user preference is set');
	});

	test('hasBetaFeatureEnabled returns false if the feature is enabled but user preference is not set', function (assert) {
		set(this.accountService, 'accountData.temp_features', { feature1: true })
		assert.notOk(this.userService.hasBetaFeatureEnabled('feature1', 'non_existent_preference'), 'Feature is enabled but user preference is not set');
	});

	test('hasBetaFeatureEnabled returns false if the feature is not enabled but user preference is set', function (assert) {
		assert.notOk(this.userService.hasBetaFeatureEnabled('feature2', 'shortcuts_enabled'), 'Feature is not enabled but user preference is set');
	});

	test('getAttrNameByModule returns the correct attribute name for the ticket module and userAttrName', function (assert) {
		const result = this.userService.getAttrNameByModule('ticket', 'userAttrName');
		assert.equal(result, 'responderId', 'The userAttrName for ticket module should be responderId');
	});

	test('getAttrNameByModule returns the correct attribute name for the ticket module and groupAttrName', function (assert) {
		const result = this.userService.getAttrNameByModule('ticket', 'groupAttrName');
		assert.equal(result, 'groupId', 'The groupAttrName for ticket module should be groupId');
	});

	test('getAttrNameByModule returns the correct attribute name for the article module and userAttrName', function (assert) {
		const result = this.userService.getAttrNameByModule('article', 'userAttrName');
		assert.equal(result, 'userId', 'The userAttrName for article module should be userId');
	});

	test('getAttrNameByModule returns the correct attribute name for the article module and groupAttrName', function (assert) {
		const result = this.userService.getAttrNameByModule('article', 'groupAttrName');
		assert.equal(result, 'groupId', 'The groupAttrName for article module should be groupId');
	});

	test('getAttrNameByModule returns the correct attribute name for an unknown module and userAttrName', function (assert) {
		const result = this.userService.getAttrNameByModule('unknownModule', 'userAttrName');
		assert.equal(result, 'agentId', 'The userAttrName for an unknown module should default to agentId');
	});

	test('hasWritingAssistantEnabled returns false if isWritingAssistantEnabled is false', function (assert) {
		set(this.userService, 'userData.privileged_workspaces', { ...this.userService.userData.privileged_workspaces, ai_writing_assistant: [1, 2] });
		set(this.accountService, 'accountData.freddy_configs', {writing_assistant_enabled: false});
		const result = this.userService.hasWritingAssistantEnabled(1);
		assert.false(result, 'The function should return false if isWritingAssistantEnabled is false');
	});

	test('hasWritingAssistantEnabled returns true if isWritingAssistantEnabled is true and hasAbility returns true for workspace 1', function (assert) {
		set(this.userService, 'userData.privileged_workspaces', { ...this.userService.userData.privileged_workspaces, ai_writing_assistant: [1, 2] });
		set(this.accountService, 'accountData.freddy_configs', {writing_assistant_enabled: true});
		const result = this.userService.hasWritingAssistantEnabled(1);
		assert.true(result, 'The function should return true if isWritingAssistantEnabled is true and hasAbility returns true for workspace 1');
	});

	test('hasWritingAssistantEnabled returns true if isWritingAssistantEnabled is true and hasAbility returns true for workspace 2', function (assert) {
		set(this.userService, 'userData.privileged_workspaces', { ...this.userService.userData.privileged_workspaces, ai_writing_assistant: [1, 2] });
		set(this.accountService, 'accountData.writing_assistant_enabled', true);
		const result = this.userService.hasWritingAssistantEnabled(2);
		assert.true(result, 'The function should return true if isWritingAssistantEnabled is true and hasAbility returns true for workspace 2');
	});

	test('hasWritingAssistantEnabled returns false if isWritingAssistantEnabled is true but hasAbility returns false for workspace 3', function (assert) {
		set(this.userService, 'userData.privileged_workspaces', { ...this.userService.userData.privileged_workspaces, ai_writing_assistant: [2] });
		set(this.accountService, 'accountData.writing_assistant_enabled', true);
		const result = this.userService.hasWritingAssistantEnabled(3);
		assert.notOk(result, 'The function should return falsy if isWritingAssistantEnabled is true but hasAbility returns false for workspace 3');
	});

	test('hasWritingAssistantEnabled returns true if isWritingAssistantEnabled is true and skipFreddyAddonCheck is true', function (assert) {
		set(this.userService, 'userData.privileged_workspaces', { ...this.userService.userData.privileged_workspaces, ai_writing_assistant: [2] });
		set(this.accountService, 'accountData.freddy_configs', {writing_assistant_enabled: true, skip_freddy_addon_check: true});
		const result = this.userService.hasWritingAssistantEnabled(3);
		assert.true(result, 'The function should return true if isWritingAssistantEnabled and skipFreddyAddonCheck are true');
	});

	test('hasWritingAssistantEnabled returns false if isWritingAssistantEnabled is false even if skipFreddyAddonCheck is true', function (assert) {
		set(this.userService, 'userData.privileged_workspaces', { ...this.userService.userData.privileged_workspaces, ai_writing_assistant: [1, 2] });
		set(this.accountService, 'accountData.freddy_configs', {writing_assistant_enabled: false, skip_freddy_addon_check: true});
		const result = this.userService.hasWritingAssistantEnabled(1);
		assert.notOk(result, 'The function should return falsy if isWritingAssistantEnabled is false even if skipFreddyAddonCheck is true');
	});

	test('hasSecretGlobalAccess returns true if the entity does not support secret groups', function (assert) {
		set(this.userService, 'userData.unaccessible_secret_groups', []);
		const result = this.userService.hasSecretGlobalAccess('article', 1);
		assert.true(result, 'The function should return true if the entity does not support secret groups');
	});

	test('hasSecretGlobalAccess returns true if secret groups feature is not enabled', function (assert) {
		set(this.userService, 'userData.unaccessible_secret_groups', []);
		set(this.accountService, 'accountData.features', []);
		const result = this.userService.hasSecretGlobalAccess('ticket', 1);
		assert.true(result, 'The function should return true if secret groups feature is not enabled');
	});

	test('hasSecretGlobalAccess returns true if modelGroupValue is not set', function (assert) {
		set(this.userService, 'userData.unaccessible_secret_groups', []);
		set(this.accountService, 'accountData.features', ['secret_groups']);
		const result = this.userService.hasSecretGlobalAccess('ticket', null);
		assert.true(result, 'The function should return true if modelGroupValue is not set');
	});

	test('hasSecretGlobalAccess returns false if secret groups feature is enabled, entity supports secret groups, and user does not have access to the group', function (assert) {
		set(this.userService, 'userData.unaccessible_secret_groups', [1]);
		set(this.accountService, 'accountData.features', ['secret_groups']);
		const result = this.userService.hasSecretGlobalAccess('ticket', 1);
		assert.false(result, 'The function should return false if secret groups feature is enabled, entity supports secret groups, and user does not have access to the group');
	});

	test('hasSecretGlobalAccess returns true if secret groups feature is enabled, entity supports secret groups, and user has access to the group', function (assert) {
		set(this.userService, 'userData.unaccessible_secret_groups', [2]);
		set(this.accountService, 'accountData.features', ['secret_groups']);
		const result = this.userService.hasSecretGlobalAccess('ticket', 1);
		assert.true(result, 'The function should return true if secret groups feature is enabled, entity supports secret groups, and user has access to the group');
	});

	test('hasSecretGlobalAccess returns true if secret groups feature is enabled, entity supports secret groups, and modelGroupValue is 0', function (assert) {
		set(this.userService, 'userData.unaccessible_secret_groups', [2]);
		set(this.accountService, 'accountData.features', ['secret_groups']);
		const result = this.userService.hasSecretGlobalAccess('ticket', 0);
		assert.true(result, 'The function should return true if secret groups feature is enabled, entity supports secret groups, and modelGroupValue is 0');
	});

	test('hasScopedAbilities returns true for correct values for scope 0', function (assert) {
		set(this.userService, 'userData.unaccessible_secret_groups', []);

		const model = { constructor: { modelName: 'ticket' }, workspaceId: 1, groupId: 45586 };
		const result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.ok(result, 'The function returns true for scope 0');
	});

	test('hasScopedAbilities returns false if unaccessible_secret_groups is set for scope 0', function (assert) {
		set(this.userService, 'userData.unaccessible_secret_groups', [45586]);
		set(this.accountService, 'accountData.features', ['secret_groups']);
		const model = { constructor: { modelName: 'ticket' }, workspaceId: 1, groupId: 45586 };

		const result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.notOk(result, 'The function returns false for scope 0');
	});

	test('hasScopedAbilities returns true for scope 1 with group access - article module', function (assert) {
		set(this.userService, 'userData.groups', [45586, 45587]);
		set(this.userService, 'userData.scoped_privileges.1', {
			0: [],
			1: ['view_contacts']
		});

		let model = { constructor: { modelName: 'article' }, workspaceId: 1, groupId: [] };
		let result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.ok(result, 'The function returns true for scope 1 with empty groupId');

		model = { constructor: { modelName: 'article' }, workspaceId: 1, groupId: [45586] };
		result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.ok(result, 'The function returns true for scope 1 with correct groupId');

		model = { constructor: { modelName: 'article' }, workspaceId: 1, userId: 111504, groupId: [123] };
		result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.ok(result, 'The function returns true for scope 1 when current user owns item');
	});

	test('hasScopedAbilities returns true for scope 1 with group access', function (assert) {
		set(this.userService, 'userData.groups', [45586, 45587]);
		set(this.userService, 'userData.scoped_privileges.1', {
			0: [],
			1: ['view_contacts']
		});

		let model = { constructor: { modelName: 'ticket' }, workspaceId: 1, groupId: 45586 };
		let result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.ok(result, 'The function returns true for scope 1 with correct groupId');

		model = { constructor: { modelName: 'ticket' }, workspaceId: 1, responderId: 111504 };
		result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.ok(result, 'The function returns true for scope 1 when current user owns item');
	});

	test('hasScopedAbilities returns false for scope 1 if values don\'t satisfy', function (assert) {
		set(this.userService, 'userData.groups', [45586, 45587]);
		set(this.userService, 'userData.scoped_privileges.1', {
			0: [],
			1: ['view_contacts']
		});

		let model = { constructor: { modelName: 'article' }, workspaceId: 1, groupId: [123] };
		let result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.notOk(result, 'The function returns false for scope 1 if values are missing in article module');

		model = { constructor: { modelName: 'ticket' }, workspaceId: 1, groupId: 123 };
		result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.notOk(result, 'The function returns false for scope 1 if values are missing');
	});

	test('hasScopedAbilities returns true for scope 2 with advanced access control for article module', function (assert) {
		set(this.accountService, 'accountData.features', ['advanced_access_control']);
		set(this.userService, 'userData.privileged_groups', { 'view_contacts': { 1: [45586] } });
		set(this.userService, 'userData.scoped_privileges.1', {
			0: [],
			1: [],
			2: ['view_contacts'],
		});

		let model = { constructor: { modelName: 'article' }, workspaceId: 1, groupId: [] };
		let result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.ok(result, 'The function returns true for scope 2 with empty groupId');

		model = { constructor: { modelName: 'article' }, workspaceId: 1, groupId: [45586] };
		result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.ok(result, 'The function returns true for scope 2 with correct groupId');

		model = { constructor: { modelName: 'article' }, workspaceId: 1, userId: 111504, groupId: [123] };
		result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.ok(result, 'The function returns true for scope 2 when current user owns item');
	});

	test('hasScopedAbilities returns true for scope 2 with advanced access control', function (assert) {
		set(this.accountService, 'accountData.features', ['advanced_access_control']);
		set(this.userService, 'userData.privileged_groups', { 'view_contacts': { 1: [45586] } });
		set(this.userService, 'userData.scoped_privileges.1', {
			0: [],
			1: [],
			2: ['view_contacts']
		});

		let model = { constructor: { modelName: 'ticket' }, workspaceId: 1, groupId: 45586 };
		let result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.ok(result, 'The function returns true for scope 2 with correct groupId');

		model = { constructor: { modelName: 'ticket' }, workspaceId: 1, responderId: 111504 };
		result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.ok(result, 'The function returns true for scope 2 when current user owns item');
	});

	test('hasScopedAbilities moves to scope 3 for scope 2 with no advanced access control', function (assert) {
		set(this.accountService, 'accountData.features', []);
		set(this.userService, 'userData.privileged_groups', { 'view_contacts': { 1: [45586] } });
		set(this.userService, 'userData.scoped_privileges.1', {
			0: [],
			1: [],
			2: ['view_contacts'],
			3: ['view_contacts']
		});

		let model = { constructor: { modelName: 'ticket' }, workspaceId: 1, groupId: 45586, responderId: 111504 };
		let result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.ok(result, 'The function returns true for scope 3 when current user owns item');
	});

	test('hasScopedAbilities returns false for scope 2 if values don\'t satisfy', function (assert) {
		set(this.accountService, 'accountData.features', ['advanced_access_control']);
		set(this.userService, 'userData.privileged_groups', { 'view_contacts': { 1: [45586] } });
		set(this.userService, 'userData.scoped_privileges.1', {
			0: [],
			1: [],
			2: ['view_contacts']
		});

		let model = { constructor: { modelName: 'article' }, workspaceId: 1, groupId: [123] };
		let result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.notOk(result, 'The function returns false for scope 2 if values are missing in article module');

		model = { constructor: { modelName: 'ticket' }, workspaceId: 1, groupId: 123 };
		result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.notOk(result, 'The function returns false for scope 2 if values are missing');
	});

	test('hasScopedAbilities returns correct value for scope 3 with item ownership', function (assert) {
		set(this.userService, 'userData.scoped_privileges.1', {
			0: [],
			1: [],
			2: [],
			3: ['view_contacts']
		});

		let model = { constructor: { modelName: 'ticket' }, workspaceId: 1, groupId: 45586, responderId: 111504 };
		let result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.ok(result, 'The function returns true for scope 3 when current user owns item');

		model = { constructor: { modelName: 'ticket' }, workspaceId: 1, groupId: 45586 };
		result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.notOk(result, 'The function returns false for scope 3 when current user doesn\'t own the item');
	});

	test('hasScopedAbilities returns false for no matching scope', function (assert) {
		set(this.userService, 'userData.scoped_privileges.1.0', ['view_contacts']);

		const model = { constructor: { modelName: 'ticket' }, workspaceId: 1, groupId: 45586 };
		const result = this.userService.hasScopedAbilities(['non_existing_ability'], model);
		assert.notOk(result, 'The function returns false for no matching scope');
	});

	test('hasScopedAbilities returns false for no scoped privileges', function (assert) {
		set(this.userService, 'userData.scoped_privileges.1', {
			0: [],
			1: [],
			2: [],
			3: []
		});

		const model = { constructor: { modelName: 'ticket' }, workspaceId: 1, groupId: 45586 };
		const result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.notOk(result, 'The function returns false for no scoped privileges');
	});

	test('hasScopedAbilities returns false when scope is not in defined range [0-3]', function (assert) {
		set(this.accountService, 'accountData.features', []);
		set(this.userService, 'userData.privileged_groups', { 'view_contacts': { 1: [45586] } });
		set(this.userService, 'userData.scoped_privileges.1', {
			0: [],
			1: [],
			2: [],
			3: [],
			4: ['view_contacts']
		});

		let model = { constructor: { modelName: 'ticket' }, workspaceId: 1, groupId: 45586, responderId: 111504 };
		let result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.notOk(result, 'The function returns false for scope 4');
	});

	test('MSP_ENV: hasScopedAbilities returns true for account mode MSP even if ticket model is in client 2 and agent has scoped privileges for all clients', function (assert) {
		set(this.userService, 'userData.unaccessible_secret_groups', []);
		set(this.accountService, 'accountData.mode', 'msp');
		set(this.accountService, 'accountData.temp_features', { msp_client_acl: true });
		set(this.userService, 'userData.scoped_privileges.1', {
			0: ['view_contacts'],
			1: [],
			2: [],
			3: []
		});

		const model = { constructor: { modelName: 'ticket' }, workspaceId: 2, groupId: 45586 };
		const result = this.userService.hasScopedAbilities(['view_contacts'], model);
		assert.ok(result, 'The function returns true for scope 0');
	});

	test('hasAbility returns true for manage_tickets ability even for multiple workspaces has been passed', function (assert) {
		set(this.userService, 'userData.privileged_workspaces.manage_tickets', [2, 3]);
		const result = this.userService.hasAbility('manage_tickets', [2, 3]);
		assert.ok(result, 'The function returns true for manage_tickets ability even for multiple workspaces has been passed');
	});

	test('isCopilotSidebarEnabled', function (assert) {
		assert.false(this.userService.isCopilotSidebarEnabled(null), 'returns false when model is missing');
		set(this.userService, 'userData.copilot_sidebar_enabled_for_exception', false);
		set(this.userService, 'userData.copilot_sidebar_enabled_for_addon', true);
		set(this.userService, 'userData.unaccessible_secret_groups', []);
		const p = this.userService.userData.scoped_privileges[1][0];
		set(this.userService, 'userData.scoped_privileges.1.0', [...p, 'similar_incident_suggester']);
		const model = { constructor: { modelName: 'ticket' }, workspaceId: 1, groupId: 45586, responderId: 111504 };
		assert.true(this.userService.isCopilotSidebarEnabled(model));
	});

	test('isCopilotSidebarEnabled is true via exception path without similar_incident_suggester', function (assert) {
		set(this.userService, 'userData.copilot_sidebar_enabled_for_exception', true);
		set(this.userService, 'userData.copilot_sidebar_enabled_for_addon', false);
		set(this.userService, 'userData.unaccessible_secret_groups', []);
		const model = { constructor: { modelName: 'ticket' }, workspaceId: 1, groupId: 45586, responderId: 111504 };
		assert.true(
			this.userService.isCopilotSidebarEnabled(model),
			'exception flag alone enables sidebar without addon scoped privilege'
		);
	});

	test('isCopilotSidebarEnabled is false when only addon path applies but similar_incident_suggester is missing', function (assert) {
		set(this.userService, 'userData.copilot_sidebar_enabled_for_exception', false);
		set(this.userService, 'userData.copilot_sidebar_enabled_for_addon', true);
		set(this.userService, 'userData.unaccessible_secret_groups', []);
		const workspaceId = 1;
		const globalScopePrivileges = this.userService.userData.scoped_privileges[workspaceId][0];
		const privilegesWithoutSts = globalScopePrivileges.filter(p => p !== 'similar_incident_suggester');
		this.userService.userData.scoped_privileges[workspaceId][0] = privilegesWithoutSts;
		const model = { constructor: { modelName: 'ticket' }, workspaceId: 1, groupId: 45586, responderId: 111504 };
		assert.false(
			this.userService.isCopilotSidebarEnabled(model),
			'addon requires similar_incident_suggester in scope when exception is off'
		);
	});
});
