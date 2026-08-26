import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
// import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import REQUEST_DETAILS_PAGE from 'freshservice/tests/pages/components/module-journey/details';

module('Integration | Component | module-journeys-details-show/journey-widgets/component', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);

  hooks.beforeEach(async function () {
    this.store = this.owner.lookup('service:store');
    await this.store.findAll('workspace');

    let user = this.server.create('user');
    let journeyType = this.server.create('journey-type', {
      journey_type_id: 1,
      journey_type_name: "Employee Onboarding"
    });

    this.journeyType = await this.store.findRecord('journey-type', journeyType.id);

    const journeyRequest = this.server.create('journey-request', {
      title: "L3 designer onboarding journey for Nick Hilton",
      displayId: 1,
      humanDisplayId: '#JNY-101',
      status: 'IN_PROGRESS',
      requester: user,
      requestedFor: user,
      owner: user
    });

    this.journeyRequest = await this.store.findRecord('journey-request', journeyRequest.id);
    this.journeyRequest.set('journeyType', this.journeyType);
    this.journeyRequest.set('workspaceId', 8);
  });

  async function renderComponent() {
    await render(hbs`
      <ModuleJourneys::RequestDetails::JourneyWidgets @journeyRequest={{this.journeyRequest}} />`);
  }

  test('Renders the journey-request widgets wrapper component', async function (assert) {
    assert.expect(3);

    await renderComponent();
    assert.ok(REQUEST_DETAILS_PAGE.journeyInfoWrapper.isRendered, 'Journey request info widget is rendered');
    assert.dom('[data-test-id="user-info-wrapper"]').exists({ count: 2 }, '2 user widgets are rendered');
    assert.ok(REQUEST_DETAILS_PAGE.isOwnerWidgetVisible, 'Journey request owner widget is rendered');
  });

});
