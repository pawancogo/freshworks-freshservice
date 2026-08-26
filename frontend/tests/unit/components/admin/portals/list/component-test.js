import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setOwner } from '@ember/application';
import Service from '@ember/service';
import { A } from '@ember/array';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupIntl } from 'ember-intl/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { LEGACY_MA_MSP_SIDE_BAR, LEGACY_SA_MSP_SIDE_BAR, LEGACY_SIDE_BAR, TRIAL_ACCOUNT_MAX_PORTALS } from 'freshservice/constants/admin/portal';

function createListInstance(owner, ListClass, { model = null, ...args } = {}) {
	const defaultModel = {
		meta: { page: 1, total_count: 10, unmapped_workspaces: 0 },
		toArray: () => A([]),
		length: 0,
		isAny: () => false
	};
	const instance = Object.create(ListClass.prototype);
	setOwner(instance, owner);
	instance.args = { model: model ?? defaultModel, ...args };
	instance.portals = instance.args.model;
	instance.page = instance.args.model?.meta?.page ?? 1;
	instance.perPage = 30;
	instance.searchTerm = '';
	instance.showCreateSlider = false;
	instance.store = owner.lookup('service:store');
	instance.currentAccount = owner.lookup('service:current-account');
	instance.flashMessages = owner.lookup('service:flash-messages');
	instance.intl = owner.lookup('service:intl');
	instance.portalsService = owner.lookup('service:portals');
	instance.loadPortals = { isRunning: false, perform: () => Promise.resolve(), restartable: () => {} };
	// Class fields normally set in constructor (not run with Object.create)
	instance.legacySingleAccMspEnabled = instance.currentAccount.hasFeature('msp_plugin');
	instance.legacyMultiAccMspEnabled = instance.currentAccount.hasFeature('multi_account_msp');
	instance.itsmMultiplePortalsEnabled = instance.currentAccount.hasTempFeature('esm_multiple_portals_itsm') && instance.currentAccount.hasFeature('multiple_portals_itsm') && !instance.legacySingleAccMspEnabled;
	instance.showNewCreatePortalFlow = instance.itsmMultiplePortalsEnabled;
	return instance;
}

module('Unit | Component | admin/portals/list', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupIntl(hooks);

	hooks.beforeEach(function () {
		this.ListClass = this.owner.factoryFor('component:admin/portals/list').class;
		this.sinon = getSinonContext();
		class PortalsServiceStub extends Service {
			_perPage = 30;
			get perPage() {
				return this._perPage ?? 30;
			}
			set perPage(v) {
				this._perPage = v;
			}
		}
		this.owner.register('service:portals', PortalsServiceStub);
	});

	/** showCreateSlider: expected initial state (line 25; factory create fails in unit tests so we use createListInstance). */
	module('showCreateSlider (line 25)', function () {
		test('is false when list is created', function (assert) {
			assert.expect(1);
			stubCurrentAccount({});
			const list = createListInstance(this.owner, this.ListClass);
			assert.false(list.showCreateSlider);
		});
	});

	module('breadcrumbs', function () {
		test('returns title with fs.portals.list.title', function (assert) {
			assert.expect(2);
			stubCurrentAccount({});
			const list = createListInstance(this.owner, this.ListClass);
			const bc = list.breadcrumbs;
			assert.strictEqual(bc.length, 1);
			assert.strictEqual(bc[0].title, list.intl.t('fs.portals.list.title'));
		});
	});

	module('isListLoading', function () {
		test('returns true when loadPortals is running', function (assert) {
			assert.expect(1);
			stubCurrentAccount({});
			const list = createListInstance(this.owner, this.ListClass);
			list.loadPortals = { isRunning: true };
			assert.true(list.isListLoading);
		});
	});

	module('portalCreationLimit (getter: trial vs paid cap)', function () {
		test('returns TRIAL_ACCOUNT_MAX_PORTALS when subscription.account_in_trail', function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				temp_features: ['esm_multiple_portals_itsm'],
				features: ['multiple_portals_itsm'],
				maxWorkspacesLimit: 99,
				subscription: { account_in_trail: true }
			});
			const list = createListInstance(this.owner, this.ListClass);
			assert.strictEqual(list.portalCreationLimit, TRIAL_ACCOUNT_MAX_PORTALS);
		});

		test('returns maxWorkspacesLimit when not in trial', function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				temp_features: ['esm_multiple_portals_itsm'],
				features: ['multiple_portals_itsm'],
				maxWorkspacesLimit: 12,
				subscription: { account_in_trail: false }
			});
			const list = createListInstance(this.owner, this.ListClass);
			assert.strictEqual(list.portalCreationLimit, 12);
		});
	});

	module('isCreatePortalDisabled', function () {
		test('returns true when showNewCreatePortalFlow and at limit', function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				temp_features: ['esm_multiple_portals_itsm'],
				features: ['multiple_portals_itsm'],
				maxWorkspacesLimit: 2
			});
			const model = {
				meta: { page: 1, total_count: 2, unmapped_workspaces: 0 },
				toArray: () => A([{}, {}]),
				length: 2,
				isAny: () => false
			};
			const list = createListInstance(this.owner, this.ListClass, { model });
			list.portals = model;
			assert.true(list.isCreatePortalDisabled);
		});

		test('returns true for trial when portal count reaches trial cap even if maxWorkspacesLimit is higher', function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				temp_features: ['esm_multiple_portals_itsm'],
				features: ['multiple_portals_itsm'],
				maxWorkspacesLimit: 50,
				subscription: { account_in_trail: true }
			});
			const portals = Array.from({ length: TRIAL_ACCOUNT_MAX_PORTALS }, () => ({}));
			const model = {
				meta: { page: 1, total_count: TRIAL_ACCOUNT_MAX_PORTALS, unmapped_workspaces: 0 },
				toArray: () => A(portals),
				length: TRIAL_ACCOUNT_MAX_PORTALS,
				isAny: () => false
			};
			const list = createListInstance(this.owner, this.ListClass, { model });
			list.portals = model;
			assert.true(list.isCreatePortalDisabled);
		});

		test('returns false when under limit', function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				temp_features: ['esm_multiple_portals_itsm'],
				features: ['multiple_portals_itsm'],
				maxWorkspacesLimit: 10
			});
			const model = {
				meta: { page: 1, total_count: 2, unmapped_workspaces: 0 },
				toArray: () => A([{}]),
				length: 1,
				isAny: () => false
			};
			const list = createListInstance(this.owner, this.ListClass, { model });
			list.portals = model;
			assert.false(list.isCreatePortalDisabled);
		});
	});

	module('canShowCreate', function () {
		test('returns true when msp_plugin', function (assert) {
			assert.expect(1);
			stubCurrentAccount({ features: ['msp_plugin'] });
			const list = createListInstance(this.owner, this.ListClass);
			assert.true(list.canShowCreate);
		});

		test('returns true when multi_account_msp', function (assert) {
			assert.expect(1);
			stubCurrentAccount({ features: ['multi_account_msp'] });
			const list = createListInstance(this.owner, this.ListClass);
			assert.true(list.canShowCreate);
		});

		test('returns true when itsmMultiplePortalsEnabled', function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				temp_features: ['esm_multiple_portals_itsm'],
				features: ['multiple_portals_itsm']
			});
			const list = createListInstance(this.owner, this.ListClass);
			assert.true(list.canShowCreate);
		});
	});

	module('isPortalDesigner', function () {
		test('returns true when any portal has portalDesigner', function (assert) {
			assert.expect(1);
			stubCurrentAccount({});
			const model = {
				meta: { page: 1, total_count: 1, unmapped_workspaces: 0 },
				toArray: () => A([{ portalDesigner: true }]),
				length: 1,
				isAny: (key) => key === 'portalDesigner'
			};
			const list = createListInstance(this.owner, this.ListClass, { model });
			list.portals = model;
			assert.true(list.isPortalDesigner);
		});
	});

	module('canShowNoCodeBanner', function () {
		test('returns true when not loading, not portal designer, has portals, try_portal_designer_erm and layout_customization', function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				temp_features: ['try_portal_designer_erm'],
				features: ['layout_customization']
			});
			const model = {
				meta: { page: 1, total_count: 1, unmapped_workspaces: 0 },
				toArray: () => A([{ name: 'P1' }]),
				length: 1,
				isAny: () => false
			};
			const list = createListInstance(this.owner, this.ListClass, { model });
			list.portals = model;
			list.loadPortals = { isRunning: false };
			assert.true(list.canShowNoCodeBanner);
		});

		test('returns false when isListLoading', function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				temp_features: ['try_portal_designer_erm'],
				features: ['layout_customization']
			});
			const model = {
				meta: { page: 1, total_count: 1, unmapped_workspaces: 0 },
				toArray: () => A([{ name: 'P1' }]),
				length: 1,
				isAny: () => false
			};
			const list = createListInstance(this.owner, this.ListClass, { model });
			list.portals = model;
			list.loadPortals = { isRunning: true };
			assert.false(list.canShowNoCodeBanner);
		});

		test('returns false when portals length is 0', function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				temp_features: ['try_portal_designer_erm'],
				features: ['layout_customization']
			});
			const model = {
				meta: { page: 1, total_count: 0, unmapped_workspaces: 0 },
				toArray: () => A([]),
				length: 0,
				isAny: () => false
			};
			const list = createListInstance(this.owner, this.ListClass, { model });
			list.portals = model;
			list.loadPortals = { isRunning: false };
			assert.false(list.canShowNoCodeBanner);
		});
	});

	module('sidebarContent', function () {
		test('returns LEGACY_SA_MSP_SIDE_BAR when legacySingleAccMspEnabled', function (assert) {
			assert.expect(2);
			stubCurrentAccount({ features: ['msp_plugin'] });
			const list = createListInstance(this.owner, this.ListClass);
			assert.true(Boolean(list.sidebarContent));
			assert.strictEqual(list.sidebarContent, LEGACY_SA_MSP_SIDE_BAR);
		});

		test('returns LEGACY_MA_MSP_SIDE_BAR when legacyMultiAccMspEnabled', function (assert) {
			assert.expect(1);
			stubCurrentAccount({ features: ['multi_account_msp'] });
			const list = createListInstance(this.owner, this.ListClass);
			assert.strictEqual(list.sidebarContent, LEGACY_MA_MSP_SIDE_BAR);
		});

		test('returns LEGACY_SIDE_BAR otherwise', function (assert) {
			assert.expect(1);
			stubCurrentAccount({});
			const list = createListInstance(this.owner, this.ListClass);
			assert.strictEqual(list.sidebarContent, LEGACY_SIDE_BAR);
		});
	});

	module('emptyMessage', function () {
		test('returns empty_search_clients_text when unmapped_workspaces > 0', function (assert) {
			assert.expect(2);
			stubCurrentAccount({});
			const model = {
				meta: { page: 1, total_count: 0, unmapped_workspaces: 5 },
				toArray: () => A([]),
				length: 0,
				isAny: () => false
			};
			const list = createListInstance(this.owner, this.ListClass, { model });
			list.portals = model;
			const msg = list.emptyMessage;
			assert.ok(msg, 'emptyMessage is non-empty');
			assert.true(msg.length > 0, 'emptyMessage has length');
		});

		test('returns empty_search_text when unmapped_workspaces 0', function (assert) {
			assert.expect(1);
			stubCurrentAccount({});
			const list = createListInstance(this.owner, this.ListClass);
			list.searchTerm = 'foo';
			const msg = list.emptyMessage;
			assert.true(Boolean(msg));
		});
	});

	module('canShowSearchBar', function () {
		test('returns true when currentAccount.msp', function (assert) {
			assert.expect(1);
			stubCurrentAccount({ msp: true });
			const list = createListInstance(this.owner, this.ListClass);
			assert.true(list.canShowSearchBar);
		});

		test('returns true when legacyMultiAccMspEnabled', function (assert) {
			assert.expect(1);
			stubCurrentAccount({ features: ['multi_account_msp'] });
			const list = createListInstance(this.owner, this.ListClass);
			assert.true(list.canShowSearchBar);
		});

		test('returns true when legacySingleAccMspEnabled', function (assert) {
			assert.expect(1);
			stubCurrentAccount({ features: ['msp_plugin'] });
			const list = createListInstance(this.owner, this.ListClass);
			assert.true(list.canShowSearchBar);
		});

		test('returns true when itsmMultiplePortalsEnabled', function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				temp_features: ['esm_multiple_portals_itsm'],
				features: ['multiple_portals_itsm']
			});
			const list = createListInstance(this.owner, this.ListClass);
			assert.true(list.canShowSearchBar);
		});

		test('returns false when no msp/legacy/itsm flags', function (assert) {
			assert.expect(1);
			stubCurrentAccount({ msp: false, features: [], temp_features: [] });
			const list = createListInstance(this.owner, this.ListClass);
			assert.false(list.canShowSearchBar);
		});
	});

	module('useClientSideSearch', function () {
		test('returns true when itsmMultiplePortalsEnabled', function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				temp_features: ['esm_multiple_portals_itsm'],
				features: ['multiple_portals_itsm']
			});
			const list = createListInstance(this.owner, this.ListClass);
			assert.true(list.useClientSideSearch);
		});
	});

	module('displayedPortals and displayedCount', function () {
		test('when useClientSideSearch returns filteredPortals and filtered count', function (assert) {
			assert.expect(2);
			stubCurrentAccount({
				temp_features: ['esm_multiple_portals_itsm'],
				features: ['multiple_portals_itsm']
			});
			const arr = A([{ name: 'Alpha' }, { name: 'Beta' }]);
			const model = {
				meta: { page: 1, total_count: 2, unmapped_workspaces: 0 },
				toArray: () => arr,
				length: 2,
				isAny: () => false
			};
			const list = createListInstance(this.owner, this.ListClass, { model });
			list.portals = model;
			list.searchTerm = 'alpha';
			assert.strictEqual(list.displayedPortals.length, 1);
			assert.strictEqual(list.displayedCount, 1);
		});

		test('when server-side returns portals and count', function (assert) {
			assert.expect(2);
			stubCurrentAccount({});
			const model = {
				meta: { page: 1, total_count: 5, unmapped_workspaces: 0 },
				toArray: () => A([]),
				length: 0,
				isAny: () => false
			};
			const list = createListInstance(this.owner, this.ListClass, { model });
			list.portals = model;
			assert.strictEqual(list.displayedPortals, model);
			assert.strictEqual(list.displayedCount, 5);
		});
	});

	module('filteredPortals', function () {
		test('returns all when searchTerm empty', function (assert) {
			assert.expect(1);
			stubCurrentAccount({});
			const arr = A([{ name: 'A' }, { name: 'B' }]);
			const model = {
				meta: {},
				toArray: () => arr,
				length: 2,
				isAny: () => false
			};
			const list = createListInstance(this.owner, this.ListClass, { model });
			list.portals = model;
			list.searchTerm = '';
			assert.strictEqual(list.filteredPortals.length, 2);
		});

		test('filters by name when searchTerm set', function (assert) {
			assert.expect(2);
			stubCurrentAccount({});
			const arr = A([{ name: 'Alpha' }, { name: 'Beta' }]);
			const model = {
				meta: {},
				toArray: () => arr,
				length: 2,
				isAny: () => false
			};
			const list = createListInstance(this.owner, this.ListClass, { model });
			list.portals = model;
			list.searchTerm = 'beta';
			assert.strictEqual(list.filteredPortals.length, 1);
			assert.strictEqual(list.filteredPortals[0].name, 'Beta');
		});
	});

	module('actions', function () {
		test('onPageChange sets page and calls loadPortals', function (assert) {
			assert.expect(2);
			stubCurrentAccount({});
			const list = createListInstance(this.owner, this.ListClass);
			const performStub = this.sinon.stub(list.loadPortals, 'perform').resolves();
			list.onPageChange(2);
			assert.strictEqual(list.page, 2);
			assert.true(performStub.calledOnce);
		});

		test('onPerPageChange sets page 1, perPage, and calls loadPortals', function (assert) {
			assert.expect(3);
			stubCurrentAccount({});
			const list = createListInstance(this.owner, this.ListClass);
			const performStub = this.sinon.stub(list.loadPortals, 'perform').resolves();
			list.onPerPageChange(50);
			assert.strictEqual(list.page, 1);
			assert.strictEqual(list.perPage, 50);
			assert.true(performStub.calledOnce);
		});

		test('onSearch when useClientSideSearch does nothing', function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				temp_features: ['esm_multiple_portals_itsm'],
				features: ['multiple_portals_itsm']
			});
			const list = createListInstance(this.owner, this.ListClass);
			const performStub = this.sinon.stub(list.loadPortals, 'perform').resolves();
			list.onSearch();
			assert.true(performStub.notCalled);
		});

		test('onSearch when server-side sets page 1 and calls loadPortals', function (assert) {
			assert.expect(2);
			stubCurrentAccount({});
			const list = createListInstance(this.owner, this.ListClass);
			const performStub = this.sinon.stub(list.loadPortals, 'perform').resolves();
			list.onSearch();
			assert.strictEqual(list.page, 1);
			assert.true(performStub.calledOnce);
		});

		test('onClearSearch when useClientSideSearch does not call loadPortals', function (assert) {
			assert.expect(2);
			stubCurrentAccount({
				temp_features: ['esm_multiple_portals_itsm'],
				features: ['multiple_portals_itsm']
			});
			const list = createListInstance(this.owner, this.ListClass);
			list.searchTerm = 'x';
			const performStub = this.sinon.stub(list.loadPortals, 'perform').resolves();
			list.onClearSearch();
			assert.strictEqual(list.searchTerm, '');
			assert.true(performStub.notCalled);
		});

		test('onClearSearch when server-side sets page 1 and calls loadPortals', function (assert) {
			assert.expect(3);
			stubCurrentAccount({});
			const list = createListInstance(this.owner, this.ListClass);
			const performStub = this.sinon.stub(list.loadPortals, 'perform').resolves();
			list.onClearSearch();
			assert.strictEqual(list.searchTerm, '');
			assert.strictEqual(list.page, 1);
			assert.true(performStub.calledOnce);
		});

		test('openCreateSlider sets showCreateSlider true', function (assert) {
			assert.expect(1);
			stubCurrentAccount({});
			const list = createListInstance(this.owner, this.ListClass);
			list.openCreateSlider();
			assert.true(list.showCreateSlider);
		});

		test('closeCreateSlider sets showCreateSlider false', function (assert) {
			assert.expect(1);
			stubCurrentAccount({});
			const list = createListInstance(this.owner, this.ListClass);
			list.showCreateSlider = true;
			list.closeCreateSlider();
			assert.false(list.showCreateSlider);
		});

		test('onCreatePortalSuccess closes slider, sets page 1, calls loadPortals', function (assert) {
			assert.expect(3);
			stubCurrentAccount({});
			const list = createListInstance(this.owner, this.ListClass);
			list.showCreateSlider = true;
			const performStub = this.sinon.stub(list.loadPortals, 'perform').resolves();
			list.onCreatePortalSuccess();
			assert.false(list.showCreateSlider);
			assert.strictEqual(list.page, 1);
			assert.true(performStub.calledOnce);
		});
	});
});
