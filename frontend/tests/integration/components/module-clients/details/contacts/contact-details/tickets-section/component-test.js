import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitUntil } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import TicketsSection from 'freshservice/tests/pages/components/module-clients/contacts/tickets-section/tickets-section';

const WORKSPACE_ID = 2;

module('Integration | Component | module-clients | details | contacts | contact-details | tickets-section', function (hooks) {
    setupRenderingTest(hooks);
    setupTranslations(hooks);
    setupMirage(hooks);
    setupSinonSandbox(hooks);

    hooks.beforeEach(async function () {
        this.store = this.owner.lookup('service:store');

        const workspace = this.server.create('workspace', { id: WORKSPACE_ID });

        await this.server.createList('ticket', 50, {
            workspace_id: workspace.id,
        });
    });

    test('it renders the tickets section and allows infinite scroll', async function (assert) {
        assert.expect(4);

        this.setProperties({
            contactId: 1,
            clientId: WORKSPACE_ID
        });

        await render(hbs`<ModuleClients::Details::Contacts::ContactDetails::TicketsSection
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
        />`);

        const container = this.element.querySelector('.tickets-section-container');
        container.style.height = '500px';
        container.style.overflowY = 'scroll';
        container.scrollTop = container.scrollTop - 50;

        assert.ok(TicketsSection.ticketsListContainerPresent, 'Tickets section is present');
        assert.equal(TicketsSection.list.length, 30, 'Tickets list is rendered with 30 items');
        assert.ok(TicketsSection.isInfinityLoaderVisible, 'Infinity loader is visible');

        await TicketsSection.scrollList();
        await TicketsSection.scrollInfinityLoaderInView();

        await waitUntil(() => 30 < TicketsSection.list.length, {
            timeout: 2000
        });
        assert.equal(TicketsSection.list.length, 50, 'Tickets list is loaded with 60 items');
    });
});