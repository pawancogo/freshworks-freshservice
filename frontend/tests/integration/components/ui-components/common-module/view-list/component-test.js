import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { set, setProperties } from '@ember/object';
import { fillIn, render, waitFor } from '@ember/test-helpers';
import sinon from 'sinon';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import helpers from 'freshservice/tests/pages/components/ui-components/common-module/view-list';

const MOCK_DATA = {
	selectedView: 'Copy of New and My Open Tickets',
};

const COMMON_PROPS = {
	moduleConfig: MODULE_CONFIG,
	sidebarCallback: () => {},
	modelParams: {},
	title: 'Tickets View',
};

const FILTER_PROPS = {
	filtersListCallback: () => {
		this.set('filtersListLoaded', true);
	},
	filtersListLoaded: false,
};

const TEST_ACCOUNT = {
	customTranslations: {
		module_names: {
			ticket: 'ticket',
			tickets: 'tickets',
			Ticket: 'Ticket',
			Tickets: 'Tickets',
		},
	},
};

module(
	'Integration | Component | ui-components/common-module/view-list',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			this.server.loadFixtures('ticket-filters');

			stubCurrentUser();
			stubCurrentAccount(TEST_ACCOUNT);

			setProperties(this, {
				...COMMON_PROPS,
				flashMessages: this.owner.lookup('service:flashMessages'),
				store: this.owner.lookup('service:store'),
			});
			const selectedView = await this.store.findRecord('ticket-filter', '2');
			set(this, 'selectedView', selectedView);
		});

		test('Render list sidebar with ticket views', async function (assert) {
			await render( hbs`<UiComponents::CommonModule::ViewList
				@config={{this.moduleConfig}}
				@callback={{this.sidebarCallback}}
				@modelParams={{this.modelParams}}
				@selectedView={{this.selectedView}}
			/>`);

			assert.equal(
				document.querySelector('.view-selected').innerText,
				MOCK_DATA.selectedView
			);
			await helpers.toggleMenu();
			await waitFor(document.querySelector('.menu-trigger'), { timeout: 1000 });
			assert.ok(true);
		});

		test('Correct title is rendered', async function (assert) {
			await render(hbs`<UiComponents::CommonModule::ViewList
 				@config={{this.moduleConfig}}
 				@callback={{this.sidebarCallback}}
 				@modelParams={{this.modelParams}}
 				@selectedView={{this.selectedView}}
 				@title={{this.title}}
 			/>`);

			await helpers.toggleMenu();
			assert.equal(helpers.menuTitle.trim(), this.title);
		});

		test('Does not render search if search is disabled', async function (assert) {
			await render(hbs`<UiComponents::CommonModule::ViewList
 				@config={{this.moduleConfig}}
 				@callback={{this.sidebarCallback}}
 				@modelParams={{this.modelParams}}
 				@selectedView={{this.selectedView}}
 				@title={{this.title}}
 				@searchEnabled={{false}}
 			/>`);

			await helpers.toggleMenu();
			assert.notOk(helpers.isSearchPresent);
		});

		test('Does render search box if it is enabled', async function (assert) {
			await render(hbs`<UiComponents::CommonModule::ViewList
 				@config={{this.moduleConfig}}
 				@callback={{this.sidebarCallback}}
 				@modelParams={{this.modelParams}}
 				@selectedView={{this.selectedView}}
 				@title={{this.title}}
 				@searchEnabled={{true}}
 			/>`);

			await helpers.toggleMenu();
			assert.ok(helpers.isSearchPresent);
		});

		test('Show loading indicator when data is not loaded', async function (assert) {
			await render(hbs`<UiComponents::CommonModule::ViewList
 				@config={{this.moduleConfig}}
 				@callback={{this.sidebarCallback}}
 				@modelParams={{this.modelParams}}
 				@selectedView={{this.selectedView}}
 				@title={{this.title}}
 				@searchEnabled={{true}}
 				@dataLoaded={{false}}
 			/>`);

			await helpers.toggleMenu();
			assert.equal(helpers.viewsIndicatorText, this.intl.t('fs.common.loading_placeholder'));
		});

		test('Shows no view found when there is no views present', async function (assert) {
			await render(hbs`<UiComponents::CommonModule::ViewList
 				@config={{this.moduleConfig}}
 				@callback={{this.sidebarCallback}}
 				@modelParams={{this.modelParams}}
 				@selectedView={{this.selectedView}}
 				@title={{this.title}}
 				@dataLoaded={{true}}
 			/>`);

			await helpers.toggleMenu();
			assert.equal(
				helpers.viewsIndicatorText,
				this.intl.t('fs.common.module_views.no_views')
			);
		});

		test('Passed callback is called on reload view', async function (assert) {
			const callbackSpy = sinon.spy(() => {});
			setProperties(this, {
				...FILTER_PROPS,
				dataLoaded: false,
				sidebarCallback: callbackSpy,
			});

			await render(hbs`<UiComponents::CommonModule::ViewList
 				@config={{this.moduleConfig}}
 				@modelParams={{this.modelParams}}
 				@selectedView={{this.selectedView}}
 				@title={{this.title}}
 				@dataLoaded={{ this.dataLoaded }}
 				@callback={{ this.sidebarCallback }}
 				@filtersListLoaded={{this.filtersListLoaded}}
				@filtersListCallback={{this.filtersListCallback}}
 			/>`);

			assert.notOk(helpers.isUnstarredListPresent);
			this.set('dataLoaded', true);
			await helpers.toggleMenu();

			assert.ok(helpers.isUnstarredListPresent);
			assert.equal(
				helpers.unstarredListTitle,
				this.intl.t('fs.common.module_views.all_views')
			);
			assert.equal(helpers.activeItemText, this.selectedView.name);

			await helpers.clickSecondUnstarredView();
			assert.true(callbackSpy.calledOnce);
		});

		test('Can star filters and view them and unstar them', async function (assert) {
			setProperties(this, {
				...FILTER_PROPS,
				dataLoaded: false,
			});
			await render(hbs`<UiComponents::CommonModule::ViewList
 				@config={{this.moduleConfig}}
 				@modelParams={{this.modelParams}}
 				@selectedView={{this.selectedView}}
 				@title={{this.title}}
 				@dataLoaded={{ this.dataLoaded }}
 				@callback={{ this.sidebarCallback }}
 				@filtersListLoaded={{this.filtersListLoaded}}
				@filtersListCallback={{this.filtersListCallback}}
 			/>`);
			this.set('dataLoaded', true);
			await helpers.toggleMenu();

			assert.notOk(helpers.isStarredListTitlePresent);
			assert.notOk(helpers.isStarredListTitlePresent);

			// Star current item
			assert.ok(helpers.isUnstarredActiveItemBtnPresent);
			await helpers.clickUnstarredActiveItemStarBtn();

			assert.ok(helpers.isStarredListTitlePresent, 'Starred Title Exists');
			assert.equal(
				helpers.starredListTitle,
				this.intl.t('fs.common.module_views.starred_views')
			);
			assert.equal(helpers.starredActiveItemText, this.selectedView.name);

			await helpers.clickStarredActiveItemUnstarBtn();

			assert.notOk(helpers.isStarredListTitlePresent);
			assert.notOk(helpers.isStarredListPresent);
		});

		test('Staring a filter view reduces the unstarred count by 1', async function (assert) {
			setProperties(this, {
				...FILTER_PROPS,
				dataLoaded: false,
			});
			await render(hbs`<UiComponents::CommonModule::ViewList
 				@config={{this.moduleConfig}}
 				@modelParams={{this.modelParams}}
 				@selectedView={{this.selectedView}}
 				@title={{this.title}}
 				@dataLoaded={{ this.dataLoaded }}
 				@callback={{ this.sidebarCallback }}
 				@filtersListLoaded={{this.filtersListLoaded}}
				@filtersListCallback={{this.filtersListCallback}}
 			/>`);
			this.set('dataLoaded', true);
			await helpers.toggleMenu();

			const moduleViews = await this.store.peekAll(
				this.moduleConfig.moduleViewModel
			);
			const noOfViews = moduleViews.length;

			assert.equal(
				helpers.starredViewsCount + helpers.unstarredViewsCount,
				noOfViews
			);
			const prevUnstarredItemsTotal = helpers.unstarredViewsCount;
			// star a view
			await helpers.clickUnstarredActiveItemStarBtn();
			assert.equal(helpers.unstarredViewsCount + 1, prevUnstarredItemsTotal);
			assert.equal(
				helpers.starredViewsCount + helpers.unstarredViewsCount,
				noOfViews
			);
		});

		test('Search filters out items in view-list', async function (assert) {
			setProperties(this, {
				...FILTER_PROPS,
				dataLoaded: false,
			});
			await render(hbs`<UiComponents::CommonModule::ViewList
 				@config={{this.moduleConfig}}
 				@modelParams={{this.modelParams}}
 				@selectedView={{this.selectedView}}
 				@title={{this.title}}
 				@dataLoaded={{ this.dataLoaded }}
 				@callback={{ this.sidebarCallback }}
 				@filtersListLoaded={{this.filtersListLoaded}}
				@filtersListCallback={{this.filtersListCallback}}
 			/>`);
			this.set('dataLoaded', true);
			await helpers.toggleMenu();

			const moduleViews = await this.store.peekAll(
				this.moduleConfig.moduleViewModel
			);
			// the count of views and rendered list must be same
			const views = await moduleViews.map(view => view.name);

			this.set('searchTerm', '');
			await helpers.clickSearchInput();
			await fillIn('input', this.searchTerm);

			assert.equal(
				helpers.unstarredViewsCount + helpers.starredViewsCount,
				views.filter((view) => view.includes(this.searchTerm)).length
			);

			this.set('searchTerm', 'All');
			await helpers.clickSearchInput();
			await fillIn('input', this.searchTerm);

			assert.equal(
				helpers.unstarredViewsCount + helpers.starredViewsCount,
				views.filter((view) => view.includes(this.searchTerm)).length
			);

			this.set('searchTerm', '');
			await helpers.clickSearchInput();
			await fillIn('input', this.searchTerm);

			await helpers.clickUnstarredActiveItemStarBtn();

			// set search term to substring of the active item, check that this view is present on search
			this.set('searchTerm', helpers.activeItemText.slice(0, 3));
			await helpers.clickSearchInput();
			await fillIn('input', this.searchTerm);

			assert.ok(helpers.isStarredActiveItemPresent);

			// set search string to random string, this item should not be present
			this.set('searchTerm', helpers.activeItemText.slice(0, 3) + '01010');
			await helpers.clickSearchInput();
			await fillIn('input', this.searchTerm);

			assert.notOk(helpers.isStarredActiveItemPresent);
		});

		test('All filter views are rendered in view list', async function (assert) {
			setProperties(this, {
				...FILTER_PROPS,
				dataLoaded: false,
			});
			await render(hbs`<UiComponents::CommonModule::ViewList
 				@config={{this.moduleConfig}}
 				@modelParams={{this.modelParams}}
 				@selectedView={{this.selectedView}}
 				@title={{this.title}}
 				@dataLoaded={{ this.dataLoaded }}
 				@callback={{ this.sidebarCallback }}
 				@filtersListLoaded={{this.filtersListLoaded}}
				@filtersListCallback={{this.filtersListCallback}}
 			/>`);
			this.set('dataLoaded', true);
			await helpers.toggleMenu();

			const moduleViews = await this.store.peekAll(
				this.moduleConfig.moduleViewModel
			);
			const views = await moduleViews.content.map((view) => view.id);

			assert.equal(
				views.length,
				helpers.starredViewsCount + helpers.unstarredViewsCount
			);

			// eslint-disable-next-line no-unused-vars
			for (let item of [
				...helpers.unstarredViewFilters,
				...helpers.starredViewFilters,
			]) {
				assert.true(views.includes(item.id));
			}

			await helpers.clickUnstarredActiveItemStarBtn();

			// eslint-disable-next-line no-unused-vars
			for (let item of [
				...helpers.unstarredViewFilters,
				...helpers.starredViewFilters,
			]) {
				assert.true(views.includes(item.id));
			}

			assert.equal(
				views.length,
				helpers.starredViewsCount + helpers.unstarredViewsCount
			);
		});

		test('Test search input focus', async function (assert) {
			this.set('dataLoaded', false);
			await render(hbs`<UiComponents::CommonModule::ViewList
 				@config={{this.moduleConfig}}
 				@modelParams={{this.modelParams}}
 				@selectedView={{this.selectedView}}
 				@title={{this.title}}
 				@dataLoaded={{ this.dataLoaded }}
 				@callback={{ this.sidebarCallback }}
 			/>`);
			this.set('dataLoaded', true);

			await helpers.toggleMenu();
			assert.ok(helpers.isSearchInputFocused);
		});

		test('Appropriate flash messages are shown on api fail', async function (assert) {
			const genCallbackSpy = (path) => {
				if (!path) {
					throw new Error('Pass a i18n path');
				}
				return sinon.spy((message) => {
					assert.equal(message, this.intl.t(path));
				});
			};

			setProperties(this, {
				...FILTER_PROPS,
				dataLoaded: false,
			});
			await render(hbs`<UiComponents::CommonModule::ViewList
 				@config={{this.moduleConfig}}
 				@modelParams={{this.modelParams}}
 				@selectedView={{this.selectedView}}
 				@title={{this.title}}
 				@dataLoaded={{ this.dataLoaded }}
 				@callback={{ this.sidebarCallback }}
				@filtersListCallback={{ this.filtersListCallback }}
 			/>`);
			this.set('dataLoaded', true);
			await helpers.toggleMenu();

			this.server.put('api/_/ticket_filters/:id/star', () => {}, 500);
			const callbackSpy = genCallbackSpy('fs.errors.something_went_wrong');
			this.flashMessages.danger = callbackSpy;

			await helpers.clickUnstarredActiveItemStarBtn();
			assert.true(callbackSpy.calledOnce);

			this.server.put('api/_/ticket_filters/:id/star', {}, 404);
			const callbackSpy2 = genCallbackSpy('fs.errors.generic_error');
			this.flashMessages.danger = callbackSpy2;

			await helpers.clickUnstarredActiveItemStarBtn();
			assert.true(callbackSpy2.calledOnce);

			this.server.put('api/_/ticket_filters/:id/star', {}, 403);
			const callbackSpy3 = genCallbackSpy('fs.errors.generic_error');
			this.flashMessages.danger = callbackSpy3;

			await helpers.clickUnstarredActiveItemStarBtn();
			assert.true(callbackSpy3.calledOnce);
		});

		test('Renders the loaded filter views', async function (assert) {
			// views present in ember store, not fetched
			const peekedViews = await this.store.peekAll(
				this.moduleConfig.moduleViewModel
			);

			setProperties(this, {
				dataLoaded: false,
				filtersListLoaded: false,
			});
			await render(hbs`<UiComponents::CommonModule::ViewList
 				@config={{this.moduleConfig}}
 				@modelParams={{this.modelParams}}
 				@selectedView={{this.selectedView}}
 				@title={{this.title}}
 				@dataLoaded={{ this.dataLoaded }}
 				@callback={{ this.sidebarCallback }}
 				@filtersListLoaded={{this.filtersListLoaded}}
				@filtersListCallback={{ this.filtersListCallback }}
 			/>`);
			setProperties(this, {
				dataLoaded: true,
				filtersListLoaded: true,
			});

			await helpers.toggleMenu();
			assert.equal(
				peekedViews.length,
				helpers.starredViewsCount + helpers.unstarredViewsCount
			);
		});

		test('When starredviews are not enabled, does not render starred list', async function (assert) {
			await this.store.query(this.moduleConfig.moduleViewModel, {});

			setProperties(this, {
				dataLoaded: false,
				allowStarredViews: false,
			});
			await render(hbs`<UiComponents::CommonModule::ViewList
 				@config={{this.moduleConfig}}
 				@modelParams={{this.modelParams}}
 				@selectedView={{this.selectedView}}
 				@title={{this.title}}
 				@dataLoaded={{ this.dataLoaded }}
 				@callback={{ this.sidebarCallback }}
 				@filtersListLoaded={{this.filtersListLoaded}}
				@filtersListCallback={{ this.filtersListCallback }}
				@allowStarredViews={{ this.allowStarredViews }}
 			/>`);
			const peekedViews = await this.store.peekAll(
				this.moduleConfig.moduleViewModel
			);
			const toStarId = peekedViews.content[1].id.toString();
			await this.owner.lookup('service:current-user').setStarredViews(
				{
					[`starred_${this.moduleConfig.module}_filters`]: [toStarId],
				},
				this.moduleConfig.module
			);
			this.set('dataLoaded', true);

			await helpers.toggleMenu();
			assert.notOk(helpers.isUnstarBtnPresent);
			assert.notOk(helpers.isStarredListPresent);
			assert.notOk(helpers.isStarredListTitlePresent);
			// stared items are not present, thus the starred items are not rendered.
			assert.equal(helpers.unstarredViewsCount, peekedViews.length - 1);
			assert.equal(
				helpers.unstarredViewsCount + helpers.starredViewsCount,
				peekedViews.length - 1
			);
		});

		test('When starred views are enabled, render both starred and unstarred views', async function (assert) {
			await this.store.query(this.moduleConfig.moduleViewModel, {});
			setProperties(this, {
				dataLoaded: false,
				allowStarredViews: true,
			});
			await render(hbs`<UiComponents::CommonModule::ViewList
 				@config={{this.moduleConfig}}
 				@modelParams={{this.modelParams}}
 				@selectedView={{this.selectedView}}
 				@title={{this.title}}
 				@dataLoaded={{ this.dataLoaded }}
 				@callback={{ this.sidebarCallback }}
 				@filtersListLoaded={{this.filtersListLoaded}}
				@filtersListCallback={{ this.filtersListCallback }}
				@allowStarredViews={{ this.allowStarredViews }}
 			/>`);
			const peekedViews = await this.store.peekAll(
				this.moduleConfig.moduleViewModel
			);
			const toStarId = peekedViews.content[1].id.toString();
			await this.owner.lookup('service:current-user').setStarredViews(
				{
					[`starred_${this.moduleConfig.module}_filters`]: [toStarId],
				},
				this.moduleConfig.module
			);
			this.set('dataLoaded', true);

			await helpers.toggleMenu();
			assert.ok(helpers.isUnstarBtnPresent);
			assert.ok(helpers.isStarredListPresent);
			assert.ok(helpers.isStarredListTitlePresent);
			assert.equal(
				helpers.unstarredViewsCount + helpers.starredViewsCount,
				peekedViews.length
			);
		});
	}
);
