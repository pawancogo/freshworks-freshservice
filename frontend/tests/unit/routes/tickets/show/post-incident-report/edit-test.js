import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { t } from 'ember-intl/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { definePropertyWithGetterAndSetter } from '../../../../helpers/post-incident-report';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';

module(
	'Unit | Route | tickets/show/post-incident-report/edit',
	function (hooks) {
		setupTest(hooks);
		setupSinonSandbox(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.route = this.owner.lookup(
				'route:tickets/show/post-incident-report/edit'
			);
			this.currentAccount = this.owner.lookup('service:current-account');
			this.sinon = getSinonContext();
			const ticketMirageModel = this.server.create('ticket', 'withPIR');
			this.ticketModel = await this.store.findRecord(
				'ticket',
				ticketMirageModel.id
			);
			this.ticketModel.set(
				'belongsTo',
				this.sinon.stub().returns({
					load: this.sinon.stub().resolves({}),
				})
			);
			this.route.modelFor = this.sinon.stub().returns(this.ticketModel);
			this.flashMessages = this.owner.lookup('service:flashMessages');
			this.flashMessages.danger = this.sinon.spy();
			this.route.transitionTo = this.sinon.stub();
		});

		test('it exists', function (assert) {
			assert.ok(this.route);
		});

		test('beforeModel redirects if feature not enabled', function (assert) {
			this.currentAccount.set('features', []);
			definePropertyWithGetterAndSetter(this.route, 'ticketModel', {});
			this.route.ticketModel = { isActive: false };
			let transition = { abort: this.sinon.stub() };
			this.route.beforeModel(transition);

			assert.ok(transition.abort.calledOnce, 'Transition aborted');
			assert.ok(
				this.flashMessages.danger.calledOnceWith(t('fs.errors.not_allowed')),
				'flashMessage.danger called on error'
			);
			assert.ok(
				this.route.transitionTo.calledOnceWith('dashboard.index'),
				'Redirected to dashboard.index'
			);
		});

		test('beforeModel redirects if ticket is active', function (assert) {
			this.currentAccount.set('features', ['major_incident']);
			definePropertyWithGetterAndSetter(this.route, 'ticketModel', {});
			this.route.ticketModel = { isActive: true };
			let transition = { abort: this.sinon.stub() };
			this.route.beforeModel(transition);

			assert.ok(transition.abort.calledOnce, 'Transition aborted');
			assert.ok(
				this.flashMessages.danger.calledOnceWith(t('fs.errors.not_allowed')),
				'flashMessage.danger called on error'
			);
			assert.ok(
				this.route.transitionTo.calledOnceWith('dashboard.index'),
				'Redirected to dashboard.index again'
			);
		});

		test('model loads dependencies and returns model data', async function (assert) {
			let result = await this.route.model();
			assert.ok(result.ticketModel, 'ticketModel included in the result');
			assert.ok(
				result.postIncidentReportModel,
				'postIncidentReportModel included in the result'
			);
		});
	}
);
