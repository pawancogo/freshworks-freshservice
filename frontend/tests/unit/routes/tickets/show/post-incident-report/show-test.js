import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';

module(
	'Unit | Route | tickets/show/post-incident-report/show',
	function (hooks) {
		setupTest(hooks);
		setupSinonSandbox(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.route = this.owner.lookup(
				'route:tickets/show/post-incident-report/show'
			);
			this.currentAccount = this.owner.lookup('service:current-account');
			this.flashMessages = this.owner.lookup('service:flash-messages');
			this.sinon = getSinonContext();
			const ticketMirageModel = this.server.create('ticket', 'withPIR');
			this.ticketModel = await this.store.findRecord(
				'ticket',
				ticketMirageModel.id
			);
			let postIncidentReport = this.server.create('post-incident-report');
			this.set('ticketModel.postIncidentReportId', postIncidentReport.id);
			this.route.modelFor = this.sinon.stub().returns(this.ticketModel);
		});

		test('it exists', function (assert) {
			assert.ok(this.route);
		});

		test('model hook fetches ticketModel and postIncidentReportModel', async function (assert) {
			let model = await this.route.model();
			assert.deepEqual(
				model.ticketModel,
				this.ticketModel,
				'Correctly fetches the ticketModel'
			);
			assert.ok(
				model.postIncidentReportModel,
				'Correctly fetches the postIncidentReportModel'
			);
		});

		test('afterModel method works correctly', async function (assert) {
			let transitionToStub = this.sinon.stub(this.route, 'transitionTo');
			let transition = {
				abort: this.sinon.spy(),
			};
			this.route.currentAccount = {
				systemUser: { id: 1 },
			};
			let model = {
				postIncidentReportModel: {
					updatedBy: { get: this.sinon.stub().withArgs('id').returns('1') },
				},
				ticketModel: { displayId: 1 },
			};
			await this.route.afterModel(model, transition);

			assert.ok(transition.abort.calledOnce);
			assert.ok(
				transitionToStub.calledWith(
					'tickets.show.post-incident-report.edit',
					model.ticketModel.displayId
				)
			);
		});
	}
);
