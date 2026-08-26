import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import sinon from 'sinon';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import TicketDetails from 'freshservice/tests/pages/components/module-tickets/detail';

module('Integration | Component | module-tickets/details/quick-actions/unarchive', function (hooks) {
    setupRenderingTest(hooks);
    setupSinonSandbox(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);

    hooks.beforeEach(async function () {
        this.store = this.owner.lookup('service:store');
        stubCurrentUser();
    });
    async function renderQuickActionsUnarchive() {
        await render(hbs`<ModuleTickets::Details::QuickActions::Unarchive
        @ticketModel = {{this.model}} />`
       );
      }

    test('Should trigger call with proper payload on unarchive submit button click', async function (assert) {
        let mockTicketId = 1;
        this.server.create('ticket', mockTicketId);
        const mockTicket = await this.store.findRecord('ticket', mockTicketId);

        this.set('model', mockTicket);

        let configSaveSpy = sinon.spy(),
            successFlashSpy = spyFlashMessage('success'),
            expectedMessage = this.intl.t('fs.tickets.details.quick_actions.unarchive_ticket_success_message');

        this.server.put(`api/_/tickets/${mockTicketId}/unarchive`, () => configSaveSpy({ body: {}, status: 200 }));

        await renderQuickActionsUnarchive();
        await TicketDetails.unarchiveTicket();
        assert.ok(TicketDetails.unarchiveTicketWarning, 'Unarchive ticket warning shown');

        await TicketDetails.unarchiveSubmitButton();
        assert.ok(await configSaveSpy.calledWith(), 'Unarchive ticket save called successfully');
        assert.ok(await successFlashSpy.calledWith(expectedMessage), 'Unarchive ticket success message displayed');
    });

});
