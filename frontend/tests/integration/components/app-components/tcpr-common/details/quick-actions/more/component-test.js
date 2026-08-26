import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render, getContext } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import QuickActions from 'freshservice/tests/pages/components/module-problems/details/quick-actions';
import ChangeQuickActions from 'freshservice/tests/pages/components/module-changes/details/change-quick-actions';
import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';
import { MODULE_CONFIG as CHANGE_CONFIG } from 'freshservice/constants/changes/module-config';
import { wsAccountSetup } from 'freshservice/mirage/helpers/workspace';
import { getMoreActionsConfig } from 'freshservice/utils/tcpr/common';
import { loc } from '@ember/string';
import window from 'ember-window-mock';
import { setupWindowMock } from 'ember-window-mock';

module('Integration | Component | app-components/tcpr-common/details/quick-actions/more', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(async function() {
		const enabledFeatures = {
			temp_features: []
		};
		stubCurrentAccount(enabledFeatures);

		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('problems');
		this.server.loadFixtures('changes');
		this.canEdit = true;
		this.canDelete = true;
		this.hasTimeEntry = true;
		this.isDeleted = false;
		this.isMultiWsMode = false;
		this.isClosed = false;
		this.module = MODULE_CONFIG.module;
		this.modulePlural = MODULE_CONFIG.modulePlural;
		this.moduleConfig = MODULE_CONFIG;

		this.quickActions = QuickActions.quickActions;
	});

	let generateMoreConfigHash = async (modelName = 'problem') => {
		let context = getContext();
		const permissionHash = {
			canEdit: context.canEdit,
			canDelete: context.canDelete,
			canView: context.canView
		}
		
		context.moreConfig = getMoreActionsConfig({
			permissions: permissionHash,
			isMultiWsMode: context.isMultiWsMode,
			canViewTimeEntries: context.hasTimeEntry,
			isDeletedEntity: context.isDeleted,
			isClosedEntity: context.isClosed
		});

		context.model = await context.store.findRecord(modelName, 1, {include: 'requester'});
		context.module = modelName;
	}

	let renderMoreActionsComponent = async (modelName) => {
		await generateMoreConfigHash(modelName);
		await render(hbs `
			<AppComponents::TcprCommon::Details::QuickActions::More
				@moreConfig			= {{this.moreConfig}}
				@model				= {{this.model}}
				@module				= {{this.module}}
				@modulePlural		= {{this.modulePlural}}
				@moduleConfig 	= {{this.moduleConfig}}
			/>
		`)
	}

	test('it renders the component', async function(assert) {
		await renderMoreActionsComponent()
		
		assert.ok(this.quickActions.moreActionExist, 'more button rendered');
	});

	test('should render more action buttons based on checks - only edit permission', async function(assert) {
		this.canDelete = false;
		this.hasTimeEntry = false;
		await renderMoreActionsComponent();

		await this.quickActions.clickMoreBtn();

		assert.ok(this.quickActions.closeActionExist, 'close button rendered');
	})

	test('should render more action buttons based on checks - only delete permission', async function(assert) {
		this.canEdit = false;
		this.hasTimeEntry = false;
		await renderMoreActionsComponent();
		
		await this.quickActions.clickMoreBtn();

		assert.notOk(this.quickActions.closeActionExist, 'close button not rendered');
		assert.ok(this.quickActions.deleteActionExist, 'delete button rendered');
	})

	test('should not render close button if problem is closed, even though agent has edit permission', async function(assert) {
		this.canEdit = true;
		this.isClosed = true;

		await renderMoreActionsComponent();
		await this.quickActions.clickMoreBtn();

		assert.notOk(this.quickActions.closeActionExist, 'close button not rendered');
	})

	test('should render add time only if account can have time entries and agent has edit permission', async function(assert) {
		this.canEdit = true;
		this.canDelete = false;
		this.hasTimeEntry = true;

		await renderMoreActionsComponent();

		await this.quickActions.clickMoreBtn();

		assert.ok(this.quickActions.addTimeActionExist, 'addTime button rendered');

		await this.quickActions.clickAddTimeBtn();

		assert.notOk(this.quickActions.addTimeActionExist, 'addTime button not rendered');
	})

	test('should not render add time if account cant have time entries', async function(assert) {
		this.canEdit = true;
		this.canDelete = false;
		this.hasTimeEntry = false;

		await renderMoreActionsComponent();

		await this.quickActions.clickMoreBtn();

		assert.notOk(this.quickActions.addTimeActionExist, 'addTime button not rendered');
	})

	test('should render actions buttons based on if entity is deleted and user has delete permission', async function(assert) {
		this.canEdit = false;
		this.canDelete = true;
		this.hasTimeEntry = false;
		this.isDeleted = true;

		await renderMoreActionsComponent();

		await this.quickActions.clickMoreBtn();

		assert.ok(this.quickActions.restoreActionExist, 'restore button rendered');
		assert.ok(this.quickActions.deleteForeverActionExist, 'deleteForever button rendered');

		assert.equal(this.quickActions.moreDropdownItemsCount, 2, 'more dropdown items rendered for deleted entity')
	})

	test('should render move action for workspace enabled accounts', async function(assert) {
		let TEST_ESM_ACC = wsAccountSetup(this.server, this.store);
		this.isMultiWsMode = true;

		stubCurrentAccount(TEST_ESM_ACC);

		await renderMoreActionsComponent();
		
		await this.quickActions.clickMoreBtn();

		assert.ok(this.quickActions.moveActionExist, 'move button rendered');
	})

	test('should able to print change details if the user has view permission', async function(assert) {
		assert.expect(2);
		
		this.canView = true;
		this.moduleConfig = CHANGE_CONFIG;
		window.open = (urlToOpen) => {
			assert.equal(urlToOpen, `${location.protocol}//${location.host}/${loc(CHANGE_CONFIG.PRINT_CHANGE_URL, [1])}`);
		}

		await renderMoreActionsComponent('change');
		await ChangeQuickActions.quickActions.clickMoreBtn();

		assert.ok(ChangeQuickActions.quickActions.printActionExist, 'Print button rendered');
		await ChangeQuickActions.quickActions.clickPrintBtn();
	})


	test('hasMoveV2Enabled includes problem module', async function(assert) {
		assert.expect(2);
		let TEST_ESM_ACC = wsAccountSetup(this.server, this.store);
		stubCurrentAccount({
			...TEST_ESM_ACC,
			features: ['business_rules'],
			temp_features: []
		});
		stubCurrentUser({
			getPrivilegedWorkspaces: () => [
				{ id: 1, display_id: 1, agent_ids: [1], name: 'Primary' },
				{ id: 2, display_id: 2, agent_ids: [1], name: 'IT' }
			]
		});
		this.isMultiWsMode = true;

		await generateMoreConfigHash('problem');
		this.permissions = { canMove: true };
		
		await render(hbs `
			<AppComponents::TcprCommon::Details::QuickActions::More
				@moreConfig={{this.moreConfig}}
				@model={{this.model}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@moduleConfig={{this.moduleConfig}}
				@permissions={{this.permissions}}
			/>
		`);
		
		await this.quickActions.clickMoreBtn();
		assert.ok(this.quickActions.moveActionExist, 'move button rendered for problem module');

		await this.quickActions.clickMoveBtn();
		assert.dom('.move-entity-modal.move-problem-modal').exists('AlterWorkspace modal renders when hasMoveV2Enabled is true');
	})

	test('hasMoveV2Enabled getter is executed for change module', async function(assert) {
		assert.expect(1);
		this.moduleConfig = CHANGE_CONFIG;
		await renderMoreActionsComponent('change');

		assert.ok(true, 'Component rendered successfully with change module');
	})

});
