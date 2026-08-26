import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, find, waitUntil, click, triggerEvent } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { t, setupIntl } from 'ember-intl/test-support';
import { setupMirage } from 'ember-cli-mirage/test-support';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import list from 'freshservice/tests/pages/components/admin/portals/list';
import createPortalSlider from 'freshservice/tests/pages/components/admin/portals/create-portal-slider';
import commonUtils from 'freshservice/utils/common';
import workspacesList from 'freshservice/tests/pages/components/admin/portals/workspaces-list';
import window, { setupWindowMock } from 'ember-window-mock';
import { assertTooltipContent } from 'ember-tooltips/test-support';
import { TRIAL_ACCOUNT_MAX_PORTALS } from 'freshservice/constants/admin/portal';

const TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 1,
};

module(
	'Integration | Component | Admin | portals/list',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);
		setupMirage(hooks);
		setupIntl(hooks);

		async function renderComponent() {
			this.model = await this.store.query('portal', {
				page: 1,
				per_page: 30
			});

			return render(hbs`<Admin::Portals::List @model={{this.model}} />`);
		}

		hooks.beforeEach(async function () {
			stubCurrentAccount(TEST_ACCOUNT);
			this.store = this.owner.lookup('service:store');
			this.sinon = getSinonContext();
			await this.store.findAll('workspace');
			window.sessionStorage.setItem('storage:sessions/portals', JSON.stringify({}));
		});

		test('Should render portals list page', async function (assert) {
			this.server.createList('portal', 60);
			await renderComponent.call(this);

			let portal =
				list.portalsListPage.contentList.listItem.objectAt(0);
			assert.ok(
				list.portalsListPage.pageSubheader.isVisible,
				'Should show page subheader'
			);
			assert.equal(
				list.portalsListPage.pageSubheader.title.text,
				t('fs.portals.list.title_with_count', {
					count: 60
				}),
				'Should show page subheader with title "Support portals (60)"'
			);
			assert.notOk(
				list.portalsListPage.pageSubheader.addPortalBtn.isVisible,
				'Should not show Add portal button as "msp_plugin" feature is not present'
			);
			assert.equal(
				list.portalsListPage.contentList.listItem.length,
				30,
				'Should render first page of portals list'
			);
			assert.equal(
				portal.portalName.text,
				this.model.firstObject.name,
				'Should show name of the first entry in the portals list'
			);
			assert.ok(
				portal.existingCustomizerBtn.isVisible,
				'Should show Existing customization button'
			);
			assert.notOk(
				list.portalsListPage.portalBanner.isVisible,
				'Should hide Portal designer banner'
			);
		});

		test('Should render portal designer banner', async function (assert) {
			stubCurrentAccount({
				...TEST_ACCOUNT,
				temp_features: ['try_portal_designer_erm'],
				features: ['layout_customization']
			});
			this.server.createList('portal', 6);
			await renderComponent.call(this);

			assert.ok(
				list.portalsListPage.portalBanner.isVisible,
				'Should show Portal designer banner as "try_portal_designer_erm" and "layout_customization" features are enabled'
			);
		});

		test('Should navigate to the next and previous page', async function (assert) {
			stubCurrentAccount({
				...TEST_ACCOUNT,
				features: ['msp_plugin']
			});
			this.server.createList('portal', 60);
			await renderComponent.call(this);

			assert.equal(
				list.portalsListPage.contentList.listItem.length,
				30,
				'Should render first page of portals list'
			);

			await list.portalsListPage.contentList.pagination.nextBtn.click();
			assert.equal(
				list.portalsListPage.contentList.listItem.length,
				30,
				'Should render second page of portals list'
			);

			assert.ok(list.portalsListPage.contentList.pagination.nextBtn.isBtnDisabled, 'Should disable the Next button as there are no more pages');

			await list.portalsListPage.contentList.pagination.prevBtn.click();

			assert.ok(list.portalsListPage.contentList.pagination.prevBtn.isBtnDisabled, 'Should disable the Previous button as there are no more previous pages');
		});

		test('Should show default tag for main portal and layout customization button if portal designer is enabled', async function (assert) {
			this.server.create('portal', { id: 1 }, 'withMainPortal');
			this.server.create('portal', { id: 2 }, 'withPortalDesigner');

			await renderComponent.call(this);

			assert.ok(list.portalsListPage.contentList.listItem.objectAt(0).defaultTag.isVisible, 'Should show default tag for first item');

			assert.ok(list.portalsListPage.contentList.listItem.objectAt(1).customizeBtn, 'Should show Customize portal button as portal designer flag is true');
		});

		test('Should change perpage dropdown and list selected number of items', async function (assert) {
			this.server.createList('portal', 60);
			stubCurrentAccount({
				...TEST_ACCOUNT,
				features: ['multi_account_msp']
			});
			await renderComponent.call(this);

			assert.equal(
				list.portalsListPage.contentList.listItem.length,
				30,
				'Should render 30 items as perPage value default to 30'
			);

			await list.portalsListPage.contentList.pagination.paginationCount.dropdown.trigger.click();

			await list.portalsListPage.contentList.pagination.paginationCount.dropdown.contents.objectAt(1).item.click();

			await settled();

			assert.equal(
				list.portalsListPage.contentList.listItem.length,
				50,
				'Shoudl render 50 items as perPage value switched to 50'
			);

			await list.portalsListPage.contentList.pagination.paginationCount.dropdown.trigger.click();

			await list.portalsListPage.contentList.pagination.paginationCount.dropdown.contents.objectAt(0).item.click();

			assert.equal(
				list.portalsListPage.contentList.listItem.length,
				30,
				'Should render again 30 items as perPage value switched to 30'
			);
		});

		test('Should throw error in toastr if portals api failed', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			this.server.createList('portal', 60);
			stubCurrentAccount({
				...TEST_ACCOUNT,
				features: ['msp_plugin']
			});
			await renderComponent.call(this);

			this.server.internalError = true;
			await list.portalsListPage.contentList.pagination.nextBtn.click();

			assert.ok(
				dangerFlash.calledWith(t('fs.errors.something_went_wrong')),
				'Should show something went wrong flash message as portals list api throws error'
			);
		});

		test('Should show error when portals search API fails (covers loadPortals catch and query param)', async function (assert) {
			assert.expect(1);
			const dangerFlash = spyFlashMessage('danger');
			this.server.createList('portal', 60);
			stubCurrentAccount({
				...TEST_ACCOUNT,
				features: ['msp_plugin']
			});
			await renderComponent.call(this);

			this.server.internalError = true;
			await list.portalsListPage.pageSubheader.searchInput.fill('hello');
			await list.portalsListPage.pageSubheader.searchInput.triggerKeyUp();
			await settled();

			assert.ok(
				dangerFlash.calledWith(t('fs.errors.something_went_wrong')),
				'Should show error when portals search API fails (loadPortals with query param and catch branch)'
			);
		});

		test('Should search and clear search for portals list page', async function (assert) {
			stubCurrentAccount({
				...TEST_ACCOUNT,
				features: ['msp_plugin']
			});
			this.server.createList('portal', 60);
			await renderComponent.call(this);

			await list.portalsListPage.pageSubheader.searchInput.fill('hello');

			await list.portalsListPage.pageSubheader.searchInput.triggerKeyUp();

			await settled();

			assert.equal(
				list.portalsListPage.contentList.listItem.length,
				2,
				'Should render 2 portals with the given search term page'
			);

			await list.portalsListPage.pageSubheader.searchClearBtn.click(); 

			assert.equal(
				list.portalsListPage.contentList.listItem.length,
				30,
				'Should render 30 portals in first page after the search term is cleared'
			);
		});

		test('Should delete the portal by clicking on delete option', async function (assert) {
			this.server.createList('portal', 6);

			await renderComponent.call(this);

			assert.expect(2);

			await list.portalsListPage.contentList.listItem.objectAt(0).moreBtnContainer.trigger.click();

			await list.portalsListPage.contentList.listItem.objectAt(0).moreBtnContainer.deletePortalOption.click();

			assert.ok(list.deleteModal.isVisible, 'Delete confirmation modal should be rendered');

			this.sinon.stub(commonUtils, 'nativeFormSubmit'); // Stub nativeFormSubmit

			await list.deleteModal.deleteBtn.click();

			assert.ok(
				commonUtils.nativeFormSubmit.calledOnce,
				'nativeFormSubmit should be called once'
			);
		});

		module('MSP mode to show client details', function (hooks) {
			hooks.beforeEach(async function () {
				stubCurrentAccount({
					...TEST_ACCOUNT,
					msp: true
				});
				this.server.createList('workspace', 33);
			});

			test('MSP_ENV: Should show client names associated with each portal in msp mode', async function (assert) {

				this.server.create('portal', { id: 1 }, 'withWorkspaces');
				await renderComponent.call(this);

				assert.ok(list.portalsListPage.contentList.listItem.objectAt(0).workspacesList.firstName.isVisible, 'Should show Client name in msp mode');
			});

			test('MSP_ENV: Should open workspace list modal when we click on +more button for each portal', async function (assert) {
				this.server.create('portal', { id: 1 }, 'withWorkspaces');
				await renderComponent.call(this);

				const moreBtn = list.portalsListPage.contentList.listItem.objectAt(0).workspacesList.moreText;
				assert.equal(moreBtn.text, t('fs.portals.list.workspaces_more', { count: 32 }), 'Should show workspace count as +32 more');

				await moreBtn.click();

				assert.ok(workspacesList.list.isVisible, 'Workspace list modal is opened after we click +32 more button');
				assert.equal(workspacesList.list.items.length, 30, 'First 30 Workspace list is rendered after we click +32 more button');
			});

			test('MSP_ENV: Should open workspace list modal and render page 2 items when we scroll down and should close after we click done', async function (assert) {
				this.server.create('portal', { id: 1 }, 'withWorkspaces');

				const loadMoreScroll = async () => {
					let loader = await find('.infinity-loader');
					await loader?.scrollIntoView();
					await waitUntil(() => workspacesList.list.items.length === 33);
				}
				const moreBtn = list.portalsListPage.contentList.listItem.objectAt(0).workspacesList.moreText;

				await renderComponent.call(this);
				await moreBtn.click();
				assert.equal(workspacesList.list.items.length, 30, 'First 30 Workspace list is rendered after we click +32 more button');

				await loadMoreScroll(2);
				assert.equal(workspacesList.list.items.length, 33, 'All 33 Workspace list is rendered after we scroll down');

				await list.workspaceListModal.doneBtn.click();
				assert.notOk(workspacesList.list.isVisible, 'Workspace list modal is closed after clicking done');
			});

			test('MSP_ENV: Should throw error in toastr if  api failed', async function (assert) {
				const dangerFlash = spyFlashMessage('danger');
				const moreBtn = list.portalsListPage.contentList.listItem.objectAt(0).workspacesList.moreText;

				this.server.create('portal', { id: 1 }, 'withWorkspaces');
				await renderComponent.call(this);

				this.server.internalError = true;
				await moreBtn.click();

				assert.ok(
					dangerFlash.calledWith(t('fs.errors.something_went_wrong')),
					'Should show something went wrong flash message as workspaces list api throws error'
				);
			});

		test('MSP_ENV: Should throw error if delete api fails in msp mode', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			this.server.create('portal', { id: 1 }, 'withWorkspaces');
			this.server.create('portal', { id: 2 });
	
			await renderComponent.call(this);
	
			await list.portalsListPage.contentList.listItem.objectAt(0).moreBtnContainer.trigger.click();

			this.server.internalError = true;
	
			await list.portalsListPage.contentList.listItem.objectAt(0).moreBtnContainer.deletePortalOption.click();
	
			assert.ok(
				dangerFlash.calledWith(t('fs.errors.something_went_wrong')),
				'Should show something went wrong flash message as delete api throws error'
			);
		});
	});

	module('list-item | ITSM Multiportal', function (hooks) {
		setupWindowMock(hooks);

		// Prevent navigation to MFE route /admin/portal/:id/template (not in Ember); assert URL instead
		hooks.beforeEach(function () {
			this._preventPortalTemplateNav = (e) => {
				const a = e.target && e.target.closest ? e.target.closest('a[href*="/admin/portal/"]') : null;
				if (a && a.getAttribute('href').includes('/template')) {
					e.preventDefault();
				}
			};
			document.addEventListener('click', this._preventPortalTemplateNav, true);
		});
		hooks.afterEach(function () {
			document.removeEventListener('click', this._preventPortalTemplateNav, true);
		});

		const ITSM_MULTIPORTAL_ACCOUNT = {
			...TEST_ACCOUNT,
			temp_features: ['esm_multiple_portals_itsm'],
			features: ['multiple_portals_itsm'],
			maxWorkspacesLimit: 5,
			msp: false
		};

		hooks.beforeEach(function () {
			stubCurrentAccount(ITSM_MULTIPORTAL_ACCOUNT);
		});

		test('Should disable clone button when total portals equals max workspace limit', async function (assert) {
			assert.expect(1);
			this.server.createList('portal', 5);
			await renderComponent.call(this);

			assert.ok(
				find('.clone-btn').disabled,
				'Clone button should be disabled when portal count equals maxWorkspacesLimit'
			);
		});

		test('Should hide ITSM clone CTA when account is MSP', async function (assert) {
			assert.expect(1);
			stubCurrentAccount({ ...ITSM_MULTIPORTAL_ACCOUNT, msp: true });
			this.server.createList('portal', 2);
			await renderComponent.call(this);

			assert.notOk(
				find('.non-msp-cta-container'),
				'ITSM CTA container should be absent for MSP accounts'
			);
		});

		test('Should use router.urlFor for portal settings link when portal designer is enabled', async function (assert) {
			assert.expect(2);
			const routerService = this.owner.lookup('service:router');
			this.sinon.stub(routerService, 'urlFor').returns('/portal-customise/1');

			this.server.create('portal', { id: 1 }, 'withPortalDesigner');
			await renderComponent.call(this);

			assert.equal(
				find('.portal-name').getAttribute('href'),
				'/portal-customise/1',
				'Portal settings URL should be the value returned by router.urlFor'
			);
			assert.ok(
				routerService.urlFor.calledWith('portal-customise.index', '1'),
				'Should call router.urlFor with portal-customise.index route'
			);
		});

		test('Should use admin template URL for portal settings when portal designer is not enabled', async function (assert) {
			assert.expect(1);
			this.server.create('portal', { id: 1 });
			await renderComponent.call(this);

			assert.equal(
				find('.portal-name').getAttribute('href'),
				'/admin/portal/1/template#portal-settings',
				'Portal settings URL should be the admin template path for non-portal-designer portals'
			);
		});

		test('Should transition to portal customise page after successful clone for portal designer portal', async function (assert) {
			assert.expect(2);
			const successFlash = spyFlashMessage('success');
			const fetchService = this.owner.lookup('service:fetch');
			this.sinon.stub(fetchService, 'request').resolves({ portal: { id: 999 } });
			const routerService = this.owner.lookup('service:router');
			this.sinon.stub(routerService, 'transitionTo');

			this.server.create('portal', { id: 1 }, 'withPortalDesigner');
			await renderComponent.call(this);

			await click(find('.clone-btn'));

			assert.ok(
				routerService.transitionTo.calledWith('portal-customise.index', 999),
				'Should call router.transitionTo with portal-customise.index and cloned portal id'
			);
			assert.ok(
				successFlash.calledWith(t('fs.portals.clone.success')),
				'Should show clone success flash message'
			);
		});

		test('Should show error flash when clone response has no portal id', async function (assert) {
			assert.expect(1);
			const dangerFlash = spyFlashMessage('danger');
			const fetchService = this.owner.lookup('service:fetch');
			this.sinon.stub(fetchService, 'request').resolves({ portal: {} });

			this.server.create('portal', { id: 1 });
			await renderComponent.call(this);

			await click(find('.clone-btn'));

			assert.ok(
				dangerFlash.calledWith(t('fs.errors.something_went_wrong')),
				'Should show something went wrong flash when clone response has no portal id'
			);
		});

		test('Should show server error message when clone API fails with an error message', async function (assert) {
			assert.expect(1);
			const dangerFlash = spyFlashMessage('danger');
			const fetchService = this.owner.lookup('service:fetch');
			const error = new Error('Unprocessable Entity');
			error.errors = [{ message: 'Clone failed' }];
			this.sinon.stub(fetchService, 'request').rejects(error);

			this.server.create('portal', { id: 1 });
			await renderComponent.call(this);

			await click(find('.clone-btn'));

			assert.ok(
				dangerFlash.calledWith('Clone failed'),
				'Should show the specific error message returned by the API'
			);
		});

		test('Should show generic error message when clone API fails without an error message', async function (assert) {
			assert.expect(1);
			const dangerFlash = spyFlashMessage('danger');
			const fetchService = this.owner.lookup('service:fetch');
			this.sinon.stub(fetchService, 'request').rejects(new Error('Server Error'));

			this.server.create('portal', { id: 1 });
			await renderComponent.call(this);

			await click(find('.clone-btn'));

			assert.ok(
				dangerFlash.calledWith(t('fs.errors.something_went_wrong')),
				'Should show generic error message when clone API response has no error message'
			);
		});
	});

	module('List-item getters (portalUrl, portalSettingsUrl, isItsmMultiportalEnabled, isMspAccount)', function (hooks) {
		setupWindowMock(hooks);

		hooks.beforeEach(function () {
			this._preventPortalTemplateNav = (e) => {
				const a = e.target && e.target.closest ? e.target.closest('a[href*="/admin/portal/"]') : null;
				if (a && a.getAttribute('href').includes('/template')) {
					e.preventDefault();
				}
			};
			document.addEventListener('click', this._preventPortalTemplateNav, true);
		});
		hooks.afterEach(function () {
			document.removeEventListener('click', this._preventPortalTemplateNav, true);
		});

		const ITSM_MULTIPORTAL_ACCOUNT = {
			...TEST_ACCOUNT,
			temp_features: ['esm_multiple_portals_itsm'],
			features: ['multiple_portals_itsm'],
			maxWorkspacesLimit: 5,
			msp: false
		};

		test('portalUrl: view-portal link uses full_domain when mainPortal and empty portal_url', async function (assert) {
			assert.expect(2);
			stubCurrentAccount({ ...ITSM_MULTIPORTAL_ACCOUNT, full_domain: 'test.example.com' });
			this.server.create('portal', { id: 1, main_portal: true, portal_url: '' });
			await renderComponent.call(this);

			const viewPortalLink = find('[data-test-id="view-portal"]');
			assert.ok(viewPortalLink, 'View portal link is present for ITSM multiportal');
			assert.equal(
				viewPortalLink.getAttribute('href'),
				'https://test.example.com/support/home',
				'View portal href is currentAccount.full_domain + /support/home'
			);
		});

		test('portalUrl: view-portal link uses portal.portalUrl when not mainPortal', async function (assert) {
			assert.expect(1);
			stubCurrentAccount(ITSM_MULTIPORTAL_ACCOUNT);
			this.server.create('portal', { id: 1, portal_url: 'https://custom.freshservice.com' });
			await renderComponent.call(this);

			assert.equal(
				find('[data-test-id="view-portal"]').getAttribute('href'),
				'https://custom.freshservice.com/support/home',
				'View portal href is portal.portalUrl + /support/home'
			);
		});

		test('isItsmMultiportalEnabled: ITSM CTA (view portal, clone) visible when temp feature present', async function (assert) {
			assert.expect(1);
			stubCurrentAccount(ITSM_MULTIPORTAL_ACCOUNT);
			this.server.create('portal', { id: 1 });
			await renderComponent.call(this);

			assert.ok(find('.non-msp-cta-container'), 'ITSM multiportal CTA is visible when esm_multiple_portals_itsm is present');
		});

		test('isItsmMultiportalEnabled: no ITSM CTA and portal name link is itil edit when temp feature absent', async function (assert) {
			assert.expect(2);
			stubCurrentAccount(TEST_ACCOUNT);
			this.server.create('portal', { id: 1 });
			await renderComponent.call(this);

			assert.notOk(find('.non-msp-cta-container'), 'ITSM CTA is not shown without esm_multiple_portals_itsm');
			assert.equal(
				find('.portal-name').getAttribute('href'),
				'/itil/portals/1/edit',
				'Portal settings URL falls back to itil edit when not ITSM multiportal'
			);
		});

		test('isMspAccount: ITSM CTA hidden when account is MSP', async function (assert) {
			assert.expect(1);
			stubCurrentAccount({ ...ITSM_MULTIPORTAL_ACCOUNT, msp: true });
			this.server.create('portal', { id: 1 });
			await renderComponent.call(this);

			assert.notOk(find('.non-msp-cta-container'), 'ITSM CTA is hidden for MSP accounts');
		});

		test('portalSettingsUrl: router.urlFor when ITSM multiportal, no msp_plugin, not MSP, portalDesigner true', async function (assert) {
			assert.expect(2);
			stubCurrentAccount(ITSM_MULTIPORTAL_ACCOUNT);
			const routerService = this.owner.lookup('service:router');
			this.sinon.stub(routerService, 'urlFor').returns('/portal-customise/5');

			this.server.create('portal', { id: 5 }, 'withPortalDesigner');
			await renderComponent.call(this);

			assert.equal(find('.portal-name').getAttribute('href'), '/portal-customise/5', 'Uses router.urlFor for portal-customise');
			assert.true(routerService.urlFor.calledWith('portal-customise.index', '5'));
		});

		test('portalSettingsUrl: admin template path when ITSM multiportal, no msp_plugin, not MSP, portalDesigner false', async function (assert) {
			assert.expect(1);
			stubCurrentAccount(ITSM_MULTIPORTAL_ACCOUNT);
			this.server.create('portal', { id: 7 });
			await renderComponent.call(this);

			assert.equal(
				find('.portal-name').getAttribute('href'),
				'/admin/portal/7/template#portal-settings',
				'Uses admin portal template URL when portal designer is disabled'
			);
		});

		test('portalSettingsUrl: itil edit path when not ITSM multiportal', async function (assert) {
			assert.expect(1);
			stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: [], features: [] });
			this.server.create('portal', { id: 3 });
			await renderComponent.call(this);

			assert.equal(
				find('.portal-name').getAttribute('href'),
				'/itil/portals/3/edit',
				'Uses itil edit path when ITSM multiportal is not enabled'
			);
		});

		test('portalSettingsUrl: itil edit path when msp_plugin feature is set', async function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				...ITSM_MULTIPORTAL_ACCOUNT,
				temp_features: ['esm_multiple_portals_itsm'],
				features: ['multiple_portals_itsm', 'msp_plugin']
			});
			this.server.create('portal', { id: 4 }, 'withPortalDesigner');
			await renderComponent.call(this);

			assert.equal(
				find('.portal-name').getAttribute('href'),
				'/itil/portals/4/edit',
				'Uses itil edit path when msp_plugin feature is present'
			);
		});

		test('portalSettingsUrl: itil edit path when isMspAccount', async function (assert) {
			assert.expect(1);
			stubCurrentAccount({ ...ITSM_MULTIPORTAL_ACCOUNT, msp: true });
			this.server.create('portal', { id: 6 }, 'withPortalDesigner');
			await renderComponent.call(this);

			assert.equal(
				find('.portal-name').getAttribute('href'),
				'/itil/portals/6/edit',
				'Uses itil edit path when account is MSP'
			);
		});
	});

	module('Create portal slider (coverage: initializers + window.location.href)', function (hooks) {
		setupWindowMock(hooks);

		const ITSM_CREATE_SLIDER_ACCOUNT = {
			...TEST_ACCOUNT,
			temp_features: ['esm_multiple_portals_itsm'],
			features: ['multiple_portals_itsm'],
			maxWorkspacesLimit: 10,
			msp: false
		};

		hooks.beforeEach(function () {
			stubCurrentAccount(ITSM_CREATE_SLIDER_ACCOUNT);
		});

		test('Opening slider mounts CreatePortalSlider (covers @tracked initializers)', async function (assert) {
			assert.expect(2);
			this.server.createList('portal', 2);
			await renderComponent.call(this);

			await click(find('[data-test-id="add-portal-btn"]'));

			assert.ok(find('.create-portal-slider'), 'Create portal slider is rendered when opened');
			assert.ok(createPortalSlider.portalNameInput.isVisible, 'Portal name input is visible');
		});

		test('Submit shows success and uses router when portal_designer true (avoids redirect to MFE route)', async function (assert) {
			assert.expect(3);
			const successFlash = spyFlashMessage('success');
			const fetchService = this.owner.lookup('service:fetch');
			const portalId = 99;
			const fetchStub = this.sinon.stub(fetchService, 'request').resolves({
				portal: { id: portalId, portal_designer: true }
			});
			const routerService = this.owner.lookup('service:router');
			this.sinon.stub(routerService, 'transitionTo').returns(Promise.resolve());

			this.server.createList('portal', 2);
			await this.store.findAll('workspace');
			await renderComponent.call(this);

			await click(find('[data-test-id="add-portal-btn"]'));

			await createPortalSlider.portalNameInput.fillIn('New Portal');
			await click(find('.create-portal-slider [data-test-id="modal-submit"]'));

			assert.true(fetchStub.calledWith('/portals'), 'fetch.request called for create portal');
			assert.true(routerService.transitionTo.calledWith('portal-customise.index', portalId), 'router.transitionTo used for portal_designer true');
			assert.ok(
				successFlash.calledWith(t('fs.portals.create.success')),
				'Success flash shown after create'
			);
		});
	});

	module('Portal creation trial limit', function (hooks) {
		const ITSM_BASE = {
			...TEST_ACCOUNT,
			temp_features: ['esm_multiple_portals_itsm'],
			features: ['multiple_portals_itsm'],
			msp: false
		};

		hooks.beforeEach(function () {
			window.sessionStorage.setItem('storage:sessions/portals', JSON.stringify({}));
		});

		test('[test-id: TC-61823908][FCT] Create portal button is disabled after 3 portals exist in a trial account', async function (assert) {
			assert.expect(2);
			stubCurrentAccount({
				...ITSM_BASE,
				maxWorkspacesLimit: 50,
				subscription: { account_in_trail: true }
			});
			this.server.createList('portal', TRIAL_ACCOUNT_MAX_PORTALS);
			await renderComponent.call(this);

			const addBtn = find('[data-test-id="add-portal-btn"]');
			assert.ok(addBtn.disabled, 'Create portal button should be disabled at trial cap');

			await triggerEvent('#add-portal-btn-wrapper', 'mouseenter');
			await waitUntil(
				() => document.querySelector('.portal-btn-disabled-tooltip.ember-tooltip-show'),
				{ timeout: 3000 }
			);

			assertTooltipContent(assert, {
				contentString: t('fs.portals.trial_account_max_portals_reached'),
				targetSelector: '#add-portal-btn-wrapper'
			});
		});

		test('[test-id: TC-61823907][FCT] Trial account allows creation of portals when count is below 3', async function (assert) {
			assert.expect(2);
			stubCurrentAccount({
				...ITSM_BASE,
				maxWorkspacesLimit: 50,
				subscription: { account_in_trail: true }
			});
			this.server.createList('portal', TRIAL_ACCOUNT_MAX_PORTALS - 1);
			await renderComponent.call(this);

			const addBtn = find('[data-test-id="add-portal-btn"]');
			assert.notOk(addBtn.disabled, 'Create portal button should be enabled when below trial cap');
			assert.notOk(
				find('.portal-btn-disabled-tooltip'),
				'Disabled tooltip should not be present when under trial limit'
			);
		});

		test('[test-id: TC-61823910][FCT] Default portal is counted toward the 3-portal limit in a trial account', async function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				...ITSM_BASE,
				maxWorkspacesLimit: 50,
				subscription: { account_in_trail: true }
			});
			this.server.create('portal', { id: 1 }, 'withMainPortal');
			this.server.createList('portal', TRIAL_ACCOUNT_MAX_PORTALS - 1);
			await renderComponent.call(this);

			const addBtn = find('[data-test-id="add-portal-btn"]');
			assert.ok(addBtn.disabled, 'Create portal button should be disabled when default + other portals reach trial cap');
		});

		test('[test-id: TC-61823912][FCT] Portal creation limit does not apply to non-trial accounts below their max workspace limit', async function (assert) {
			assert.expect(2);
			const maxWorkspacesLimit = 10;
			stubCurrentAccount({
				...ITSM_BASE,
				maxWorkspacesLimit,
				subscription: { account_in_trail: false }
			});
			this.server.createList('portal', TRIAL_ACCOUNT_MAX_PORTALS);
			await renderComponent.call(this);

			const addBtn = find('[data-test-id="add-portal-btn"]');
			assert.notOk(addBtn.disabled, 'Create portal button should be enabled for paid account below maxWorkspacesLimit');
			assert.notOk(
				find('.portal-btn-disabled-tooltip'),
				'Disabled tooltip should not be present for paid account under limit'
			);
		});

		test('[test-id: TC-61823912][FCT] Paid account shows max_portals_limit_reached tooltip when at max workspace limit', async function (assert) {
			assert.expect(1);
			const maxWorkspacesLimit = 4;
			stubCurrentAccount({
				...ITSM_BASE,
				maxWorkspacesLimit,
				subscription: { account_in_trail: false }
			});
			this.server.createList('portal', maxWorkspacesLimit);
			await renderComponent.call(this);

			await triggerEvent('#add-portal-btn-wrapper', 'mouseenter');
			await waitUntil(
				() => document.querySelector('.portal-btn-disabled-tooltip.ember-tooltip-show'),
				{ timeout: 3000 }
			);

			assertTooltipContent(assert, {
				contentString: t('fs.portals.max_portals_limit_reached', { count: maxWorkspacesLimit }),
				targetSelector: '#add-portal-btn-wrapper'
			});
		});

		test('[test-id: TC-61823913][FCT] Create portal button is re-enabled when portal count drops below trial cap', async function (assert) {
			assert.expect(2);
			stubCurrentAccount({
				...ITSM_BASE,
				maxWorkspacesLimit: 50,
				subscription: { account_in_trail: true }
			});
			this.server.createList('portal', TRIAL_ACCOUNT_MAX_PORTALS);
			await renderComponent.call(this);

			assert.ok(
				find('[data-test-id="add-portal-btn"]').disabled,
				'Create portal button should be disabled at trial cap'
			);

			this.server.db.portals.remove();
			this.server.createList('portal', TRIAL_ACCOUNT_MAX_PORTALS - 1);

			this.model = await this.store.query('portal', { page: 1, per_page: 30 });
			await render(hbs`<Admin::Portals::List @model={{this.model}} />`);

			assert.notOk(
				find('[data-test-id="add-portal-btn"]').disabled,
				'Create portal button should be re-enabled after portal count drops below trial cap'
			);
		});
	});
});
