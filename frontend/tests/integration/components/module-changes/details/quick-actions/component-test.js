import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, getContext, waitUntil, settled } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

import ChangeQuickActions from 'freshservice/tests/pages/components/module-changes/details/change-quick-actions';
import AdjacentItemsPage from 'freshservice/tests/pages/components/app-components/tcpr-common/adjacent-items';

import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | module-changes/details/quick-actions', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount({ temp_features: [] });
		stubCurrentUser({
			privileges: ['edit_changes'],
			scoped_privileges: { 0: ['edit_changes'], 1: [], 2: [], 3: [] }
		});

		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('changes');
		this.model = await this.store.findRecord('change', 1, { include: 'requester' });
		this.canEdit = true;
		this.canDelete = true;
		this.canView = true;
		this.isDeleted = false;
		this.isClosed = false;
		this.hasTimeEntry = true;
		this.module = MODULE_CONFIG.module;
		this.moduleConfig = MODULE_CONFIG;
		this.modulePlural = MODULE_CONFIG.modulePlural;
		this.quickActions = ChangeQuickActions.quickActions;
		this.router = this.owner.lookup('service:router');
		this.router.set('transitionTo', () => { /*Do Nothing*/ });
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
	});

	let generatePermissionsHash = () => {
		let context = getContext();
		context.permissions = {
			canEdit: context.canEdit,
			canDelete: context.canDelete,
			scopedEdit: context.scopedEdit,
			canView: context.canView
		}
	}

	let renderActionsComponent = async () => {
		generatePermissionsHash();
		await render(hbs`
			<ModuleChanges::Details::QuickActions
				@model 			= {{this.model}}
				@module			= {{this.moduleConfig.module}}
				@modulePlural		= {{this.modulePlural}}
				@permissions		= {{this.permissions}}
				@canViewTimeEntries	= {{this.hasTimeEntry}}
				@isClosedChange		= {{this.isClosed}}
				@isDeletedChange	= {{this.isDeleted}}
				@reRouteModel		= {{this.reRouteModel}}
			/>
		`)
	}

	test('Should render the component', async function (assert) {
		await renderActionsComponent()

		assert.ok(this.quickActions.exists, 'Quick actions bar is rendered');
		assert.ok(this.quickActions.moreActionExist, 'Quick actions more btn is rendered');
		await this.quickActions.clickMoreBtn();
		assert.equal(this.quickActions.moreDropdownItemsCount, 4, '4 dropdown items rendered');
	});

	test('Should render the quick actions component with navigation items', async function (assert) {
		let adjacentActions = AdjacentItemsPage.actions;

		this.set('reRouteModel', () => { this.router.transitionTo('changes.show', 2) });

		await renderActionsComponent();

		assert.ok(adjacentActions.prevItemBtnExist, 'Adjacent prev change btn is rendered');
		await adjacentActions.showPrevHoverTooltip();
		assert.notOk(adjacentActions.isPrevHoverTooltipVisible, 'Hover tooltip is visible');

		assert.ok(adjacentActions.nextItemBtnExist, 'Adjacent next change btn is rendered');
		await adjacentActions.showNextHoverTooltip();
	});

	test('Should enable next adjacent button and navigate using change adjacent api response', async function (assert) {
		let adjacentActions = AdjacentItemsPage.actions;
		const reRouteModelSpy = this.sinon.spy((id) => this.router.transitionTo('changes.show', id));
		this.set('reRouteModel', reRouteModelSpy);
		await renderActionsComponent();
		await settled();

		await waitUntil(() => !adjacentActions.isNextBtnDisabled, { timeout: 5000 });
		assert.notOk(adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is enabled');

		await adjacentActions.clickNextItemBtn();
		await settled();

		assert.ok(reRouteModelSpy.calledOnce, 'reRouteModel (navigate) was called');
		const navigatedToId = reRouteModelSpy.firstCall.args[0];
		assert.strictEqual(Number(navigatedToId), 2, 'Navigates to next adjacent change (id 2)');
		assert.ok(this.router.transitionTo.calledWith('changes.show', navigatedToId), 'Navigates to changes.show route with adjacent change id');
	});

	test('Should render the quick actions component for deleted change', async function (assert) {
		let adjacentActions = AdjacentItemsPage.actions;
		this.model = this.server.create('change', 'asDeleted');
		await renderActionsComponent();

		assert.notOk(adjacentActions.prevItemBtnExist, 'Adjacent prev change btn is not rendered');
		assert.notOk(adjacentActions.nextItemBtnExist, 'Adjacent next change btn is not rendered');
	});
});
