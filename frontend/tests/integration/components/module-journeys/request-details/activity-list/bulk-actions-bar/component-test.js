import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render, click, find, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { JOURNEY_REQUEST_PRIVILEGES } from 'freshservice/constants/module-journeys';
import { A } from '@ember/array';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { FEATURE_DOWNGRADE_CODE } from 'freshservice/constants/app-constants';
import { stubRouter } from 'freshservice/tests/lib/stub-router';

module('Integration | Component | module-journeys/request-details/activity-list/bulk-actions-bar', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function (assert) {
    this.journeyRequestId = 1;
    this.journeyRequestService = this.owner.lookup('service:journey-request');
    this.sinon = getSinonContext();
    stubRouter();

    this.router = this.owner.lookup('service:router');
    // Create activities of different types
    this.formTaskActivity = this.server.create('journey-request-activity', {
      displayId: 101,
      type: 'FORM',
      title: 'Form Task Activity',
      typeIconLabelInfo: {
        iconName: 'form',
        label: 'Form Task'
      },
      statusLabel: 'Open'
    });

    this.plainTaskActivity = this.server.create('journey-request-activity', {
      displayId: 102,
      type: 'PLAIN',
      title: 'Plain Task Activity',
      typeIconLabelInfo: {
        iconName: 'plain',
        label: 'Plain Task'
      },
      statusLabel: 'Open'
    });

    this.emailActivity = this.server.create('journey-request-activity', {
      displayId: 103,
      type: 'EMAIL',
      title: 'Email Activity',
      typeIconLabelInfo: {
        iconName: 'mail',
        label: 'Email'
      },
      statusLabel: 'Pending'
    });

    this.serviceRequestActivity = this.server.create('journey-request-activity', {
      displayId: 104,
      type: 'SERVICE_REQUEST',
      title: 'Service Request Activity',
      typeIconLabelInfo: {
        iconName: 'request',
        label: 'Service Request'
      },
      statusLabel: 'Open'
    });
    
    // Set up mock onSelectAll action
    this.onSelectAll = () => {
      this.selectedActivities = this.selectedActivities.length ? [] : [...this.activityList];
      assert.ok(true, 'onSelectAll method is called');
    };
    
    // Initialize empty selected activities
    this.selectedActivities = [];
    
    // Set up activity list
    this.activityList = [
      this.formTaskActivity,
      this.plainTaskActivity,
      this.emailActivity,
      this.serviceRequestActivity
    ];

    let user = this.server.create('user');
		this.journeyRequest = this.server.create('journey-request', {
      title: 'Journey Request 1',
      displayId: 1,
      humanDisplayId: '#JNY-101',
      status: 'IN_PROGRESS',
      requester: user,
      requestedFor: user,
      owner: user
    });

    this.journeyRequestService.initializePrivileges([JOURNEY_REQUEST_PRIVILEGES.EDIT, JOURNEY_REQUEST_PRIVILEGES.DELETE, JOURNEY_REQUEST_PRIVILEGES.CANCEL]);
  });

  async function renderComponent() {
    await render(hbs`
      <div>
        <UiComponents::AppToaster />
        <ModuleJourneys::RequestDetails::ActivityList::BulkActionsBar 
          @onSelectAll        = {{this.onSelectAll}}
          @selectedActivities = {{this.selectedActivities}}
          @activityList       = {{this.activityList}}
          @journeyRequestId   = {{this.journeyRequestId}}
          @journeyRequest     = {{this.journeyRequest}}
        />
      </div>`);
  }

  test('it renders with select all checkbox when no activities are selected', async function(assert) {
    await renderComponent();
    
    assert.dom('[data-test-id="bulk-actions"]').exists('Bulk actions container is rendered');
    assert.dom('[data-test-id="bulk-actions"] .ui-component-check-box').exists('Select all checkbox is rendered');
    assert.dom('[data-test-id="bulk-send-reminder-btn"]').doesNotExist('Send reminder button is not visible when no activities are selected');
    assert.dom('[data-test-id="bulk-skip-btn"]').doesNotExist('Skip button is not visible when no activities are selected');
  });

  test('it shows bulk action buttons when activities are selected', async function(assert) {
    // Select some activities
    this.selectedActivities = [this.formTaskActivity, this.plainTaskActivity];
    
    await renderComponent();

    
    assert.dom('[data-test-id="bulk-send-reminder-btn"]').exists('Send reminder button is visible when activities are selected');
    assert.dom('[data-test-id="bulk-skip-btn"]').exists('Skip button is visible when activities are selected');
  });

  test('bulk assign button is enabled for form and plain tasks', async function(assert) {
    // Select only form and plain tasks
    this.selectedActivities = [this.formTaskActivity, this.plainTaskActivity];
    
    await renderComponent();
    assert.dom('[data-test-id="bulk-assign-btn"]').exists('Bulk assign button is rendered');
    assert.dom('[data-test-id="bulk-assign-btn"]').doesNotHaveClass('disabled', 'Bulk assign button is enabled for form and plain tasks');
  });

  test('bulk assign button is disabled for service requests', async function(assert) {
    // Select only service requests
    this.selectedActivities = [this.serviceRequestActivity];
    
    await renderComponent();
    
    assert.dom('[data-test-id="bulk-assign-btn"]').exists('Bulk assign button is rendered');
    assert.dom('[data-test-id="bulk-assign-btn"]').hasClass('disabled', 'Bulk assign button is disabled for service requests');
  });

  test('bulk assign button is disabled for mixed activity types', async function(assert) {
    // Select mixed activity types
    this.selectedActivities = [this.formTaskActivity, this.emailActivity];
    
    await renderComponent();
    
    assert.dom('[data-test-id="bulk-assign-btn"]').exists('Bulk assign button is rendered');
    assert.dom('[data-test-id="bulk-assign-btn"]').hasClass('disabled', 'Bulk assign button is disabled for mixed activity types');
  });

  test('select all checkbox shows indeterminate state when some activities are selected', async function(assert) {
    // Select some but not all activities
    this.selectedActivities = [this.formTaskActivity];
    
    await renderComponent();
    
    const checkbox = find('[data-test-id="bulk-actions"] .ui-component-check-box input');
    assert.true(checkbox.indeterminate, 'Select all checkbox is in indeterminate state');
  });

  test('error modal is shown when there are failed requests', async function(assert) {
    this.selectedActivities = A([this.formTaskActivity]);
    
    await renderComponent();
    await click('[data-test-id="bulk-send-reminder-btn"]');
    await waitFor('.toaster__message');
		assert.dom('.toaster__message .hyperlink-btn').hasText(this.intl.t('fs.journeys.journey_requests.view_failed_details'));
		assert.dom('.toaster__message').containsText(`${this.intl.t('fs.journeys.journey_requests.bulk_action_failure_msg', { count: 1 })} ${this.intl.t('fs.journeys.journey_requests.view_failed_details')}`);
		await click('.toaster__message .hyperlink-btn');
    assert.dom('[data-test-id="bulk-request-failure-wrapper"]').exists('Error modal is shown');
    assert.dom('[data-test-id="error-wrapper"]').exists('Error wrapper is shown');
    assert.dom('[data-test-id="failed-request"]').exists('Failed request details are shown');
  });

  test('it should show error toaster if bulk send reminder api throw error due to feature downgrade', async function (assert) {
    this.selectedActivities = A([this.formTaskActivity, this.plainTaskActivity]);
    let dangerToastrSpy = spyFlashMessage("danger");
    this.server.post('/api/_/journeys/requests/1/activities/reminder', { code: FEATURE_DOWNGRADE_CODE }, 403);

    await renderComponent();
    await click('[data-test-id="bulk-send-reminder-btn"]');

    assert.ok(dangerToastrSpy.calledOnce);
  });

  test('it should show error toaster if bulk skip activities api throw error due to feature downgrade', async function (assert) {
    this.selectedActivities = A([this.formTaskActivity, this.plainTaskActivity]);
    let dangerToastrSpy = spyFlashMessage("danger");
    this.server.post('/api/_/journeys/requests/1/activities/skip', { code: FEATURE_DOWNGRADE_CODE }, 403);

    await renderComponent();
    await click('[data-test-id="bulk-skip-btn"]');

    assert.ok(dangerToastrSpy.calledOnce);
  });
});
