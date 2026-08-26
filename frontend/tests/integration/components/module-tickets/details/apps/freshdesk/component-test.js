import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { click, render } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubNativeService } from "freshservice/tests/lib/stub-native-service";
import sinon from 'sinon';

module('Integration | Component | app-components | module-tickets/details/apps/freshdesk', function(hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function(){
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures("users");
		this.server.loadFixtures('tickets');
		stubCurrentUser({ privileges: ['manage_tickets', 'edit_ticket_properties'] });

		this.router = this.owner.lookup("router:main");
		this.router.setupRouter();

		this.fdTicket = await this.store.findRecord('ticket', 599);
		this.nonFdTicket = await this.store.findRecord('ticket', 16);

		this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		sinon.stub(this.marketplaceAdapter, 'publishEvent').returns(null);
	});

	hooks.after(function () {
		this.owner.destroy("service:current-user");
	});

	// #1 should render empty state for non fd ticket
	test('Should render empty state for non fd ticket', async function(assert) {
		stubNativeService(['freshdesk']);
		await render(hbs`<ModuleTickets::Details::Apps::Freshdesk @model={{this.nonFdTicket}} />`);
		assert.dom('[data-test-id="integrated-freshdesk-empty-state"]').exists({count: 1}, "Empty state will render for non-fd ticket");
	});

	// #2 should render freshdesk app info for fd ticket
	test('Should render freshdesk app info for fd ticket', async function(assert) {
		stubNativeService(['freshdesk']);
		await render(hbs`<ModuleTickets::Details::Apps::Freshdesk @model={{this.fdTicket}} />`);
		assert.dom('[data-test-id="integrated-app-freshdesk"]').exists({count: 1}, "integrated-app-freshdesk card is rendered");
		assert.dom('[data-test-id="integrated-freshdesk-empty-state"]').doesNotExist("Empty state will not render for fd ticket");
	});

	// #3
	test('Should expand Freshdesk ticket card, open detail modal and check the header texts', async function(assert) {
		stubNativeService(['freshdesk']);
		await render(hbs`<ModuleTickets::Details::Apps::Freshdesk @model={{this.fdTicket}} />`);
		await click('[data-test-id="ui-accordion-trigger"]');
		assert.dom('.integrated-app-info').exists({count: 1}, "Expanded ticket card Info");
		assert.equal(this.element.querySelector('.integrated-app-info .btn-link.desc').textContent.trim(), `FS-FD test ticket from FD#${this.fdTicket.fdTicketId}`, `FD ticket card info header text is FS-FD test ticket from FD#${this.fdTicket.fdTicketId}`);

		await click(this.element.querySelector('.integrated-app-info .btn-link.desc'));
		assert.dom('.integrated-app-detail.ember-modal-side').exists({count: 1}, "Opended the ticket detail modal");
		assert.equal(this.element.querySelector('.integrated-app-detail.ember-modal-side .header').textContent.trim(), `FS-FD test ticket from FD`, `FD ticket card info header text is FS-FD test ticket from FD`);
	});

	// #4
	test('Should show all properties on click "show more"', async function(assert) {
		stubNativeService(['freshdesk']);
		await render(hbs`<ModuleTickets::Details::Apps::Freshdesk @model={{this.fdTicket}} />`);
		await click('[data-test-id="ui-accordion-trigger"]');
		await click(this.element.querySelector('.integrated-app-info .btn-link.desc'));

		const propertiesContainer = this.element.querySelector('.integrated-app-detail .properties');
		assert.dom(propertiesContainer).hasClass("show-less",'Showing less properties on load');

		await click(this.element.querySelector('.integrated-app-detail .show-all-properties'));
		assert.dom(propertiesContainer).doesNotHaveClass("show-less",'Showing all properties on click "show more"');
	});
});
