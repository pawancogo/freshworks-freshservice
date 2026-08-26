import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Component | module-journeys/request-details/journey-logs', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
	setupMirage(hooks);

  hooks.beforeEach(async function() {
    this.store = this.owner.lookup('service:store');

    let user = this.server.create('user');
    const journeyRequest = this.server.create('journey-request', {
      title: "L3 designer onboarding journey for Nick Hilton",
      displayId: 1,
      humanDisplayId: '#JNY-101',
      status: 'IN_PROGRESS',
      requester: user,
      requestedFor: user,
      owner: user
    });
    this.journeyRequest = await this.store.findRecord('journey-request', journeyRequest.displayId);
    this.journeyRequestId = this.journeyRequest.displayId;
  });

  test('Renders the journey logs component', async function(assert) {
    assert.expect(1);

    await render(hbs`
      <ModuleJourneys::RequestDetails::JourneyLogs
        @journeyRequestId={{this.journeyRequestId}}
        @journeyRequest={{this.journeyRequest}}
      />
    `);

    // The component should render the activities component with correct configuration
    assert.dom('.journey-logs').exists('Journey logs container exists');
  });

});
