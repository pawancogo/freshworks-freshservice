import { test, module, skip } from 'qunit';
import { setupTest } from 'ember-qunit';
import { AAR_STOP_MESSAGES } from 'freshservice/constants/tickets/details-auto-refresh';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

import NOTIFICATIONS from 'freshservice/tests/data/mock-rts-notifications-for-entity-details';
import { AAR_PROP_PANE_ATTRS } from 'freshservice/constants/tickets/details-auto-refresh';

module('Unit | Services | sockets/advanced-auto-refresh', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		const AdvancedAutoRefreshService = this.owner.factoryFor('service:sockets.advanced-auto-refresh');
		this.service = AdvancedAutoRefreshService.create();
	});

	async function wait(timeout = 500) {
		return new Promise((resolve) => {
			setTimeout(resolve, timeout);
		});
	}


	test('[AAR]: resetUpdates function should work as expected', async function (assert) {
		let setInitialValues = () => {
			this.service.terminated = true;
			this.service.context = { module: 'ticket' , id: 1};
			this.service.fieldsUpdated = { status: { value: 3, updatedBy: "Agent1" } };
		}

		const store = this.owner.lookup('service:store');
		store.pushPayload({'ticket':{id: 1}});
		
		setInitialValues();
		this.service.resetUpdates(); // reset without onSubmit

		assert.deepEqual(this.service.fieldsUpdated, {}, `fieldsUpdated is reset as expected`);
		assert.notOk(this.service.terminated, `terminated is reset as expected`);

		setInitialValues();
		this.service.resetUpdates(true); // reset with onSubmit

		assert.deepEqual(this.service.fieldsUpdated, {}, `fieldsUpdated is reset as expected`);
		assert.ok(this.service.terminated, `terminated is not reset as expected`);
	});

	test('[AAR]: resetContext should work as expected', async function (assert) {
		this.service.context = { module: 'ticket' };
		this.service.resetContext();

		assert.deepEqual(this.service.context, {}, `context is reset as expected`);
	});

	test('[AAR]: cached updates should get applied on tab focus', async function(assert) {
		const updatedFields = { status: { value: 3, updatedBy: "Agent1" } };
		const store = this.owner.lookup('service:store');

		this.service.moduleFieldsService = {ticketFormFields:[]}
		store.pushPayload({'ticket':{id: 1}});

		this.service.fieldsUpdatedCache = updatedFields;
		this.service.storePayloadCache = { id: 1, status: 3 };
		this.service.context = { module: 'ticket' , id: 1};
		this.service.storeChangesYetToPush = true;
		
		this.service._onFocusListener();

		assert.deepEqual(this.service.fieldsUpdated, updatedFields, 'fieldsUpdated synced with fieldsUpdatedCache');
		assert.equal(this.service.model.status, updatedFields.status.value, 'model updated with storePayloadCache');
	});

	test('[AAR]: cached updates should get skipped if store changes already pushed', async function(assert) {
		const updatedFields = { status: { value: 3, updatedBy: "Agent1" } };

		this.service.fieldsUpdatedCache = updatedFields;
		this.service.storePayloadCache = { id: 1, status: 3 };
		this.service.context = { module: 'ticket' , id: 1};

		this.service.storeChangesYetToPush = false;

		this.service._onFocusListener();

		assert.notEqual(this.service.model?.status, updatedFields.status.value, 'model not updated with storePayloadCache');
	});

	test('[AAR]: trigger timer should set timer value as expected', async function(assert) {
		this.service.context = { options: { delay:3000 }};

		this.service._triggerTimer();

		assert.equal(this.service.timer, '3', 'timer initially set to 3');

		await wait(3001);

		assert.equal(this.service.timer, '0', 'timer finally set to 0');
	});

	// skipping this test as suggested by arch
	skip('[AAR]: We should throw flash message and terminate AAR when there are too many frequent updates', async function(assert) {
		const frequencyThreshold = 3;
		const intl = this.owner.lookup('service:intl');
		const warningFlashMessageSpy = spyFlashMessage('warning');
		const msg = JSON.parse(NOTIFICATIONS.ticket_default_props_user_update.msg);
		const mockRtsPayload = JSON.parse(msg.payload);
		const store = this.owner.lookup('service:store');

		store.pushPayload({'ticket':{id: 1}});

		this.service.moduleFieldsService = {ticketFormFields:[]}
		this.service.context = { 
			module: 'ticket',
			id: 1, 
			options: { 
				delay: 500,
				stopAttrs: [],
				propPaneAttrs: AAR_PROP_PANE_ATTRS,
				accessControlAttrs: [],
				stopMessages: AAR_STOP_MESSAGES(intl),
			}
		};

		for(let i = 0; i <= frequencyThreshold; i++) {
			this.service.triggerNotification(mockRtsPayload);
			await wait(700);
		}

		assert.ok(this.service.terminated, 'AAR terminated as expected');
		assert.ok(warningFlashMessageSpy.calledOnce, 'toaster message shown');
	});
});
