import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { t } from 'ember-intl/test-support';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { definePropertyWithGetterAndSetter } from '../../../../helpers/post-incident-report';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

const TEST_CURRENT_ACCOUNT = {
	features: ['major_incident']
};

const TEST_ACCOUNT_WITH_FREDDY = {
	features: ['major_incident']
};

const TEST_USER_WITH_PIR = {
	scoped_privileges: { 0: ['freddy_post_incident_report'] },
};

const STUB_CUSTOM_TEMPLATE_ACCOUNT = {
	features: ['major_incident']
};

const STUB_CUSTOM_TEMPLATE_USER = {
	privileges: ['manage_pir_templates']
};


module(
	'Unit | Route | tickets/show/post-incident-report/new',
	function (hooks) {
		setupTest(hooks);
		setupSinonSandbox(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(function () {
			this.store = this.owner.lookup('service:store');
			this.sinon = getSinonContext();
			this.flashMessages = this.owner.lookup('service:flashMessages');
			this.flashMessages.danger = this.sinon.spy();
		});

		hooks.afterEach(function () {
			this.sinon.restore();
		});

		test('it exists', function (assert) {
			this.route = this.owner.lookup(
				'route:tickets/show/post-incident-report/new'
			);
			assert.ok(this.route);
		});

		test('beforeModel redirects', async function (assert) {
			this.route = this.owner.lookup(
				'route:tickets/show/post-incident-report/new'
			);
			let transition = {
				abort: this.sinon.stub(),
			};
			definePropertyWithGetterAndSetter(this.route, 'ticketModel', {});
			this.route.ticketModel = { isActive: false };
			this.route.transitionTo = this.sinon.stub();
			await this.route.beforeModel(transition);

			assert.ok(
				this.flashMessages.danger.calledOnceWith(t('fs.errors.not_allowed')),
				'flashMessage.danger called on error'
			);
			assert.ok(transition.abort.calledOnce, 'transition.abort called');
			assert.ok(
				this.route.transitionTo.calledOnceWith('dashboard.index'),
				'transition to dashboard.index called'
			);
		});

		test('beforeModel redirects to edit page if PIR already exist', async function (assert) {
			stubCurrentAccount(TEST_CURRENT_ACCOUNT);

			this.route = this.owner.lookup(
				'route:tickets/show/post-incident-report/new'
			);
			
			const pirMirageModel = this.server.create('post-incident-report');
			const ticketMirageModel = this.server.create('ticket', {
				status: 4,
				post_incident_report_id: pirMirageModel.id
			});
			let ticketModel = await this.store.findRecord(
				'ticket',
				+ticketMirageModel.id
			);

			// Stub the modelFor method to return the ticketModel
			this.sinon.stub(this.route, 'modelFor').returns(ticketModel);

			let transition = {
				abort: this.sinon.stub(),
			};
			this.route.transitionTo = this.sinon.stub();

			await this.route.beforeModel(transition);

			assert.ok(transition.abort.calledOnce, 'transition.abort called');
			assert.ok(
				this.route.transitionTo.calledOnceWith('tickets.show.post-incident-report.edit', ticketModel.displayId),
				'transition to tickets.show.post-incident-report.edit called'
			);
		});

		test('beforeModel redirects to edit page if pir status is completed', async function (assert) {
			stubCurrentAccount(TEST_ACCOUNT_WITH_FREDDY);
			stubCurrentUser(TEST_USER_WITH_PIR);

			this.route = this.owner.lookup(
				'route:tickets/show/post-incident-report/new'
			);
			
			const ticketMirageModel = this.server.create('ticket', {
				status: 4
			});
			let ticketModel = await this.store.findRecord(
				'ticket',
				ticketMirageModel.id
			);

			// Stub the modelFor method to return the ticketModel
			this.sinon.stub(this.route, 'modelFor').returns(ticketModel);

			let transition = {
				abort: this.sinon.stub(),
			};
			this.route.transitionTo = this.sinon.stub();

			await this.route.beforeModel(transition);

			assert.ok(transition.abort.calledOnce, 'transition.abort called');
			assert.ok(
				this.route.transitionTo.calledOnceWith('tickets.show.post-incident-report.edit', 1),
				'transition to tickets.show.post-incident-report.edit called'
			);
		});

		test('model returns correct postIncidentReportModel and handles errors correctly', async function (assert) {
			this.route = this.owner.lookup(
				'route:tickets/show/post-incident-report/new'
			);
			this.route.store = {
				createRecord: this.sinon.stub().returns({ id: 1 }),
				findAll: this.sinon.stub().returns({ templates: [{template: 1}] })
			};
			const ticketMirageModel = this.server.create('ticket', 'withPIR');
			let ticketModel = await this.store.findRecord(
				'ticket',
				ticketMirageModel.id
			);

			// Stub the modelFor method to return the ticketModel
			this.sinon.stub(this.route, 'modelFor').returns(ticketModel);
			let result = await this.route.model();

			assert.deepEqual(
				result,
				{
					ticketModel: this.route.ticketModel,
					postIncidentReportModel: { id: 1 },
					pirStatus: null
				},
				'model returns the expected object'
			);
		});

		test('Should pass PIR Templates List', async function (assert) {
			stubCurrentAccount(STUB_CUSTOM_TEMPLATE_ACCOUNT);
			stubCurrentUser(STUB_CUSTOM_TEMPLATE_USER);
			this.route = this.owner.lookup(
				'route:tickets/show/post-incident-report/new'
			);
			this.store = this.owner.lookup('service:store');
			const workspace = this.server.create('workspace', { id: 8, template_type: 'it' });
			this.store.pushPayload({ workspace: [workspace] });

			const ticketMirageModel = this.server.create('ticket', { workspace_id: 8 });
			let ticketModel = await this.store.findRecord(
				'ticket',
				ticketMirageModel.id
			);

			this.server.createList('post-incident-report-template', 3, { title: 'pir', state: 1, contentHtml: 'Template' });

			// Stub the modelFor method to return the ticketModel
			this.sinon.stub(this.route, 'modelFor').returns(ticketModel);

			let result = await this.route.model();

			assert.ok(result.postIncidentReportModel.isNew, 'New post incident report model is created');

			assert.equal(result.postIncidentReportModel.contentHtml, '', 'ContentHTML is not filled in route level for flag enabled');

			const loadedPIRTemplates = this.store.peekAll('post-incident-report-template');

			assert.equal(loadedPIRTemplates.length, 3, 'Created 3 post incident report templates got loaded in store');
		});
	}
);
