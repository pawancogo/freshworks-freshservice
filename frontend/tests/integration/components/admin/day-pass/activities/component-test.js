import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { ACTION_BADGE_MAP } from "freshservice/constants/day-pass";
import sinon from 'sinon';
import moment from 'moment';

module('Integration | Component | Admin | Day Pass | Activities', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser();
		stubCurrentAccount({
			isSuspended() {
				return false;
			},
			isActive() {
				return true;
			},
			subscription: {
				has_credit_card: true, 
				not_editable_plan: false
			}
		});
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
	});

	test('Should render day pass tabs', async function (assert) {
		await render(hbs`<Admin::DayPass::Tabs />`);
		assert
			.dom('[data-test-id="day-pass-tab"]')
			.isVisible('day pass tab is visible');
		assert
			.dom('[data-test-id="day-pass-tab"]')
			.hasClass('active', 'day pass tab is visible');
		assert
			.dom('[data-test-id="activities-tab"]')
			.isVisible('day pass tab is visible');
	});

	test('Should render activities table with data', async function (assert) {
		await render(hbs`<Admin::DayPass::Tabs />`);

		await click('[data-test-id="activities-tab"]');

		assert.dom('.activities-table table').exists('activities table exists');

		// Table has expected data
		const firstRowData = this.server.db.dayPassActivities[0];
		assert
			.dom(
				'.activities-table table tbody tr:nth-child(2) .cell_default_actor_name_item .actor-name'
			)
			.hasText(firstRowData.actor.name, 'table row name exists');
		assert
			.dom(
				'.activities-table table tbody tr:nth-child(2) .cell_default_actor_name_item .actor-email'
			)
			.hasText(firstRowData.actor.email, 'table row email exists');
		assert
			.dom(
				'.activities-table table tbody tr:nth-child(2) .cell_default_timestamp_item .tooltip-wrapper'
			)
			.hasText(firstRowData.created_at, 'table row date and time exist');
		assert
			.dom(
				'.activities-table table tbody tr:nth-child(2) .cell_default_action_item .ember-badge'
			)
			.hasText(
				this.intl.t(ACTION_BADGE_MAP[firstRowData.action].value),
				'table row action exists'
			);
		assert
			.dom(
				'.activities-table table tbody tr:nth-child(2) .cell_default_content_item .tooltip-wrapper'
			)
			.hasText(firstRowData.content, 'table row content exists');
	});

	test('Should render activities table empty state', async function (assert) {
		this.server.get('/api/_/admin/day-passes/activities', []);
		await render(hbs`<Admin::DayPass::Tabs />`);

		await click('[data-test-id="activities-tab"]');

		assert
			.dom('.activities-table table')
			.doesNotExist('activities table does not exist');

		// Empty state exists

		assert
			.dom('.activities-table .empty-states')
			.exists('empty state exists');
		assert
			.dom('.activities-table .empty-states .empty-message')
			.hasText(
				this.intl.t('fs.day_pass_management.empty_state_text'),
				'Empty state text is present'
			);
	});

	test('Export activities - api success', async function (assert) {
		this.server.get('/api/_/admin/day-passes/export-activities', {}, 200);
		let infoToastrSpy = spyFlashMessage('info');
		let EXPECTED_TOASTR_MSG = this.intl.t(
			'fs.day_pass_management.export_success_msg'
		);
		await render(hbs`<Admin::DayPass::Tabs />`);

		await click('[data-test-id="activities-tab"]');

		await click('[data-test-id="export-fields-btn"]');

		assert.ok(
			infoToastrSpy.calledWith(EXPECTED_TOASTR_MSG),
			'Expected success toastr is shown when api is successful'
		);
	});

	test('Export activities - api fail', async function (assert) {
		this.server.get('/api/_/admin/day-passes/export-activities', {}, 500);
		let failureToastrSpy = spyFlashMessage('danger');
		let EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
		await render(hbs`<Admin::DayPass::Tabs />`);

		await click('[data-test-id="activities-tab"]');

		await click('[data-test-id="export-fields-btn"]');

		assert.ok(
			failureToastrSpy.calledWith(EXPECTED_TOASTR_MSG),
			'Expected failure toastr is shown when api fails'
		);
	});

	test('Calendar filter test - selecting all dropdown values except custom date', async function (assert) {
		const activitiesMockSpy = sinon.spy();
		let endTime = '';
		let queryParams = {};
		this.server.get('/api/_/admin/day-passes/activities', (schema, request) => {
			endTime = request.queryParams.end_time;
			return activitiesMockSpy(request.queryParams);
		});

		await render(hbs`<Admin::DayPass::Tabs />`);

		await click('[data-test-id="activities-tab"]');

		// Selecting All time
		await click(
			'[data-test-field-name="activitiesDateRangeSelect"] .ember-power-select-trigger'
		);
		await click(
			'[data-test-field-name="activitiesDateRangeSelect"] .ember-power-select-options li:first-child'
		);

		queryParams = {};
		assert.ok(
			activitiesMockSpy.calledWith(queryParams),
			'API is triggered when date filter is changed to all time'
		);

		// Selecting today
		await click(
			'[data-test-field-name="activitiesDateRangeSelect"] .ember-power-select-trigger'
		);
		await click(
			'[data-test-field-name="activitiesDateRangeSelect"] .ember-power-select-options li:nth-child(2)'
		);

		queryParams = {
			start_time: `${moment().startOf('day').unix()}`,
			end_time: `${endTime}`,
		};
		assert.ok(
			activitiesMockSpy.calledWith(queryParams),
			'API is triggered when date filter is changed to today'
		);

		// Selecting yesterday
		await click(
			'[data-test-field-name="activitiesDateRangeSelect"] .ember-power-select-trigger'
		);
		await click(
			'[data-test-field-name="activitiesDateRangeSelect"] .ember-power-select-options li:nth-child(3)'
		);

		queryParams = {
			start_time: `${moment().subtract(1, 'day').startOf('day').unix()}`,
			end_time: `${endTime}`,
		};
		assert.ok(
			activitiesMockSpy.calledWith(queryParams),
			'API is triggered when date filter is changed to yesterday'
		);

		// Selecting last 7 days
		await click(
			'[data-test-field-name="activitiesDateRangeSelect"] .ember-power-select-trigger'
		);
		await click(
			'[data-test-field-name="activitiesDateRangeSelect"] .ember-power-select-options li:nth-child(4)'
		);

		queryParams = {
			start_time: `${moment().subtract(6, 'day').startOf('day').unix()}`,
			end_time: `${endTime}`,
		};
		assert.ok(
			activitiesMockSpy.calledWith(queryParams),
			'API is triggered when date filter is changed to last 7 days'
		);

		// Selecting last 30 days
		await click(
			'[data-test-field-name="activitiesDateRangeSelect"] .ember-power-select-trigger'
		);
		await click(
			'[data-test-field-name="activitiesDateRangeSelect"] .ember-power-select-options li:nth-child(5)'
		);

		queryParams = {
			start_time: `${moment().subtract(29, 'day').startOf('day').unix()}`,
			end_time: `${endTime}`,
		};
		assert.ok(
			activitiesMockSpy.calledWith(queryParams),
			'API is triggered when date filter is changed to last 30 days'
		);

		// Selecting last 90 days
		await click(
			'[data-test-field-name="activitiesDateRangeSelect"] .ember-power-select-trigger'
		);
		await click(
			'[data-test-field-name="activitiesDateRangeSelect"] .ember-power-select-options li:nth-child(6)'
		);

		queryParams = {
			start_time: `${moment().subtract(89, 'day').startOf('day').unix()}`,
			end_time: `${endTime}`,
		};
		assert.ok(
			activitiesMockSpy.calledWith(queryParams),
			'API is triggered when date filter is changed to last 90 days'
		);
	});

	skip('Calendar filter test - selecting custom date', async function (assert) {
		const activitiesMockSpy = sinon.spy();
		let endTime = '';
		let queryParams = {};
		this.server.get('/api/_/admin/day-passes/activities', (schema, request) => {
			endTime = request.queryParams.end_time;
			return activitiesMockSpy(request.queryParams);
		});

		await render(hbs`<Admin::DayPass::Tabs />`);

		await click('[data-test-id="activities-tab"]');

		await click(
			'[data-test-field-name="activitiesDateRangeSelect"] .ember-power-select-trigger'
		);

		// Selecting today
		await click(
			'[data-test-field-name="activitiesDateRangeSelect"] .ember-power-select-options li:nth-child(7)'
		);

		await click(
			'[data-test-field-name="activitiesCustomDate"] .ember-basic-dropdown-trigger'
		);

		const yesterdayDate = moment().subtract(1, 'day').format('YYYY-MM-DD');

		await click(
			`[data-test-field-name="activitiesCustomDate"] [data-date="${yesterdayDate}"]`
		);

		queryParams = {
			start_time: `${moment().subtract(1, 'day').startOf('day').unix()}`,
			end_time: `${endTime}`,
		};
		assert.ok(
			activitiesMockSpy.calledWith(queryParams),
			'API is triggered when date filter is changed to today'
		);
	});

	test('Activities Pagination - next button', async function (assert) {
		const activitiesMockSpy = sinon.spy();
		await render(hbs`<Admin::DayPass::Tabs />`);

		await click('[data-test-id="activities-tab"]');
		const ACTIVITIES_MOCK_DATA = this.server.db.dayPassActivities;
		this.server.get('/api/_/admin/day-passes/activities', (schema, request) => {
			activitiesMockSpy(request.queryParams);
			return ACTIVITIES_MOCK_DATA;
		});
		await click('.activities-filters .ember-pagination .btn-next');

		const queryParams = {
			start_token: ACTIVITIES_MOCK_DATA[ACTIVITIES_MOCK_DATA.length - 1].start_token
		};
		assert.ok(
			activitiesMockSpy.calledWith(queryParams),
			'API is triggered when pagination next button is clicked'
		);
	});

	test('Activities Pagination - previous button', async function (assert) {
		const activitiesMockSpy = sinon.spy();

		await render(hbs`<Admin::DayPass::Tabs />`);

		await click('[data-test-id="activities-tab"]');

		await click('.activities-filters .ember-pagination .btn-next');

		this.server.get('/api/_/admin/day-passes/activities', (schema, request) => {
			activitiesMockSpy(request.queryParams);
		});

		// previous button click
		await click('.activities-filters .ember-pagination .btn-prev');

		assert.ok(
			activitiesMockSpy.calledOnce,
			'API is triggered when pagination previous button is clicked'
		);
	});

	test('Activities Pagination - page dropdown', async function (assert) {
		const activitiesMockSpy = sinon.spy();

		await render(hbs`<Admin::DayPass::Tabs />`);

		await click('[data-test-id="activities-tab"]');

		// Click next 2 times to load 3 pages total
		await click('.activities-filters .ember-pagination .btn-next');
		await click('.activities-filters .ember-pagination .btn-next');

		this.server.get('/api/_/admin/day-passes/activities', (schema, request) => {
			activitiesMockSpy(request.queryParams);
		});

		await click('.page-select-trigger');

		const totalPages = document.querySelectorAll(
			'.page-dropdown .ember-basic-dropdown-content .basic-dropdown-item'
		);
		assert.equal(
			totalPages.length,
			4,
			'Total 4 pages are present in pagination dropdown'
		);

		await click(
			'.page-dropdown .ember-basic-dropdown-content .basic-dropdown-item:first-child'
		);

		assert.ok(
			activitiesMockSpy.calledOnce,
			'API is triggered when pagination previous button is clicked'
		);
	});
});
