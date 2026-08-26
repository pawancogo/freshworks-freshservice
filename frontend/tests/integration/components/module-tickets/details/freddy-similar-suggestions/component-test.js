import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { render, clearRender, settled } from '@ember/test-helpers';

// setups
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import FreddySimilarSuggestions from 'freshservice/tests/pages/components/module-tickets/freddy-similar-suggestions';

function stubCopilotSidebarOff(owner) {
	const currentUser = owner.lookup('service:current-user');
	getSinonContext().stub(currentUser, 'isCopilotSidebarEnabled').returns(false);
}

module('Integration | Component | module-tickets/details/freddy-similar-suggestions', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);

  const testCurrentAccount = {
    isSimilarIncidentSuggesterEnabled: true
  }

  const testCurrentUser = {
    scoped_privileges: { 0: ['similar_incident_suggester'], 1: [], 2: [], 3: [] }
  };

  hooks.beforeEach(async function () {

    stubCurrentAccount(testCurrentAccount);
    stubCurrentUser(testCurrentUser);

    this.store = this.owner.lookup('service:store');
    this.sinon = getSinonContext();
    //eslint-disable-next-line
		this.router = this.owner.lookup('router:main');
    this.router.setupRouter();
  });

  async function renderComponent() {
    await render(hbs`
      <ModuleTickets::Details::FreddySimilarSuggestions @ticketModel= {{this.ticketModel}} />`
    );
  }

  async function createTicket(id, type) {
    let ticket = this.server.create('ticket', {
      id,
      assoc_change_causes_ids: [],
      ...(type ? { type } : {})
    });
    const mockTicket = await this.store.findRecord('ticket', ticket.id);
    setProperties(this, { ticketModel: mockTicket });
  }

  test('Should show Freddy Suggestions Banner only for ticket', async function (assert) {
    stubCopilotSidebarOff(this.owner);
    await createTicket.call(this, 181);

    await renderComponent();

    const detailsSection = FreddySimilarSuggestions.details.objectAt(0);
    assert.ok(FreddySimilarSuggestions.isVisible, 'Freddy Banner is visible as we have ticket privelege and also count');
    assert.equal(detailsSection.linkSection.count.text, 3, 'Count is shown in freddy suggestions banner');
    assert.equal(detailsSection.linkSection.linkText.text, this.intl.t('fs.freddy_suggestions.tickets.link_text'), 'Ticket related freddy suggestion is shown');
  });

  test('Should not show Freddy Suggestions Banner even privelege is there as there is no count', async function (assert) {
    stubCopilotSidebarOff(this.owner);
    await createTicket.call(this, 92);

    await renderComponent();

    assert.notOk(FreddySimilarSuggestions.isVisible, 'Freddy Banner is not visible as we have ticket privelege but not the count');
  });

  test('Should show Freddy Suggestions Banner for changes', async function (assert) {
    const testCurrentAccountForChanges = {
      hasFreddyConfig: () => true
    }

    const testCurrentUserForChanges = {
      scoped_privileges: { 0: ['initiating_change_suggester'], 1: [], 2: [], 3: [] }
    };

    stubCurrentAccount(testCurrentAccountForChanges);
    stubCurrentUser(testCurrentUserForChanges);
    stubCopilotSidebarOff(this.owner);
    await createTicket.call(this, 22, 'Incident');

    await renderComponent();

    const detailsSection = FreddySimilarSuggestions.details.objectAt(0);

    assert.ok(FreddySimilarSuggestions.isVisible, 'Freddy Banner is visible as we have change privelege and also count');
    assert.equal(detailsSection.linkSection.count.text, 7, 'Count is shown in freddy suggestions banner');
    assert.equal(detailsSection.linkSection.linkText.text, this.intl.t('fs.freddy_suggestions.changes.link_text'), 'Change related freddy suggestion is shown');
  });
  test('Should not show Freddy Suggestions Banner for changes if the ticket is not an incident or major incident', async function (assert) {
    const testCurrentAccountForChanges = {
      hasFreddyConfig: () => true
    }

    const testCurrentUserForChanges = {
      scoped_privileges: { 0: ['initiating_change_suggester'], 1: [], 2: [], 3: [] }
    };

    stubCurrentAccount(testCurrentAccountForChanges);
    stubCurrentUser(testCurrentUserForChanges);
    stubCopilotSidebarOff(this.owner);

    await createTicket.call(this, 22, 'Request');
    await renderComponent();

    assert.notOk(FreddySimilarSuggestions.isVisible, 'Freddy Banner is not visible');
  });

  test('Should show Freddy Suggestions Banner for both tickets and changes', async function (assert) {
    const testCurrentAccountForTicketsAndChanges = {
      isSimilarIncidentSuggesterEnabled: true,
      hasFreddyConfig: () => true
    }

    const testCurrentUserForTicketsAndChanges = {
      scoped_privileges: { 0: ['similar_incident_suggester', 'initiating_change_suggester'], 1: [], 2: [], 3: [] }
    };

    stubCurrentAccount(testCurrentAccountForTicketsAndChanges);
    stubCurrentUser(testCurrentUserForTicketsAndChanges);
    stubCopilotSidebarOff(this.owner);

    await createTicket.call(this, 22, 'Incident');

    await renderComponent();

    assert.equal(FreddySimilarSuggestions.details.length, 2, 'Both tickets and changes freddy suggestion count is visible');
  });

  test('Should throw error if ticket suggestions api throws error', async function (assert) {
    this.server.get('/api/_/tickets/:id/similar-ticket-suggestions', {}, 500);
    let failureToastrSpy = spyFlashMessage("danger");

    await createTicket.call(this, 181);

    await renderComponent();

    assert.ok(failureToastrSpy.calledOnce, 'Error toastr is called if BE throws error');
  });

  test('Should call metrics API twice with correct payloads when Freddy suggestion banner is clicked', async function (assert) {
    const ticketId = 181;
    const expectedPayloads = [
      {
        path: '/similar_incident_suggester/click',
        payload: {
          module_name: 'Ticket',
          module_id: String(ticketId),
          feature_name: 'similar_incident_suggester',
          event_type: 'click',
          metric_type: 'banner_clicked'
        }
      },
      {
        path: '/similar_incident_suggester/click',
        payload: {
          module_name: 'Ticket',
          module_id: String(ticketId),
          feature_name: 'similar_incident_suggester',
          event_type: 'click',
          metric_type: 'suggestion_shown'
        }
      }
    ];

    assert.expect(4); // 1 for isVisible, 1 for calledTwice, 2 for deepEqual checks

    stubCopilotSidebarOff(this.owner);
    await createTicket.call(this, ticketId);

    const freddyAddonsService = this.owner.lookup('service:freddy/addon');
    const performSpy = this.sinon.spy(freddyAddonsService.logMetricsApi, 'perform');

    await renderComponent();

    assert.ok(FreddySimilarSuggestions.isVisible, 'Freddy banner is visible');

    await FreddySimilarSuggestions.similarTicketBanner.click();

    assert.ok(performSpy.calledTwice, 'Metrics API was called twice for both events');

    assert.deepEqual(performSpy.firstCall.args[0], expectedPayloads[0], 'First metrics call payload is correct');
    assert.deepEqual(performSpy.secondCall.args[0], expectedPayloads[1], 'Second metrics call payload is correct');
  });

  test('Without Copilot sidebar flag, should hide legacy Freddy banner & hide SpeedUpResolution card. With flag, should show legacy Freddy banner & show SpeedUpResolution card', async function (assert) {
    const currentUser = this.owner.lookup('service:current-user');
    const copilotStub = this.sinon.stub(currentUser, 'isCopilotSidebarEnabled');
    copilotStub.returns(true);
    stubCurrentAccount(testCurrentAccount);
    await createTicket.call(this, 181);
    await renderComponent();
    await settled();

    assert.notOk(FreddySimilarSuggestions.isVisible, 'legacy banner hidden when copilot sidebar is enabled');
    assert.dom('#ticket-details-speed-up-resolution-card').exists('SpeedUpResolution card shown when resolved counts exist');

    await clearRender();
    copilotStub.returns(false);
    await renderComponent();
    await settled();

    assert.ok(FreddySimilarSuggestions.isVisible, 'legacy banner visible when copilot sidebar is disabled');
    assert.dom('#ticket-details-speed-up-resolution-card').doesNotExist('SpeedUpResolution card hidden when copilot sidebar is disabled');
  });

  test('Does not show SpeedUpResolution card when copilot sidebar is enabled but resolved and closed counts are both zero', async function (assert) {
    const currentUser = this.owner.lookup('service:current-user');
    this.sinon.stub(currentUser, 'isCopilotSidebarEnabled').returns(true);
    stubCurrentAccount(testCurrentAccount);
    await createTicket.call(this, 21);
    await renderComponent();
    await settled();

    assert.dom('#ticket-details-speed-up-resolution-card').doesNotExist(
      'STS card not shown when there are no resolved tickets or closed changes'
    );
    assert.notOk(FreddySimilarSuggestions.isVisible, 'legacy banner also hidden when copilot is on without resolved counts');
  });

  test('[TC-61826898] Verify unresolved similar tickets are not surfaced in the main banner', async function (assert) {
    const currentUser = this.owner.lookup('service:current-user');
    this.sinon.stub(currentUser, 'isCopilotSidebarEnabled').returns(true);
    stubCurrentAccount(testCurrentAccount);
    await createTicket.call(this, 21);
    await renderComponent();
    await settled();

    assert.notOk(FreddySimilarSuggestions.isVisible, 'Legacy main banner is not shown for unresolved-only suggestions when copilot sidebar is enabled');
    assert.dom('#ticket-details-speed-up-resolution-card').doesNotExist('SpeedUpResolution card is not shown when unresolved suggestions exist without resolved counts');
  });
});
