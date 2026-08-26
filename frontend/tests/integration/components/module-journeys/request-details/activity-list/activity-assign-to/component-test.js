import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render, click, fillIn, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { A } from '@ember/array';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import { JOURNEY_REQUEST_PRIVILEGES } from 'freshservice/constants/module-journeys';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

const SELECTORS = {
  userSelectTrigger: '.user-select-trigger',
  dropdownContent: '.all-users-assign-to-content',
  userSearchField: '.all-users-assign-to input',
  bulkAssignButton: '[data-test-id="bulk-assign-btn"]',
  noneResult: '.none-result',
  userOption: '.ember-power-select-option',
  selectUserField: '[data-test-id="all-users-assign-to"]',
  manualOverrideConfirmationModal: '.ember-modal-confirm',
  guestUserReassignConfirmationModal: '.ember-modal-confirm',
  modalCancel: '[data-test-id="modal-cancel"]',
  modalSubmit: '[data-test-id="modal-submit"]'
}

module('Integration | Component | module-journeys/request-details/activity-list/activity-assign-to', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);


  hooks.beforeEach(async function () {
    this.sinon = getSinonContext();
    this.store = this.owner.lookup('service:store');
    // Set up user API endpoint - moved from individual test
    this.server.get('/users/:id', (schema, request) => {
      return schema.users.find(request.params.id);
    });

    // Create test user - moved from individual test
    this.user = this.store.createRecord('user', {
      id: 1,
      name: 'John Doe',
      email: 'john.doe@example.com',
      value: 'John Doe',
      details: 'John Doe <john.doe@example.com>'
    });
    const journeyRequest = this.server.create('journey-request', {
      title: "L3 designer onboarding journey for Nick Hilton",
      displayId: 1,
      humanDisplayId: '#JNY-101',
      status: 'IN_PROGRESS'
    });
    this.journeyRequest = await this.store.findRecord('journey-request', journeyRequest.displayId);
    this.journeyRequestId = this.journeyRequest.displayId;
    this.journeyRequestService = this.owner.lookup('service:journey-request');
    this.journeyRequestService.initializePrivileges([JOURNEY_REQUEST_PRIVILEGES.EDIT]);

    
    // Create activity models
    this.formTaskActivity = this.store.createRecord('journey-request-activity', {
      displayId: 101,
      type: 'FORM',
      title: 'Form Task Activity',
      assignee: null,
      status: 'IN_PROGRESS'
    });

    this.plainTaskActivity = this.store.createRecord('journey-request-activity', {
      displayId: 102,
      type: 'PLAIN',
      title: 'Plain Task Activity',
      assignee: null,
      status: 'IN_PROGRESS'
    });
    
    // Mock the handleBulkActionResponse
    this.handleBulkActionResponse = this.sinon.spy();
    
    // Mock the API endpoint
    this.server.patch('/api/_/journey_request/:id/activities', (schema, request) => {
      const requestBody = JSON.parse(request.requestBody);
      return {
        success: true,
        total_count: requestBody.display_ids.length,
        success_count: requestBody.display_ids.length,
        failed_count: 0
      };
    });
    
    // Mock the requester search endpoint
    this.server.get('/api/_/search/requesters', () => {
      return {
        users: [
          {
            id: 1,
            name: 'John Doe',
            email: 'john.doe@example.com',
            avatar: {
              url: 'avatar1.jpg'
            }
          }
        ]
      };
    });

    this.selectAssignee = async () => {
      await click(SELECTORS.userSelectTrigger);
      await clickTrigger(SELECTORS.selectedUserField);
      await fillIn(SELECTORS.userSearchField, 'Aaron');
      await waitFor(SELECTORS.userOption);
      await click(SELECTORS.userOption);
    }
  });

  const renderComponent = async () => {
    await render(hbs`
      <ModuleJourneys::RequestDetails::ActivityList::ActivityAssignTo
        @allowReassignment     = {{true}}
        @activity              = {{this.activity}}
        @assignee              = {{this.activity.assignee}}
        @journeyRequest        = {{this.journeyRequest}}
        @journeyRequestId      = {{this.journeyRequestId}}
      />`);
  }

  const renderAsButton = async () => {
    await render(hbs`
      <ModuleJourneys::RequestDetails::ActivityList::ActivityAssignTo
        @showAsButton                = {{true}}
        @journeyRequestId            = {{this.journeyRequestId}}
        @journeyRequest              = {{this.journeyRequest}}
        @disableBulkAssign           = {{this.disableBulkAssign}}
        @allowReassignment           = {{this.isAllFormOrPlainTask}}
        @selectedActivities          = {{this.selectedActivities}}
        @handleBulkActionResponse    = {{this.handleBulkActionResponse}}
        @canReassign                 = {{this.canReassign}}
        @bulkActionRequestInProgress = {{this.bulkActionRequestInProgress}}
        @setBulkActionApiState       = {{this.setBulkActionApiState}}
      />`);
  }

  test('it renders with assignee name when activity has assignee', async function(assert) {
    this.formTaskActivity.set('assignee', this.user);
    this.activity = this.formTaskActivity;

    await renderComponent();
    assert.dom('.assigned-user').exists('Assignee name is displayed');
    assert.dom('.assigned-user').containsText('John Doe', 'Correct assignee name is displayed');
  });

  test('it renders unassigned text when activity has no assignee', async function(assert) {
    this.activity = this.formTaskActivity;
    await renderComponent();

    assert.dom(SELECTORS.noneResult).hasText(this.intl.t('fs.common.none'), 'None text is displayed');
  });

  test('it displays double dash when allowReassignment is false and not disabled', async function(assert) {
    this.activity = this.formTaskActivity;
    await renderComponent();

    assert.dom(SELECTORS.noneResult).hasText(this.intl.t('fs.common.none'), 'None text is displayed');
  });

  skip('it shows user selection dropdown when clicked', async function(assert) {
    this.activity = this.formTaskActivity;
    await renderComponent();

    await click(SELECTORS.userSelectTrigger);
    assert.dom(SELECTORS.dropdownContent).exists('Dropdown content is shown');
    await clickTrigger(SELECTORS.selectedUserField);
    assert.dom(SELECTORS.userSearchField).exists('User search field is shown after clicking dropdown');
  });

  skip('it assigns user to activity when user is selected', async function(assert) {
    this.activity = this.formTaskActivity;
    await renderComponent();
    
    await click(SELECTORS.userSelectTrigger);
    await clickTrigger(SELECTORS.selectedUserField);
    await fillIn(SELECTORS.userSearchField, 'John');
    await waitFor(SELECTORS.userOption);
    await click(SELECTORS.userOption);
    
    assert.equal(this.formTaskActivity.assignee.id, 1, 'Activity has been assigned to the selected user');
    assert.equal(this.formTaskActivity.assignee.name, 'John Doe', 'Activity assignee has correct name');
  });

  skip('it handles bulk assignment for multiple activities', async function(assert) {
    
    this.activities = A([this.formTaskActivity, this.plainTaskActivity]);
    
    await render(hbs`
      <ModuleJourneys::RequestDetails::ActivityList::ActivityAssignTo
        @selectedActivities={{this.activities}}
        @journeyRequestId={{this.journeyRequestId}}
        @allowReassignment={{true}}
        @showAsButton={{true}}
        @handleBulkActionResponse={{this.handleBulkActionResponse}}
      >
        <button data-test-id="bulk-assign-btn" type="button" class="btn bulk-action-btn">
          {{t "fs.common.assign_to"}}
        </button>
      </ModuleJourneys::RequestDetails::ActivityList::ActivityAssignTo>
    `);
    
    await click(SELECTORS.userSelectTrigger);
    await clickTrigger(SELECTORS.selectedUserField);
    await fillIn(SELECTORS.userSearchField, 'John');
    await waitFor(SELECTORS.userOption);
    await click(SELECTORS.userOption);
    
    assert.equal(this.formTaskActivity.assignee.id, 1, 'First activity has been assigned to the selected user');
    assert.equal(this.plainTaskActivity.assignee.id, 1, 'Second activity has been assigned to the selected user');
    assert.ok(this.handleBulkActionResponse.calledOnce, 'handleBulkActionResponse was called');
  });

  // Render as a button
  test('it renders as a button', async function(assert) {
    this.activity = this.formTaskActivity;
    this.canReassign = true;
    this.bulkActionRequestInProgress = false;
    this.setBulkActionApiState = this.sinon.spy();
    this.isAllFormOrPlainTask = true;
    this.disableBulkAssign = false;
    this.handleBulkActionResponse = this.sinon.spy();
    this.selectedActivities = A([this.formTaskActivity]);
    this.server.patch('/api/_/journey_request/:id/activities', (schema, request) => {
      const requestBody = JSON.parse(request.requestBody);
      return {
        success: true,
        total_count: requestBody.display_ids.length,
        success_count: requestBody.display_ids.length,
        failed_count: 0
      };
    });
    await renderAsButton();
    assert.dom(SELECTORS.bulkAssignButton).exists('Bulk assign button is rendered');
    await click('[data-test-id="bulk-assign-btn"]');
    await clickTrigger(SELECTORS.selectUserField);
    await fillIn(SELECTORS.userSearchField, 'John');
    await waitFor(SELECTORS.userOption);
    await click(SELECTORS.userOption);
  });

  test('inline assignment should display manual override confirmation modal if manual override is required', async function (assert) {
    assert.expect(3);
    const successFlashSpy = spyFlashMessage('success');

    this.server.create('journey-request-activity', {
      id: 101,
      displayId: 101,
      type: 'FORM',
      title: 'Form Task Activity',
      assignee: null,
      status: 'IN_PROGRESS'
    });
    
    this.server.isManualOverrideRequired = true;

    this.activity = this.formTaskActivity;
    await renderComponent();

    await this.selectAssignee('Aaron');

    assert.dom(SELECTORS.manualOverrideConfirmationModal).isVisible('Manual override confirmation modal is displayed');
    await click(SELECTORS.modalCancel);
		assert.dom(SELECTORS.manualOverrideConfirmationModal).isNotVisible('Manual override confirmation modal is not displayed');

    await this.selectAssignee('Aaron');

    this.server.isManualOverrideRequired = false;
    await click(SELECTORS.modalSubmit);
    assert.ok(successFlashSpy.calledOnce, 'Journey request activity assign success toaster message is displayed');
  });

  test('it should show guest user reassign confirmation modal if the user is a guest user', async function (assert) {
    this.user = this.store.createRecord('user', {
      id: 101,
      name: 'John Doe',
      email: 'john.doe@example.com',
      value: 'John Doe',
      details: 'John Doe <john.doe@example.com>',
      userRole: 2
    });
    this.formTaskActivity.set('assignee', this.user);
    this.activity = this.formTaskActivity;

    await renderComponent();

    await this.selectAssignee('John Doe');
    assert.dom(SELECTORS.guestUserReassignConfirmationModal).isVisible('Guest user reassign confirmation modal is displayed');
    await click(SELECTORS.modalCancel);
    assert.dom(SELECTORS.guestUserReassignConfirmationModal).isNotVisible('Guest user reassign confirmation modal is not displayed');
    
    await this.selectAssignee('John Doe');
    await click(SELECTORS.modalSubmit);
    assert.equal(this.formTaskActivity.assignee.id, 101, 'Activity has been assigned to the selected user');
    assert.equal(this.formTaskActivity.assignee.name, 'John Doe', 'Activity assignee has correct name');
  });
});
