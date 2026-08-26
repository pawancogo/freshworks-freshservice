import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render, click, fillIn, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import { set } from '@ember/object';
import { clickTrigger } from 'ember-power-select/test-support/helpers';

const SELECTORS = {
  dropdownTrigger: '[data-test-id="all-users-assign-to"]',
  dropdownContent: '.all-users-assign-to-content',
  userSelectTrigger: '.user-select-trigger',
  userSearchField: '.all-users-assign-to input',
  bulkAssignButton: '[data-test-id="bulk-assign-btn"]',
  selectedUserField: '[data-test-field-name="selectedUser"]'
}

module('Integration | Component | module-journeys/request-details/activity-list/all-users-selection', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);
  hooks.beforeEach(function () {
    // Create test users
    this.user1 = this.server.create('user', {
      id: 1,
      name: 'John Doe',
      email: 'john.doe@example.com',
      avatar: {
        url: 'avatar1.jpg'
      }
    });
    set(this, 'sinon', getSinonContext());
    
    this.assignActivity = this.sinon.spy();
    this.journeyRequestId = 1;
    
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
  });

  const renderComponent = async () => {
    await render(hbs`
      <ModuleJourneys::RequestDetails::ActivityList::AllUsersSelection
        @journeyRequestId={{this.journeyRequestId}}
        @assignActivity={{this.assignActivity}}
      />`);
  }

  test('it renders dropdown by default', async function(assert) {
    await renderComponent();
    
    assert.dom(SELECTORS.dropdownTrigger).exists('User selection dropdown is rendered');
    assert.dom(SELECTORS.userSelectTrigger).exists('Dropdown trigger is rendered');
  });

  test('it renders as button when showAsButton is true', async function(assert) {
    await render(hbs`
      <ModuleJourneys::RequestDetails::ActivityList::AllUsersSelection
        @showAsButton={{true}}
        @journeyRequestId={{this.journeyRequestId}}
        @assignActivity={{this.assignActivity}}
      >
        <button data-test-id="bulk-assign-btn" type="button" class="btn bulk-action-btn {{if @disableBulkAssign "disabled"}}">
          {{t "fs.common.assign_to"}}
        </button>
      </ModuleJourneys::RequestDetails::ActivityList::AllUsersSelection>
    `);
    
    assert.dom(SELECTORS.bulkAssignButton).exists('Assign button is rendered when showAsButton is true');
  });

  test('clicking dropdown shows user search field', async function(assert) {
    await renderComponent();
    
    await click(SELECTORS.userSelectTrigger);
    assert.dom(SELECTORS.dropdownContent).exists('Dropdown content is shown');
    await clickTrigger(SELECTORS.selectedUserField);
    assert.dom(SELECTORS.userSearchField).exists('User search field is shown after clicking dropdown');
  });

  test('selecting a user calls assignActivity with the selected user', async function(assert) {
    await renderComponent();
    
    await click(SELECTORS.userSelectTrigger);
    await clickTrigger(SELECTORS.selectedUserField);
    await fillIn(SELECTORS.userSearchField, 'John');
    await waitFor('.ember-power-select-option');
    await click('.ember-power-select-option');
    
    assert.ok(this.assignActivity.calledOnce, 'assignActivity was called once');
    assert.equal(this.assignActivity.firstCall.args[0].id, 1, 'assignActivity was called with the selected user');
  });

  test('dropdown closes after user selection', async function(assert) {
    await renderComponent();
    
    await click(SELECTORS.userSelectTrigger);
    await clickTrigger(SELECTORS.selectedUserField);
    
    await fillIn(SELECTORS.userSearchField, 'John');
    await waitFor('.ember-power-select-option');
    await click('.ember-power-select-option');
    
    assert.dom(SELECTORS.dropdownContent).doesNotExist('Dropdown content is closed after selection');
  });

});
