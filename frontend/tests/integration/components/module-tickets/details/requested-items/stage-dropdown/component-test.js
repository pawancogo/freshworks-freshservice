import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Response from 'ember-cli-mirage/response';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import sinon from 'sinon';

module('Integration | Component | module-tickets/details/requested-items/stage-dropdown', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.sinon = getSinonContext();
		this.store = this.owner.lookup('service:store');
		const ticket = this.store.createRecord('ticket', { id: 1200 });
		this.reqItem = this.store.createRecord('requested-item', {
			id: 'stage-dd-1',
			ticket,
			stage: { id: 1, name: 'Requested' },
		});
	});

	test('changeReqItemStage returns early when onBeforeStageChange blocks', function (assert) {
		const ComponentClass = this.owner.factoryFor(
			'component:module-tickets/details/requested-items/stage-dropdown'
		).class;
		const instance = Object.create(ComponentClass.prototype);
		instance.args = {
			reqItem: this.reqItem,
			isLoaner: false,
			isDocument: false,
			onBeforeStageChange: () => true,
		};
		instance.updateReqStage = { perform: sinon.spy() };

		const closeSpy = sinon.spy();
		instance.changeReqItemStage(4, { actions: { close: closeSpy } });

		assert.ok(closeSpy.calledOnce, 'dropdown close still runs');
		assert.notOk(instance.updateReqStage.perform.called, 'stage update task is skipped when blocked');
	});

	test('changeReqItemStage invokes onBeforeStageChange when a stage is chosen from the dropdown', async function (assert) {
		const onBeforeStageChangeSpy = this.sinon.stub().returns(false);
		this.set('onBeforeStageChangeSpy', onBeforeStageChangeSpy);

		await render(hbs`
			<ModuleTickets::Details::RequestedItems::StageDropdown
				@reqItem={{this.reqItem}}
				@isLoaner={{false}}
				@isDocument={{false}}
				@onBeforeStageChange={{this.onBeforeStageChangeSpy}}
			/>
		`);

		await click('.req-stage-trigger');

		const fulfilledOption = [...document.querySelectorAll('.req-stage-content .basic-dropdown-item, .basic-dropdown-item')].find(
			(el) => el.textContent.trim().toLowerCase().includes('fulfill')
		);
		assert.ok(fulfilledOption, 'Fulfilled option should be present in dropdown');
		await click(fulfilledOption);
		assert.ok(onBeforeStageChangeSpy.calledOnce, 'onBeforeStageChange invoked once');
		assert.strictEqual(
			Number(onBeforeStageChangeSpy.firstCall.args[0]),
			4,
			'Fulfilled stage id is passed (coerce string/number from dropdown)'
		);
	});

	test('selecting Fulfilled runs PATCH, pushPayload, and success flash when not blocked', async function (assert) {
		let patchBody;
		this.server.patch('/api/_/tickets/:ticketId/requested_items/:reqItemId/update_stage', (schema, request) => {
			patchBody = JSON.parse(request.requestBody);
			return {
				requested_item: {
					id: 'stage-dd-1',
					ticket_id: 1200,
					stage: { id: 4, name: 'Fulfilled' },
				},
			};
		});

		const flashMessages = this.owner.lookup('service:flash-messages');
		const successSpy = this.sinon.spy(flashMessages, 'success');

		await render(hbs`
			<ModuleTickets::Details::RequestedItems::StageDropdown
				@reqItem={{this.reqItem}}
				@isLoaner={{false}}
				@isDocument={{false}}
			/>
		`);

		await click('.req-stage-trigger');
		const fulfilledOption = [...document.querySelectorAll('.req-stage-content .basic-dropdown-item')].find((el) =>
			el.textContent.trim().toLowerCase().includes('fulfill')
		);
		assert.ok(fulfilledOption);
		await click(fulfilledOption);

		assert.strictEqual(patchBody.stage, 4, 'PATCH sends selected stage id');
		assert.ok(successSpy.calledOnce, 'success toast after stage update');
		successSpy.restore();
	});

	test('selecting Fulfilled shows danger flash when PATCH fails', async function (assert) {
		this.server.patch('/api/_/tickets/:ticketId/requested_items/:reqItemId/update_stage', () => new Response(500, {}, {}));

		const flashMessages = this.owner.lookup('service:flash-messages');
		const dangerSpy = this.sinon.spy(flashMessages, 'danger');

		await render(hbs`
			<ModuleTickets::Details::RequestedItems::StageDropdown
				@reqItem={{this.reqItem}}
				@isLoaner={{false}}
				@isDocument={{false}}
			/>
		`);

		await click('.req-stage-trigger');
		const fulfilledOption = [...document.querySelectorAll('.req-stage-content .basic-dropdown-item')].find((el) =>
			el.textContent.trim().toLowerCase().includes('fulfill')
		);
		await click(fulfilledOption);

		assert.ok(dangerSpy.calledOnce, 'danger toast on stage update failure');
		dangerSpy.restore();
	});

	test('selecting Cancelled opens remarks modal instead of PATCHing immediately', async function (assert) {
		let patchCount = 0;
		this.server.patch('/api/_/tickets/:ticketId/requested_items/:reqItemId/update_stage', () => {
			patchCount++;
			return {};
		});

		await render(hbs`
			<ModuleTickets::Details::RequestedItems::StageDropdown
				@reqItem={{this.reqItem}}
				@isLoaner={{false}}
				@isDocument={{false}}
			/>
		`);

		await click('.req-stage-trigger');
		const cancelOption = [...document.querySelectorAll('.req-stage-content .basic-dropdown-item')].find((el) =>
			el.textContent.trim().toLowerCase().includes('cancel')
		);
		assert.ok(cancelOption, 'Cancelled stage option present for asset item');
		await click(cancelOption);

		assert.strictEqual(patchCount, 0, 'no PATCH until remarks are submitted');
		assert.dom('.req-stage-cancel-modal').exists('cancel flow opens remarks modal');
	});
});
