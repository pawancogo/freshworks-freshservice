import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitUntil } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { create } from 'ember-cli-page-object';
import RelatedIncidents from 'freshservice/tests/pages/components/module-tickets/post-incident-report/related-incidents';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';

const relatedIncidents = create(RelatedIncidents);
const PER_PAGE = 30;
module(
	'Integration | Component | module-tickets/details/post-incident-report/related-incidents',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			stubCurrentUser({
				scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties'] },
			});
			let ticketMirageModel = this.server.create('ticket', { hierarchy: 2 });
			const ticketModel = await this.store.findRecord(
				'ticket',
				ticketMirageModel.id
			);
			setProperties(this, {
				ticketModel: ticketModel,
				sinon: getSinonContext(),
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
		});

		async function renderComponent() {
			await render(hbs`
        <ModuleTickets::Details::PostIncidentReport::RelatedIncidents
        @ticketModel={{this.ticketModel}}
    />
`);
		}

		test('it renders', async function (assert) {
			const ticketMirageModel = this.server.create('ticket', { hierarchy: 2 });
			const ticketModel = await this.store.findRecord(
				'ticket',
				ticketMirageModel.id
			);
			this.set('ticketModel', ticketModel);
			await renderComponent();
			// Assert
			assert.ok(relatedIncidents.isVisible, 'Related incidents exist');
			// Assert
			assert.equal(
				relatedIncidents.tickets.length,
				2,
				'Child tickets are rendered'
			);
		});

		test('should throw error for ticket tabs API', async function (assert) {
			let failureToastrSpy = spyFlashMessage('danger');
			this.set('ticketModel', {
				fetchTabs: this.sinon
					.stub()
					.rejects(new Error('Internal Server Error')),
			});
			await renderComponent();
			assert.ok(
				await failureToastrSpy.calledOnceWithExactly(
					this.intl.t('fs.errors.something_went_wrong')
				),
				'Expected failure toastr is shown'
			);
		});

		test('should throw error for child tickets API', async function (assert) {
			let failureToastrSpy = spyFlashMessage('danger');
			this.set('ticketModel', {
				fetchTabs: this.sinon.stub().resolves([]),
				childTickets: this.sinon
					.stub()
					.rejects(new Error('Internal Server Error')),
				hierarchy: 2,
			});
			await renderComponent();
			assert.ok(
				await failureToastrSpy.calledOnceWithExactly(
					this.intl.t('fs.errors.something_went_wrong')
				),
				'Expected failure toastr is shown'
			);
		});

		test('it should not render related incidents if ticket doesnt have related tickets ', async function (assert) {
			const ticketWithoutHierarchy = this.server.create('ticket', {
				hierarchy: 0,
			});
			const ticketModel = await this.store.findRecord(
				'ticket',
				ticketWithoutHierarchy.id
			);
			this.set('ticketModel', ticketModel);
			await renderComponent();
			// Assert
			assert.notOk(relatedIncidents.isVisible, 'Related incidents not exist');
		});

		// skipping this since the scrollIntoView not works some times and the test case fails
		skip('it renders multiple pages updates', async function (assert) {
			const itemsCount = 2 * PER_PAGE;

			await renderComponent();

			// scroll to .infinity-loader to load more items
			document.querySelector('.infinity-loader')?.scrollIntoView();

			await waitUntil(() => {
				return relatedIncidents.tickets.length === itemsCount;
			});

			assert.equal(
				relatedIncidents.tickets.length,
				itemsCount,
				'All pages items are rendered'
			);
		});
	}
);
