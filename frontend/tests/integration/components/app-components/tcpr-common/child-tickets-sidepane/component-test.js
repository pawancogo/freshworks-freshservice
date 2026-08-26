import { module, test } from 'qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import childTickets from 'freshservice/mirage/fixtures/related-tickets/child_tickets';
import { transformRelatedTicketsData } from 'freshservice/utils/ticket-details-util';
import EmberObject from "@ember/object";

async function renderComponent() {
await render(hbs`
<AppComponents::TcprCommon::ChildTicketsSidepane
	@childTickets = {{this.childTicketsList}}
/>`);
}

const TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

const SELECTORS = {
	predecessorTicketInfoBand: '[data-test-id="child-ticket-wrapper"]:first-child [data-test-id="predecessor-info"]'
}

module('Integration | Component | app-components/tcpr-common/child-tickets-sidepane', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(function() {
		this.intl = this.owner.lookup('service:intl');
		this.childTicketsList = transformRelatedTicketsData(childTickets);
		this.childTicketsList = this.childTicketsList.map(ticket => EmberObject.create(ticket));
		// Add predecessor ticket info
		let firstTicket = this.childTicketsList[0];
		firstTicket['predecessorTicket'] = childTickets[1];
	});

	test('The child tickets are listed as cards (no predecessor ticket is shown)', async function(assert) {
		let firstTicket = this.childTicketsList[0];
		firstTicket['predecessorTicket'] = null;
		await renderComponent();

		assert.dom('[data-test-id="child-ticket-wrapper"]').exists({ count: 2 }, "2 child tickets info blocks are displayed.");
		assert.dom('[data-test-id="child-ticket-wrapper"] .ticket-info-block [data-test-id="ws-name"]').exists({ count: 2 }, "Workspace field is displayed for both child tickets.");
		assert.dom(`${SELECTORS.predecessorTicketInfoBand}`).doesNotExist('Predecessor info is not shown when the feature is disabled'); // Feature based assertion
	});

	test('The child tickets are listed as cards (predecessor ticket is shown)', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		await renderComponent();

		assert.dom('[data-test-id="child-ticket-wrapper"]:first-child [data-test-id="predecessor-info"]').exists('Predecessor info is shown when the feature is enabled'); // Feature based assertion
		assert.dom(`${SELECTORS.predecessorTicketInfoBand} .section-label`).hasText(this.intl.t('fs.employee_journeys.predecessor_ticket_info_label'));
		let predecessorTicket = this.childTicketsList[0].predecessorTicket;
		assert.dom(`${SELECTORS.predecessorTicketInfoBand} .info`).hasText(`#${predecessorTicket.humanDisplayId} ${predecessorTicket.subject}`);
		await click(`${SELECTORS.predecessorTicketInfoBand}`);
		assert.dom('[data-test-id="child-ticket-wrapper"]:first-child .predecessor-ticket').isVisible('Predecessor ticket is shown when clicked on the predecessor info band');
	});

	test('Workspace field is not shown in Single workspace mode', async function(assert) {
		stubCurrentAccount({
			isSingleWsMode: true
		});

		await renderComponent();
		assert.dom('[data-test-id="child-ticket-wrapper"]:first-child [data-test-id="ws-field"]').doesNotExist("Workspace field is displayed.");
	});

})
