import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, clearRender, settled } from '@ember/test-helpers';
import { selectChoose } from 'ember-power-select/test-support/helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import pivotalIntegration from 'freshservice/tests/pages/components/app-components/module-native-integrations/pivotal-tracker';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { A } from '@ember/array';
import { stubNativeService } from 'freshservice/tests/lib/stub-native-service';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';


module('Integration | Component | app-components | native-integrations | pivotal', function(hooks) {
  setupRenderingTest(hooks);
  setupSinonSandbox(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.server.loadFixtures('pivotalTrackers');
    this.server.loadFixtures("tickets");
    this.server.loadFixtures("users");

    const mockTicket = A(this.server.db.tickets).findBy("display_id", 375);
    const mockTicketData = {
      requesterId: mockTicket.requester_id,
      id: mockTicket.display_id,
      subject: mockTicket.subject,
      description:"Test description",
      requester: {
        id: 1,
        value: 'Aaron',
        email: 'mondie@gmail.com'
      },
      stats: {
        ticketId: mockTicket.display_id
      }
    }
    this.set('model', mockTicketData);
  });

  function handleApiCalls(data) {
    return {
    "status": 200,
    "content_type": "application/json",
    "text": JSON.stringify(data)
    }
  }

  test('Should display pivotal tracker component', async function(assert){
    stubNativeService(['pivotal_tracker']);
    await render(hbs`<AppComponents::NativeIntegrations::PivotalTracker @model = {{this.model}} @moduleLocation="ticket_sidebar" />`);
    assert.ok(pivotalIntegration.accordionIsVisible);
    await pivotalIntegration.accordion();
    assert.ok(pivotalIntegration.ptItems, "Pivotal Tracker Items visible");
    assert.ok(pivotalIntegration.ptStoryStatus, "Pivotal Tracker Status is visible");
    clearRender();
  });

  test('Should display create story button', async function(assert){
    stubNativeService(['pivotal_tracker']);
    await render(hbs`<AppComponents::NativeIntegrations::PivotalTracker @model = {{this.model}} @moduleLocation="ticket_sidebar" />`);
    assert.ok(pivotalIntegration.createStoryButtonIsVisible, "link button is visible");
    await pivotalIntegration.clickCreateStory();
    assert.ok(pivotalIntegration.submitButtonIsVisible, "submit button is visible");
    clearRender();
  });

  test('pivotal component with no stories linked', async function(assert){
    stubNativeService(['pivotal_tracker']);
    const mockTicketWithNoStoryLinked = A(this.server.db.tickets).findBy("display_id", 374);
    const mockTicketWithNoStoryLibkedData = {
        requesterId: mockTicketWithNoStoryLinked.requester_id,
        id: mockTicketWithNoStoryLinked.display_id,
        subject: mockTicketWithNoStoryLinked.subject,
        description:"Test description",
        requester: {
          id: 1,
          value: 'Aaron',
          email: 'mondie@gmail.com'
       },
        stats: {
          ticketId: mockTicketWithNoStoryLinked.display_id
        }
    }
    this.set('modelWithNoStoryLinked', mockTicketWithNoStoryLibkedData);
    await render(hbs`<AppComponents::NativeIntegrations::PivotalTracker @model = {{ this.modelWithNoStoryLinked }} @moduleLocation="ticket_sidebar" />`);
    assert.ok(pivotalIntegration.accordionIsVisible);
    await pivotalIntegration.accordion();
    assert.ok(pivotalIntegration.emptyStory, "No stories linked text");
    assert.notOk(pivotalIntegration.ptItems, "Pivotal Tracker Items not visible");
    assert.notOk(pivotalIntegration.ptStoryStatus, "Pivotal Tracker Status is not visible");
    clearRender();
  });

  test('Test to create a story in pivotal tracker', async function (assert) {
    stubNativeService(['pivotal_tracker']);

    const mockTicketWithNoStoryLinked = A(this.server.db.tickets).findBy('display_id', 374);
    const mockTicketWithNoStoryLibkedData = {
      requesterId: mockTicketWithNoStoryLinked.requester_id,
      id: mockTicketWithNoStoryLinked.display_id,
      subject: mockTicketWithNoStoryLinked.subject,
      description: 'Test description',
      requester: {
        id: 1,
        value: 'Aaron',
        email: 'mondie@gmail.com',
      },
      stats: {
        ticketId: mockTicketWithNoStoryLinked.display_id,
      },
    };
    this.set('modelWithNoStoryLinked', mockTicketWithNoStoryLibkedData);

    await render(
      hbs`<AppComponents::NativeIntegrations::PivotalTracker @model={{this.modelWithNoStoryLinked}} @moduleLocation="ticket_sidebar" />`
    );

    assert.ok(
      pivotalIntegration.createStoryButtonIsVisible,
      'Create Story button is visible'
    );

    await pivotalIntegration.clickCreateStory();
    await selectChoose(pivotalIntegration.projectClickDropdown, 'freshworks');
    await selectChoose(
      pivotalIntegration.storyTypeClickDropdown,
      't:fs.integrations.pivotal_tracker.feature:()'
    );

    assert.ok(
      pivotalIntegration.submitButtonIsVisible,
      'Submit button is visible'
    );

    const successToastrSpy = spyFlashMessage('success');
    const EXPECTED_TOASTR_MSG = this.intl.t(
      'fs.integrations.pivotal_tracker.story_added_successfully'
    );

    await pivotalIntegration.clickSubmitButton();

    assert.ok(successToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG), 'Expected success toastr is shown on success');
    clearRender();
  });

  test('test to create a story in pivotal tracker with setting webhooks', async function (assert) {
    stubNativeService(['pivotal_tracker']);
    const mockTicketWithNoStoryLinked = A(this.server.db.tickets).findBy("display_id", 374);
    const mockTicketWithNoStoryLibkedData = {
      requesterId: mockTicketWithNoStoryLinked.requester_id,
      id: mockTicketWithNoStoryLinked.display_id,
      subject: mockTicketWithNoStoryLinked.subject,
      description: "Test description",
      requester: {
        id: 1,
        value: 'Aaron',
        email: 'mondie@gmail.com'
      },
      stats: {
        ticketId: mockTicketWithNoStoryLinked.display_id
      }
    }
    this.set('modelWithNoStoryLinked', mockTicketWithNoStoryLibkedData);

    await render(hbs`<AppComponents::NativeIntegrations::PivotalTracker @model = {{this.model}} @moduleLocation="ticket_sidebar" />`);
    assert.ok(pivotalIntegration.createStoryButtonIsVisible, "link button is visible");
    await pivotalIntegration.clickCreateStory();
    await selectChoose(pivotalIntegration.projectClickDropdown, 'freshworks');
    await selectChoose(pivotalIntegration.storyTypeClickDropdown, 't:fs.integrations.pivotal_tracker.feature:()');
    assert.ok(pivotalIntegration.submitButtonIsVisible, "submit button is visible");

    //mock webhook response with no required url present
    this.server.post('/api/_/http_request_proxy/fetch', (schema, request) => {
      let req = JSON.parse(request.requestBody);
      const restUrl = req.rest_url;
      let pivotalTrackerRecord = A(schema.db.pivotalTrackers)[0];
      if (restUrl === 'services/v5/projects/2091855/webhooks') {
        return handleApiCalls(pivotalTrackerRecord.webhooksWithoutRequiredUrl);

      }
      else if (restUrl == 'services/v5/projects/2091855/stories') {
        return handleApiCalls(pivotalTrackerRecord.CreateStoryResponse);
      }
      else if (restUrl == 'services/v5/projects/2091855/stories/181369174') {
        return handleApiCalls(pivotalTrackerRecord.pivotalTrackerRecord.GetStory);
      }
    });

    await pivotalIntegration.clickSubmitButton();
    await settled();
  });
});
