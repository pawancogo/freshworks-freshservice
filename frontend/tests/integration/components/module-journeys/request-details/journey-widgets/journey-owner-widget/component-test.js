import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import REQUEST_DETAILS_PAGE from 'freshservice/tests/pages/components/module-journey/details';
import { JOURNEY_REQUEST_PRIVILEGES } from 'freshservice/constants/module-journeys';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

module('Integration | Component | module-journeys-details-show/journey-widgets/journey-owner-widget/component', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(async function (assert) {
    this.sinon = getSinonContext();
    this.intl = this.owner.lookup('service:intl');
    this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('agentsGroups');
		this.journeyRequestService = this.owner.lookup('service:journey-request');
    this.journeyRequestService.initializePrivileges([JOURNEY_REQUEST_PRIVILEGES.EDIT]);
    this.agentsGroupsService = this.owner.lookup('service:agents-groups');
    await this.agentsGroupsService.taskInstance;
    await this.store.findAll('workspace');
    let user = this.server.create('user');
    const journeyRequest = this.server.create('journey-request', {
      title: 'Journey Request 1',
      displayId: 1,
      humanDisplayId: 'JNY-101',
      status: 'IN_PROGRESS',
      group_id: "9",
      owner_id: "17",
      requester: user,
      requestedFor: user,
      owner: user
    });
    this.journeyRequest = await this.store.findRecord('journey-request', journeyRequest.id);
    this.journeyRequest.set('workspaceId', 8);
    this.refreshJourneyRequest = {
      perform: () => {
        assert.ok(true, 'Refresh journey request is called');
      }
    }
  });

  async function renderComponent() {
    await render(hbs`
      <ModuleJourneys::RequestDetails::JourneyWidgets::JourneyOwnerWidget
        @journeyRequest        = {{this.journeyRequest}}
        @refreshJourneyRequest = {{this.refreshJourneyRequest}}
      />`);
  }

  test('Renders the journey-request owner widget', async function (assert) {
    assert.expect(5);

    await renderComponent();
    assert.ok(REQUEST_DETAILS_PAGE.isOwnerWidgetVisible, 'Journey Owner Widget is visible');
    assert.equal(REQUEST_DETAILS_PAGE.groupSelection.label, this.intl.t('fs.common.placeholders.group'));
    assert.equal(REQUEST_DETAILS_PAGE.groupSelection.selectedValue, 'Capacity Management Team'); 
    assert.equal(REQUEST_DETAILS_PAGE.agentSelection.label, this.intl.t('fs.journeys.journey_requests.select_owner'));
    assert.equal(REQUEST_DETAILS_PAGE.agentSelection.selectedValue, 'Agent One');
  });

  test('Updates the journey request owner', async function (assert) {
    assert.expect(5);
    this.journeyRequest.groupId = null;
    this.journeyRequest.ownerId = null;
    await renderComponent();

    assert.dom('[data-test-id="group-selection"] .ember-power-select-placeholder').exists('No group selected');
    assert.dom('[data-test-id="agent-selection"] .ember-power-select-placeholder').exists('No owner selected');
    await click('[data-test-id="group-selection"] .ember-basic-dropdown-trigger');
    await click('[data-test-id="group-selection"] .ember-power-select-options .ember-power-select-option:first-child');
    await click('[data-test-id="agent-selection"] .ember-basic-dropdown-trigger');
    await click('[data-test-id="agent-selection"] .ember-power-select-options .ember-power-select-option:first-child');
    await click('[data-test-id="update-journey-owner"]');
    assert.equal(this.journeyRequest.groupId, 9);
    assert.equal(this.journeyRequest.ownerId, 17);
  });
});
