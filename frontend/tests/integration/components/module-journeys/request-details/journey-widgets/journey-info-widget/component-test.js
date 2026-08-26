import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';
// import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import REQUEST_DETAILS_PAGE from 'freshservice/tests/pages/components/module-journey/details';

module('Integration | Component | module-journeys-details-show/journey-widgets/journey-info-widget/component', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);
  setLocaleAndTimeZoneForMoment(hooks);

  hooks.beforeEach(async function () {
    this.intl = this.owner.lookup('service:intl');
    this.store = this.owner.lookup('service:store');
    let user = this.server.create('user');
    let journeyType = this.server.create('journey-type', {
      journey_type_id: 1,
      journey_type_name: "Employee Onboarding"
    });

    this.journeyType = await this.store.findRecord('journey-type', journeyType.id);
    const journeyRequest = this.server.create('journey-request', {
      journeyId: 1,
      status: 'IN_PROGRESS',  
      displayId: "1",
      createdAt: "2025-01-01T00:00:00+05:00",
      title: "L3 designer onboarding journey for Nick Hilton",
      journey_type_id: 1,
      requester: user,
      requestedFor: user,
      owner: user
    });
    this.journeyRequest = await this.store.findRecord('journey-request', journeyRequest.id);
    this.journeyRequest.set('journeyType', this.journeyType);
  });

  async function renderComponent() {
    await render(hbs`
      <ModuleJourneys::RequestDetails::JourneyWidgets::JourneyInfoWidget
        @journeyRequest = {{this.journeyRequest}}
      />`);
  }

  test('Renders the journey-request info widget', async function (assert) {
    assert.expect(4);

    await renderComponent();

    assert.equal(REQUEST_DETAILS_PAGE.journeyInfoWrapper.status, this.intl.t('fs.journeys.journey_requests.entity_states.in_progress'), 'Status is correctly displayed');
    assert.equal(REQUEST_DETAILS_PAGE.journeyInfoWrapper.typeLabel, this.intl.t('fs.common.type'), 'Type label is displayed correctly');
    assert.equal(REQUEST_DETAILS_PAGE.journeyInfoWrapper.typeValue, 'Onboarding', 'Journey type is displayed correctly');
    assert.equal(REQUEST_DETAILS_PAGE.journeyInfoWrapper.startDateLabel, this.intl.t('fs.journeys.journey_requests.start_date'), 'Start date label is displayed correctly');
  });

});
