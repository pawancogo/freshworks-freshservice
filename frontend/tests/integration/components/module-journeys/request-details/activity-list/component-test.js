import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import REQUEST_DETAILS_PAGE from 'freshservice/tests/pages/components/module-journey/details';
import ActivityDetails from 'freshservice/tests/pages/components/module-journey/activity-details/activity-details';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { JOURNEY_ENTITY_STATUS_MAP, JOURNEY_REQUEST_PRIVILEGES } from 'freshservice/constants/module-journeys';
import { FEATURE_DOWNGRADE_CODE } from 'freshservice/constants/app-constants';
import { stubRouter } from 'freshservice/tests/lib/stub-router';

module('Integration | Component | module-journeys-details-show/activity-list/component', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function (assert) {
		this.store = this.owner.lookup('service:store');
		stubCurrentUser({ privileges: ['edit_journey_requests'] });
		stubRouter();

		this.journeyRequestId = 1;
		this.selectedPhase = this.server.create('journey-request-phase', {
			"displayId": 101,
			"title": 'Phase 1',
			"status": 'SKIPPED',
		});
		let user = this.server.create('user');
		const journeyRequest = this.server.create('journey-request', {
      title: 'Journey Request 1',
      displayId: 1,
      humanDisplayId: '#JNY-101',
      status: 'IN_PROGRESS',
      requester: user,
      requestedFor: user,
      owner: user
    });
		this.journeyRequest = await this.store.findRecord('journey-request', journeyRequest.id);

		const ACTIVITY_TYPES = ["EMAIL", "FORM", "TASK", "SERVICE_REQUEST"];
		ACTIVITY_TYPES.forEach((type, index) => {
			this.server.create('journey-request-activity', {
				"displayId": 101 + index,
				"type": type,
				"journeyRequestPhase": this.selectedPhase,
				"title": "Welcome email",
				"status": "COMPLETED",
				"due_date": "2025-10-19T17:36:26.015000Z",
				"created_at": "2024-11-09T17:36:26.015000Z",
				"updated_at": "2024-11-10T17:36:26.015000Z",
				"typeIconLabelInfo": {
					iconName: 'mail-blue',
					label: this.intl.t(`fs.journeys.journey_requests.activity_type.email`)
				},
				"stateStyleInfo": {
					style: 'ember-badge-danger',
					label: this.intl.t(`fs.journeys.journey_requests.activity_state.overdue`)
				}
			})
		});

		this.setSelectedPhase = (phase) => {
			assert.equal(phase, 'all', 'Selected phase is set to all');
		};
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleJourneys::RequestDetails::ActivityList
				@isSidebarOpen    = {{@isSidebarOpen}}
				@selectedPhase    = {{this.selectedPhase}}
				@setSelectedPhase = {{this.setSelectedPhase}}
				@journeyRequestId = {{this.journeyRequestId}}
				@journeyRequest   = {{this.journeyRequest}}
		/>`);
	}

	test('Renders the journey phase related activities', async function (assert) {
		assert.expect(5);

		await renderComponent();

		assert.ok(REQUEST_DETAILS_PAGE.selectedPhaseTitle.isRendered, 'Selected phase title is rendered');
		assert.equal(REQUEST_DETAILS_PAGE.selectedPhaseTitle.text, this.selectedPhase.title, 'Selected phase title text matches');
		// assert.ok(REQUEST_DETAILS_PAGE.bulkActions.isRendered, 'Bulk actions dropdown is rendered');
		assert.ok(REQUEST_DETAILS_PAGE.activityTable.isRendered, 'Activity table is rendered');
		assert.dom('[data-test-id="activity-table"] [data-test-id="activity-header"] .activity-cell').exists({ count: REQUEST_DETAILS_PAGE.activityTable.headers.columnCount }, 'Activity table columns are rendered');
		assert.dom('[data-test-id="activity-table"] .activity-row').exists({ count: REQUEST_DETAILS_PAGE.activityTable.rows.length }, 'Activity rows are rendered');

	});

	test('it should show error toaster if activities api throw error due to feature downgrade', async function (assert) {
		this.router = this.owner.lookup('service:router');
		this.server.isDowngrade = true;

		await renderComponent();
		assert.ok(this.router.transitionTo.calledOnce);
		this.server.isDowngrade = false;
	});
		
	// Test case for checking the pagination controls
	test('Pagination controls are rendered', async function (assert) {
		assert.expect(8);

		await renderComponent();

		assert.ok(REQUEST_DETAILS_PAGE.paginationControls.isRendered, 'Pagination controls are rendered');
		assert.ok(REQUEST_DETAILS_PAGE.paginationControls.previousPageRendered, 'Previous page button is rendered');
		assert.ok(REQUEST_DETAILS_PAGE.paginationControls.nextPageRendered, 'Next page button is rendered');
		assert.ok(REQUEST_DETAILS_PAGE.paginationControls.perPagePagination, 'Per page pagination is rendered');
		await REQUEST_DETAILS_PAGE.paginationControls.openPerPagePagination();
		assert.ok(REQUEST_DETAILS_PAGE.paginationControls.perPageOptions.isRendered, 'Per page options are rendered');
		// Traverse to the next page
		await click('[data-test-id="pageNavNext"]');
		assert.dom('[data-test-id="pageNavNext"]').doesNotHaveClass('disabled');
		assert.dom('[data-test-id="pageNavPrev"]').doesNotHaveClass('disabled');

		// Update the per page count
		await click('[data-test-id="per-page-trigger"]');
		await click('[data-test-id="update-per-page"] ul li:nth-child(2) .basic-dropdown-item');
		assert.dom('[data-test-id="per-page-trigger"]').hasText(this.intl.t('fs.common.showing_per_page', { count: 20 }));
	});

	// Test case for changing the page
	test('Changes the page when pagination controls are clicked', async function (assert) {
		assert.expect(2);

		await renderComponent();

		await REQUEST_DETAILS_PAGE.paginationControls.nextPage;
		assert.ok(REQUEST_DETAILS_PAGE.activityTable.isRendered, 'Activity table is rendered after clicking next page');
		assert.ok(REQUEST_DETAILS_PAGE.paginationControls.previousPageDisabled, 'Previous page button is disabled');
	});

	test('It opens the activity details side modal and is able to skip activity', async function (assert) {
		assert.expect(3);
		this.journeyRequestService = this.owner.lookup('service:journey-request');
		this.journeyRequestService.initializePrivileges([JOURNEY_REQUEST_PRIVILEGES.EDIT]);
		this.server.editPrivilege = true;
		this.server.canSkipActivity = true;
		const successFlashSpy = spyFlashMessage('success');
		const activityTitle = 'Activity which is to be skipped';
		this.server.create('journey-request-activity', 'withPlainTaskData', {
			type: 'TASK',
			title: activityTitle,
			status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
			is_mandatory: false
		})
		await renderComponent();

		const activityIndex = REQUEST_DETAILS_PAGE.activityTable.rows.toArray().findIndex(activity => activity.activityCells.objectAt(1).activityCellText === activityTitle);

		await REQUEST_DETAILS_PAGE.activityTable.rows.objectAt(activityIndex).activityCells.objectAt(1).clickActivityTitle();

		assert.ok(ActivityDetails.isActivityModalVisible, "Activity details modal is visible as expected");

		await ActivityDetails.clickActivityActionsBtn();
		await ActivityDetails.clickSkipActivityMenuItem();

		assert.ok(successFlashSpy.calledOnce, 'Activity skip success toaster message is displayed');
		assert.notOk(ActivityDetails.isActivityModalVisible, "Activity details modal is hidden after skipping activity");
	});

	test('Shows loading shimmer when the journey request is in initiated state and the phases list is not fetched', async function (assert) {
		assert.expect(1);
		this.journeyRequest.status = 'INITIATED';
		this.server.get('/api/_/journeys/requests/:id/phases/:phaseId/activities', { "journey_request_activities": []});
		await renderComponent();
		assert.dom('.initiated-state-container').exists('The initiated state container is shown');
	});

	test('Activity filter is shown and applied', async function (assert) {
		assert.expect(2);
		await renderComponent();
		await click('#view-query-form-trigger');

		await click('[data-test-field-name="type"] .ember-power-select-trigger');
		await click('[data-test-field-name="type"] .ember-power-select-options .ember-power-select-option:first-child');
		await click('[data-test-id="view-query-form-submit"]');
		assert.dom('#view-query-form-trigger').hasClass('filter-active');
		await click('#view-query-form-trigger');
		await click('#view-query-form-reset');
		assert.dom('#view-query-form-trigger').doesNotHaveClass('filter-active');
	});

	test('Filter is applied and no activities are found', async function (assert) {
		assert.expect(7);
		this.journeyRequest.status = 'IN_PROGRESS';
		this.server.post('/api/_/journeys/requests/1/activities/list', { "journey_request_activities": []});
		await renderComponent();
		await click('#view-query-form-trigger');
		await click('[data-test-field-name="type"] .ember-power-select-trigger');
		await click('[data-test-field-name="type"] .ember-power-select-options .ember-power-select-option:first-child');
		await click('[data-test-id="view-query-form-submit"]');
		assert.dom('[data-test-id="no-activities-img"]').exists('No activities image is rendered');
		const rootKey = 'fs.journeys.journey_requests.filters';	
		assert.dom('[data-test-id="no-activities-text-line1"]').hasText(this.intl.t(`${rootKey}.no_filtered_entity_line1`));
		assert.dom('[data-test-id="no-activities-text-line2"]').hasText(`${this.intl.t(`${rootKey}.no_filtered_entity_line2`)}${this.intl.t(`${rootKey}.no_filtered_entity_line3`)} ${this.intl.t('fs.journeys.journey_requests.across_all_phases')}`);
		assert.dom('[data-test-id="across-all-phases-link"]').hasText(this.intl.t('fs.journeys.journey_requests.across_all_phases'));
		await click('[data-test-id="across-all-phases-link"]');
		assert.dom('[data-test-id="reset-filter-link"]').hasText(this.intl.t('fs.journeys.journey_requests.filters.reset_filter'));
		await click('[data-test-id="reset-filter-link"]');
		assert.dom('.no-activities-container').doesNotExist('No activities container is not rendered when filter is reset');
	});

	test('[RTS] it should show error toaster if activities api throw error due to feature downgrade', async function (assert) {

		let dangerToastrSpy = spyFlashMessage("danger");
		this.router = this.owner.lookup('service:router');
		this.requestRtsInstance = this.owner.lookup('service:sockets.journey-request-details-rts');
		this.server.get('/api/_/journeys/requests/:reqId/activities/:id', { code: FEATURE_DOWNGRADE_CODE }, 403);
		await renderComponent();

		this.requestRtsInstance.activityUpdates = [{
			fromStatus: 'IN_PROGRESS',
			toStatus: 'COMPLETED',
			isDifferentActor: true,
			actor: {
				id: 1,
				name: 'John Doe'
			},
			model_properties: {
				display_id: 101
			},
		}];
		this.requestRtsInstance.reloadSpecificActivities = true;

		assert.ok(dangerToastrSpy.calledOnce);
		this.server.isPlanDowngrade = false;
	});
});
