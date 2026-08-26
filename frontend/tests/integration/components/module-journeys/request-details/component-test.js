import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render, click, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import RequestDetails from 'freshservice/tests/pages/components/module-journey/details';
import JourneyDetails from 'freshservice/tests/pages/components/module-journey/journey-details';
import JOURNEYS from "freshservice/mirage/fixtures/journeys";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox, getSinonContext } from "freshservice/tests/lib/sinon-context";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
}

module('Integration | Component | module-journeys-details-show/component', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
	setupMirage(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(async function () {
    stubCurrentAccount({
			...TEST_ACCOUNT,
			workspaceOrderedIds: [9, 11, 8, 30, 12, 23]
		});
    this.journeyRequestService = this.owner.lookup('service:journey-request');
    this.store = this.owner.lookup('service:store');
    this.intl = this.owner.lookup('service:intl');
    this.router = this.owner.lookup('service:router');
    this.sinon = getSinonContext();
    let journeyType = this.server.create('journey-type', {
      journey_type_id: 1,
      journey_type_name: "Employee Onboarding"
    });
    await this.store.findAll('workspace');

    this.journeyType = await this.store.findRecord('journey-type', journeyType.id);

    let user = this.server.create('user');
    const journeyRequest = this.server.create('journey-request', {
      title: "L3 designer onboarding journey for Nick Hilton",
      displayId: 1,
      humanDisplayId: '#JNY-101',
      status: 'IN_PROGRESS',
      requester: user,
      requestedFor: user,
      owner: user,
      workspace_id: 8
    });
    this.journeyRequest = await this.store.findRecord('journey-request', journeyRequest.displayId);
    this.journeyRequestId = this.journeyRequest.displayId;
    this.journeyRequest.set('journeyType', this.journeyType);
    this.journeyRequest.set('workspaceId', 8);  

    this.selectedPhase = this.server.create('journey-request-phase', {
			"displayId": 101,
			"title": 'Phase 1',
			"status": 'SKIPPED',
		});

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

    this.requestRtsInstance = this.owner.lookup('service:sockets.journey-request-details-rts');
    this.sinon.stub(this.router, 'transitionTo');
  });

  hooks.afterEach(function () {
    this.server.allPrivileges = false;
    this.server.editPrivilege = false;
    this.server.deletePrivilege = false;
    this.server.cancelPrivilege = false;
  }); 

  async function renderComponent() {
		await render(hbs`
			<ModuleJourneys::RequestDetails @journeyRequestId={{this.journeyRequestId}} />`);
	}

  test('Renders the journey request details page', async function (assert) {
    assert.expect(7);

    await renderComponent();
    
    assert.equal(RequestDetails.subjectText, 'L3 designer onboarding journey for Nick Hilton', 'The journey request title is shown');
    assert.equal(RequestDetails.journeyTabs.length, 3, 'The journey details tabs are shown'); 
    // assert.dom('[data-test-id="journey-actions"] [data-test-id="journey-request-actions-trigger"]').exists('The journey actions dropdown trigger is shown');
    assert.ok(RequestDetails.toggleSidebarBtn.isVisible, 'The toggle sidebar button is shown');
    assert.ok(RequestDetails.firstTab.isActive, 'The first tab is active by default');
    assert.ok(RequestDetails.phaseList.isVisible, 'The phase list is shown for the journey request');
    assert.ok(RequestDetails.activityList.isVisible, 'The activity list is shown for the journey request');
    assert.notOk(RequestDetails.journeyInfoSidebar.isVisible, 'The journey info sidebar is not shown');
  });

  // TODO: Commenting it for M3 prestaging merge as it involves edit initiator form data which is done in M4
  skip('it should not reset the initiator form data on moving to different tab and coming back to journey details tab', async function (assert) {
    this.server.loadFixtures('journeys');
    this.store = this.owner.lookup('service:store');
    this.store.pushPayload({ 'journeys': JOURNEYS });
    await renderComponent();

    await RequestDetails.clickJourneyDetailsTab();
    const textFieldValue = 'Updated single line text field';
    await JourneyDetails.fillTextField(textFieldValue);

    await RequestDetails.clickJourneyProgressTab();
    await RequestDetails.clickJourneyDetailsTab();
    assert.equal(JourneyDetails.textFieldValue, textFieldValue, 'Text field value is same after leaving form data unsaved');
  });

  // Show show the move journey request option if edit privilege is present
  test('Show move journey request option if edit privilege is present', async function (assert) {
    this.server.allPrivileges = true;
    await renderComponent();
    await click('[data-test-id="journey-request-actions-trigger"]');
    assert.dom('[data-test-id="move-journey-btn"]').hasText(this.intl.t('fs.journeys.journey_requests.move_journey'));
    await click('[data-test-id="move-journey-btn"]');
    assert.dom('.move-journey-request-modal').isVisible('The move journey request modal is shown');
  });

  // Move journey request option is not shown when edit privilege is not present
  test('Edit actions is not shown when edit privilege is not present', async function (assert) {
    this.server.editPrivilege = false;
    await renderComponent();
    assert.dom('[data-test-id="journey-request-actions-trigger"]').doesNotExist('The move journey request button is not shown');
  });

  test('Request load failure scenarios - 500 error', async function (assert) {
    assert.expect(1);
    const errorFlash = spyFlashMessage('danger');

    this.server.get('/api/_/journeys/requests/:id', { errors: [{
      status: '500'
    }] }, 500);

    await renderComponent();
    assert.ok(errorFlash.calledOnceWithExactly(this.intl.t('fs.errors.something_went_wrong')), 'The error message is shown');
  });

  test('Request load failure scenarios - 403 error', async function (assert) {
    assert.expect(2);
    const errorFlash = spyFlashMessage('danger');
    this.server.get('/api/_/journeys/requests/:id', { message: 'You are not authorized to access this resource', error_type: 'ACCESS_DENIED' }, 403);

    await renderComponent();
    assert.ok(errorFlash.calledOnceWithExactly('You are not authorized to access this resource'), 'The error message is shown');
    assert.ok(this.router.transitionTo.calledOnce);
  });

  test('RTS connection is initialized and destroyed properly', async function (assert) {
    assert.expect(1);
    this.sinon.spy(this.requestRtsInstance, 'initializeRTSConnection');
    this.sinon.spy(this.requestRtsInstance, 'closeRTSConnection');

    await renderComponent();
    assert.ok(this.requestRtsInstance.initializeRTSConnection.calledOnceWith(this.journeyRequestId), 'RTS connection is initialized');

    await render(hbs``);
  });

  test('Handles feature downgrade during journey request cancellation', async function (assert) {
    assert.expect(1);
    this.server.allPrivileges = true;
    this.server.isDowngrade = true;
    const errorFlash = spyFlashMessage('danger');
    await renderComponent();
    await click('[data-test-id="journey-request-actions-trigger"]');
    await click('[data-test-id="cancel-journey-btn"]');

    await click('[data-test-id="modal-submit"]');
    assert.ok(errorFlash.calledWith(this.intl.t('fs.errors.require_feature', { feature: this.intl.t('fs.modules.journeys') })), 'should show flash message');
    this.server.isDowngrade = false;
  });

  test('Cancel journey request functionality', async function (assert) {
    assert.expect(3);
    this.server.allPrivileges = true;
    const successFlash = spyFlashMessage('info');

    await renderComponent();
    await click('[data-test-id="journey-request-actions-trigger"]');

    await click('[data-test-id="cancel-journey-btn"]');
    assert.dom('.confirmation-modal').isVisible('Confirmation modal is shown');

    await click('[data-test-id="modal-submit"]');
    assert.ok(successFlash.calledOnceWithExactly(this.intl.t('fs.journeys.journey_requests.cancellation_in_progress_msg')), 'Success message is shown');
    assert.equal(this.journeyRequest.status, 'CANCELLATION_IN_PROGRESS', 'Journey status is updated');
  });

  test('Handles feature downgrade during journey request deletion', async function (assert) {
    assert.expect(1);
    this.server.allPrivileges = true;
    this.server.isDowngrade = true;
    const errorFlash = spyFlashMessage('danger');
    await renderComponent();
    await click('[data-test-id="journey-request-actions-trigger"]');
    await click('[data-test-id="delete-journey-btn"]');

    await click('[data-test-id="modal-submit"]');
    assert.ok(errorFlash.calledWith(this.intl.t('fs.errors.require_feature', { feature: this.intl.t('fs.modules.journeys') })), 'should show flash message');
    this.server.isDowngrade = false;
  });

  test('Delete journey request functionality', async function (assert) {
    assert.expect(3);
    this.server.allPrivileges = true;
    const successFlash = spyFlashMessage('success');

    await renderComponent();

    await click('[data-test-id="journey-request-actions-trigger"]');
    await click('[data-test-id="delete-journey-btn"]');
    assert.dom('.confirmation-modal').isVisible('Confirmation modal is shown');

    await click('[data-test-id="modal-submit"]');
    assert.ok(successFlash.calledOnceWithExactly(this.intl.t('fs.journeys.journey_requests.delete_in_progress_msg')), 'Success message is shown');
    assert.ok(this.router.transitionTo.calledWith('journeys.requests.view.index'), 'Redirected to journey list page');
  });

  test('RTS status silent update handling', async function (assert) {
    assert.expect(2);
    
    await renderComponent();
    // Simulate RTS status update
    this.requestRtsInstance.requestStatusUpdates = [{
      toStatus: 'COMPLETED',
      isDifferentActor: false
    }];
    this.requestRtsInstance.isPillVisible = true;
    await settled();
    assert.dom('[data-test-id="custom-title-badge"]').hasText(this.intl.t('fs.journeys.journey_requests.entity_states.completed'), 'Status badge is updated');
    assert.notOk(this.requestRtsInstance.isPillVisible, 'Status update pill is dismissed for same actor');
  });

  test('RTS status update via different actor', async function (assert) {
    assert.expect(1);
    
    await renderComponent();
    // Simulate RTS status update
    this.requestRtsInstance.requestStatusUpdates = [{
      toStatus: 'COMPLETED',
      isDifferentActor: true
    }];
    this.requestRtsInstance.isPillVisible = true;
    await click('[data-test-id="refresh-notification"]');
    assert.notOk(this.requestRtsInstance.isPillVisible, 'Status update pill is dismissed for same actor');
  });

  test('Sidebar toggle functionality', async function (assert) {
    assert.expect(2);
    this.journeyRequest.set('workspaceId', 8);
    await renderComponent();
    // this.journeyRequest.set('workspaceId', 8);
    assert.notOk(RequestDetails.journeyInfoSidebar.isVisible, 'Sidebar is initially hidden');
    await click('[data-test-id="btn-toggle-info"]');
    assert.ok(RequestDetails.journeyInfoSidebar.isVisible, 'Sidebar is visible after toggle');
  });
});
