import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import State from 'freshservice/tests/pages/components/module-tickets/state';

module('Integration | Component | module-tickets/details/state', function (hooks) {
    setupRenderingTest(hooks);
    setupSinonSandbox(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);

    hooks.beforeEach(async function () {
        stubCurrentUser();
        this.store = this.owner.lookup('service:store');
        this.server.loadFixtures("tickets");
        this.noop = () => { }
    });

    async function renderTicketStates() {
        await render(hbs`<ModuleTickets::Details::State
        @modelState = {{this.model.state}} />`)
    }

    test('Should render ticket state wrapper with overdue state', async function (assert) {
        const mockTicket = await this.store.findRecord('ticket', 11);
        this.set('model', mockTicket);
        await renderTicketStates();
        assert.ok(State.stateWrapperExists, 'State wrapper exists');
        assert.equal(State.overdueStateText, this.intl.t('fs.tickets.friendly_status.overdue'));
    });
    
    test('Should render ticket state wrapper with new state', async function (assert) {
        const mockTicket = await this.store.findRecord('ticket', 12);
        this.set('model', mockTicket);
        await renderTicketStates();
        assert.ok(State.stateWrapperExists, 'State wrapper exists');
        assert.equal(State.newStateText, this.intl.t('fs.tickets.friendly_status.new'));
    });

    test('Should render ticket state wrapper with customer responded overdue state', async function (assert) {
        const mockTicket = await this.store.findRecord('ticket', 10);
        this.set('model', mockTicket);
        await renderTicketStates();
        assert.ok(State.stateWrapperExists, 'State wrapper exists');
        assert.ok(State.customerRespondedStateValueExists, 'State value exists');
        assert.dom('[data-test-id="ticket-state-customer_responded_overdue"]').containsText('responded');
    });
    
    test('Should render ticket state wrapper with elapsed state', async function (assert) {
        const mockTicket = await this.store.findRecord('ticket', 27);
        this.set('model', mockTicket);
        await renderTicketStates();
        assert.ok(State.stateWrapperExists, 'State wrapper exists');
        assert.equal(State.elapsedStateStatusText, this.intl.t('fs.tickets.friendly_status.elapsed'));
    });

    test('Should render ticket state wrapper with customer responded state', async function (assert) {
        const mockTicket = await this.store.findRecord('ticket', 28);
        this.set('model', mockTicket);
        await renderTicketStates();
        assert.ok(State.stateWrapperExists, 'State wrapper exists');
        assert.dom('[data-test-id="ticket-state-customer_responded"]').containsText('responded');
    });

    test('Should render ticket state wrapper with empty state', async function (assert) {
        const mockTicket = await this.store.findRecord('ticket', 29);
        this.set('model', mockTicket);
        await renderTicketStates();
        assert.notOk(State.stateWrapperExists, 'State wrapper exists');
        assert.notOk(State.emptyStateExists, 'Empty State Exists');
    });

});
