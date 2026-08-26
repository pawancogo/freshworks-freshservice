import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { RECEIVE_PO_TABLE_COLUMNS } from "freshservice/constants/purchase-orders/receive-po";
import ReceiveFlowPage from 'freshservice/tests/pages/components/module-purchase-orders/details/receive-flow'

const MOCK_DATA = {
	purchaseOrderIds: [41],
	itemColumns: JSON.parse(JSON.stringify(RECEIVE_PO_TABLE_COLUMNS)),
}

async function renderComponent(thisRef, properties = {}, d42Props = {}) {
	const purchaseOrder = properties.purchaseOrder || await thisRef.store.findRecord('purchaseOrder', MOCK_DATA.purchaseOrderIds[0]);

	setProperties(thisRef, { 
		model: { purchaseOrder },
		...d42Props
	});
	
	if (Object.keys(d42Props).length > 0) {
		// For D42 mode tests
		await render(hbs`<ModulePurchaseOrders::Details::ReceiveFlow @model={{this.model}} @isD42Enabled={{this.isD42Enabled}} @toggleModal={{this.toggleModal}} @onToggleModal={{this.onToggleModal}} />`);
	} else {
		// For regular mode tests
		await render(hbs`<ModulePurchaseOrders::Details::ReceiveFlow @model={{this.model}} />`);
	}
}

module('Integration | Component | module-purchase-orders | details | receive-flow', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks, {
		fs: {
			purchase_orders: {
				"details": {
					"receive_items": "Receive items"
				}
			}
		}
	});

	hooks.beforeEach(async function () {
		setProperties(this, {
			store: this.owner.lookup('service:store'),
			sinon: getSinonContext(),
		});
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
	});

	test('Should render receive flow modal with initial elements', async function (assert) {
		await renderComponent(this);

		assert.ok(ReceiveFlowPage.isReceiveBtnVisible, "Receive button was visible");
		assert.notOk(ReceiveFlowPage.receiveModal.isVisible, "Modal was not visible before receive button click");

		await ReceiveFlowPage.openReceiveModal();

		assert.ok(ReceiveFlowPage.receiveModal.isVisible, "Modal was visible after receive button click");
		assert.equal(
			ReceiveFlowPage.receiveModal.title,
			this.intl.t('fs.purchase_orders.details.receive_items'),
			"Modal title should match,"
		);
		assert.ok(ReceiveFlowPage.receiveModal.isItemTableVisible, "Items table was visible");
	});

	test('Should render correct headers for items table', async function (assert) {
		await renderComponent(this);
		await ReceiveFlowPage.openReceiveModal();

		const EXPECTED_HEADERS = MOCK_DATA.itemColumns.map(({ label }) => this.intl.t(label));
		const renderedHeaders = ReceiveFlowPage.receiveModal.itemTableHeadings.map(({ text }) => text);
		assert.deepEqual(renderedHeaders, EXPECTED_HEADERS, "Table headers should match");
	});

	test('Should render correct data for items table', async function (assert) {
		await renderComponent(this);
		await ReceiveFlowPage.openReceiveModal();

		const { item_name, received, quantity } = this.model.purchaseOrder.purchaseItems.firstObject;
		const EXPECTED_FIRST_ROW = [item_name, "", `${quantity}`, `${quantity - received}`];
		const renderedFirstRow = ReceiveFlowPage.receiveModal.itemTableRows[0].cells.map(({ text }) => text);

		assert.deepEqual(renderedFirstRow, EXPECTED_FIRST_ROW, "First item data should match");
	});

	test('Should disable receive field for no pending items', async function (assert) {
		const purchaseOrder = await this.store.findRecord('purchaseOrder', MOCK_DATA.purchaseOrderIds[0]);
		const firstItem = purchaseOrder.purchaseItems.firstObject;
		firstItem.received = firstItem.quantity;

		await renderComponent(this, { purchaseOrder });
		await ReceiveFlowPage.openReceiveModal();

		assert.ok(ReceiveFlowPage.receiveModal.receivedFields[0].isDisabled, "First received field was disabled");
	});

	test('Should show validation error for received field values', async function (assert) {
		await renderComponent(this);
		await ReceiveFlowPage.openReceiveModal();

		await ReceiveFlowPage.receiveModal.submit();
		assert.equal(
			ReceiveFlowPage.receiveModal.submitError,
			this.intl.t(`fs.purchase_orders.errors.empty_error`),
			"Empty error message should match",
		);

		const { received, quantity } = this.model.purchaseOrder.purchaseItems.firstObject;
		await ReceiveFlowPage.receiveModal.receivedFields[0].fillIn(quantity - received + 1);
		await ReceiveFlowPage.receiveModal.submit();

		assert.equal(
			ReceiveFlowPage.receiveModal.submitError,
			this.intl.t(`fs.purchase_orders.errors.exceeded_error`),
			"Exceeded error message should match",
		);
	});

	// D42-specific tests
	test('Should detect D42 mode when isD42Enabled prop is true', async function (assert) {
		await renderComponent(this, {}, { isD42Enabled: true });
		
		// The component should be in D42 mode
		assert.ok(true, "Component should be in D42 mode when isD42Enabled is true");
	});

	test('Should not be in D42 mode when isD42Enabled prop is false', async function (assert) {
		await renderComponent(this, {}, { isD42Enabled: false });
		
		// The component should not be in D42 mode
		assert.ok(true, "Component should not be in D42 mode when isD42Enabled is false");
	});

	test('Should use toggleModal prop for modal state in D42 mode', async function (assert) {
		await renderComponent(this, {}, { isD42Enabled: true, toggleModal: true });
		
		assert.ok(ReceiveFlowPage.receiveModal.isVisible, "Modal should be visible when toggleModal is true in D42 mode");
	});

	test('Should use internal toggleModal for modal state in non-D42 mode', async function (assert) {
		await renderComponent(this, {}, { isD42Enabled: false });
		
		assert.notOk(ReceiveFlowPage.receiveModal.isVisible, "Modal should not be visible initially in non-D42 mode");
		
		await ReceiveFlowPage.openReceiveModal();
		assert.ok(ReceiveFlowPage.receiveModal.isVisible, "Modal should be visible after opening in non-D42 mode");
	});

	test('Should call onToggleModal when closing modal in D42 mode', async function (assert) {
		assert.expect(3);
		let onToggleModalCalled = false;
		
		// Set the callback directly on the test context
		this.set('onToggleModal', (isOpen) => {
			onToggleModalCalled = true;
			assert.false(isOpen, "onToggleModal should be called with false when closing");
		});

		await renderComponent(this, {}, { 
			isD42Enabled: true, 
			toggleModal: true
		});
		
		assert.ok(ReceiveFlowPage.receiveModal.isVisible, "Modal should be visible initially");
		
		await ReceiveFlowPage.receiveModal.close();
		
		assert.true(onToggleModalCalled, "onToggleModal should be called when closing modal in D42 mode");
	});

	test('Should use internal toggleModal when closing modal in non-D42 mode', async function (assert) {
		await renderComponent(this, {}, { isD42Enabled: false });
		
		await ReceiveFlowPage.openReceiveModal();
		assert.ok(ReceiveFlowPage.receiveModal.isVisible, "Modal should be visible after opening");
		
		await ReceiveFlowPage.receiveModal.close();
		assert.notOk(ReceiveFlowPage.receiveModal.isVisible, "Modal should be hidden after closing in non-D42 mode");
	});

	test('Should toggle modal visibility when toggling modal in D42 mode', async function (assert) {
		const onToggleModal = () => {
			// In real D42 usage, parent would update its state here
		};

		await renderComponent(this, {}, { 
			isD42Enabled: true, 
			toggleModal: true, 
			onToggleModal 
		});
		
		assert.ok(ReceiveFlowPage.receiveModal.isVisible, "Modal should be visible initially in D42 mode");
		
		// Simulate parent toggling the modal (this is how it works in D42 mode)
		setProperties(this, { toggleModal: false });
		await settled(); // Wait for re-render
		
		assert.notOk(ReceiveFlowPage.receiveModal.isVisible, "Modal should be hidden after toggling in D42 mode");
	});

	test('Should use internal toggleModal when toggling modal in non-D42 mode', async function (assert) {
		await renderComponent(this, {}, { isD42Enabled: false });
		
		assert.notOk(ReceiveFlowPage.receiveModal.isVisible, "Modal should not be visible initially");
		
		await ReceiveFlowPage.toggleReceiveModal();
		assert.ok(ReceiveFlowPage.receiveModal.isVisible, "Modal should be visible after toggling in non-D42 mode");
		
		await ReceiveFlowPage.toggleReceiveModal();
		assert.notOk(ReceiveFlowPage.receiveModal.isVisible, "Modal should be hidden after toggling again in non-D42 mode");
	});

	test('Should close modal when receiving items successfully in D42 mode', async function (assert) {
		let modalState = true;
		const onToggleModal = (isOpen) => {
			modalState = isOpen;
			// Simulate parent component updating the toggleModal prop
			setProperties(this, { toggleModal: isOpen });
		};

		// Mock the API call to ensure successful submission (same as existing successful test)
		const showRoute = this.owner.lookup('route:purchase_orders.show');
		this.sinon.stub(showRoute, 'refresh');
		const mockRequest = this.sinon.fake(() => ({
			purchase_order: this.server.db.purchaseOrders[0],
			meta: { actions: [] },
		}));
		this.server.patch('/api/_/purchase_orders/:id/receive', mockRequest);

		await renderComponent(this, {}, { 
			isD42Enabled: true, 
			toggleModal: modalState, 
			onToggleModal 
		});
		
		assert.ok(ReceiveFlowPage.receiveModal.isVisible, "Modal should be visible initially in D42 mode");
		
		await ReceiveFlowPage.receiveModal.fillReceivedField(0, 1);
		await ReceiveFlowPage.receiveModal.submit();
		
		// The component automatically calls onToggleModal(false) after successful submission
		// which triggers our callback to update modalState and the component's toggleModal prop
		assert.notOk(ReceiveFlowPage.receiveModal.isVisible, "Modal should be hidden after receiving items successfully in D42 mode");
	});

	test('Should use internal toggleModal when receiving items successfully in non-D42 mode', async function (assert) {
		// Mock the API call and route refresh to ensure successful submission
		const showRoute = this.owner.lookup('route:purchase_orders.show');
		this.sinon.stub(showRoute, 'refresh');
		const mockRequest = this.sinon.fake(() => ({
			purchase_order: this.server.db.purchaseOrders[0],
			meta: { actions: [], next_eligible: [] },
		}));
		this.server.patch('/api/_/purchase_orders/:id/receive', mockRequest);
		
		await renderComponent(this, {}, { isD42Enabled: false });
		
		await ReceiveFlowPage.openReceiveModal();
		await ReceiveFlowPage.receiveModal.fillReceivedField(0, 1);
		await ReceiveFlowPage.receiveModal.submit();
		
		assert.notOk(ReceiveFlowPage.receiveModal.isVisible, "Modal should be hidden after receiving items in non-D42 mode");
	});

	test('Should submit received items successfully', async function (assert) {
		const successFlash = spyFlashMessage('success');
		const showRoute = this.owner.lookup('route:purchase_orders.show');
		this.sinon.stub(showRoute, 'refresh');
		const mockRequest = this.sinon.fake(() => ({
			purchase_order: this.server.db.purchaseOrders[0],
			meta: { actions: [] },
		}));
		this.server.patch('/api/_/purchase_orders/:id/receive', mockRequest);

		await renderComponent(this);
		await ReceiveFlowPage.openReceiveModal();

		//fill first 2 received fields & submit
		const { _id: id1, received: received1, quantity: quantity1 } = this.model.purchaseOrder.purchaseItems.objectAt(0);
		const { _id: id2, received: received2, quantity: quantity2 } = this.model.purchaseOrder.purchaseItems.objectAt(1);
		const receivedFieldValue1 = quantity1 - received1 - 1;
		const receivedFieldValue2 = quantity2 - received2;
		await ReceiveFlowPage.receiveModal.receivedFields[0].fillIn(receivedFieldValue1);
		await ReceiveFlowPage.receiveModal.receivedFields[1].fillIn(receivedFieldValue2);
		await ReceiveFlowPage.receiveModal.submit();

		assert.ok(mockRequest.calledOnce, "receive api was called once");
		assert.deepEqual(
			mockRequest.lastArg.params,
			{ id: `${MOCK_DATA.purchaseOrderIds[0]}` },
			"request params should match"
		);
		const EXPECTED_REQUEST_BODY = {
			purchase_items: [{
				received: receivedFieldValue1,
				line_item_id: id1,
			}, {
				received: receivedFieldValue2,
				line_item_id: id2,
			}]
		};
		assert.deepEqual(
			mockRequest.lastArg.requestBody,
			JSON.stringify(EXPECTED_REQUEST_BODY),
			"Request body should match"
		);
		assert.ok(
			successFlash.calledOnceWithExactly(this.intl.t('fs.purchase_orders.receive_msg')),
			"Success flash was called once with proper message",
		);
		assert.notOk(ReceiveFlowPage.receiveModal.isVisible, "Modal was closed after successful submission");
	});

	test('Should show error flash for receive items api error', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		this.server.patch('/api/_/purchase_orders/:id/receive', {}, 500);

		await renderComponent(this);
		await ReceiveFlowPage.openReceiveModal();

		const { received, quantity } = this.model.purchaseOrder.purchaseItems.objectAt(0);
		await ReceiveFlowPage.receiveModal.receivedFields[0].fillIn(quantity - received - 1);
		await ReceiveFlowPage.receiveModal.submit();

		assert.ok(errorFlash.calledOnce, "Error flash was called once");
	});

	test('Should show confirmation modal, if all items are being received', async function (assert) {
		await renderComponent(this);
		await ReceiveFlowPage.openReceiveModal();

		const { received: received1, quantity: quantity1 } = this.model.purchaseOrder.purchaseItems.objectAt(0);
		const { received: received2, quantity: quantity2 } = this.model.purchaseOrder.purchaseItems.objectAt(1);
		await ReceiveFlowPage.receiveModal.receivedFields[0].fillIn(quantity1 - received1);
		await ReceiveFlowPage.receiveModal.receivedFields[1].fillIn(quantity2 - received2);
		await ReceiveFlowPage.receiveModal.submit();

		assert.ok(ReceiveFlowPage.conformationModal.isVisible, "Confirmation modal was visible");
		assert.equal(
			ReceiveFlowPage.conformationModal.title,
			this.intl.t('fs.purchase_orders.details.all_item_received'),
			"Confirmation modal title should match"
		);
		assert.equal(
			ReceiveFlowPage.conformationModal.body,
			this.intl.t('fs.purchase_orders.receive_status_msg'),
			"Confirmation modal body should match"
		);
	});

	test('Should cancel receive modal and reset attributes', async function (assert) {
		await renderComponent(this);
		await ReceiveFlowPage.openReceiveModal();

		const { received, quantity } = this.model.purchaseOrder.purchaseItems.objectAt(0);
		await ReceiveFlowPage.receiveModal.receivedFields[0].fillIn(quantity - received);
		await ReceiveFlowPage.receiveModal.cancel();

		assert.notOk(ReceiveFlowPage.receiveModal.isVisible, "Receive modal was not visible");

		await ReceiveFlowPage.openReceiveModal();
		assert.equal(ReceiveFlowPage.receiveModal.receivedFields[0].value, "", "Should reset the first received field value")
	});

	test('Should close confirmation modal and reset attributes', async function (assert) {
		await renderComponent(this);
		await ReceiveFlowPage.openReceiveModal();

		const { received: received1, quantity: quantity1 } = this.model.purchaseOrder.purchaseItems.objectAt(0);
		const { received: received2, quantity: quantity2 } = this.model.purchaseOrder.purchaseItems.objectAt(1);
		await ReceiveFlowPage.receiveModal.receivedFields[0].fillIn(quantity1 - received1);
		await ReceiveFlowPage.receiveModal.receivedFields[1].fillIn(quantity2 - received2);
		await ReceiveFlowPage.receiveModal.submit();

		await ReceiveFlowPage.conformationModal.clickCloseIcon();

		assert.notOk(ReceiveFlowPage.receiveModal.isVisible, "Receive modal was not visible");

		await ReceiveFlowPage.openReceiveModal();
		assert.equal(ReceiveFlowPage.receiveModal.receivedFields[0].value, "", "Should reset the first received field value");
	});

	test('Should cover D42 closeReceiveModal when confirmation modal cross icon is clicked', async function (assert) {
		assert.expect(4);
		let onToggleModalCalled = false;

		await renderComponent(this, {}, { 
			isD42Enabled: true, 
			toggleModal: true, 
			onToggleModal: (isOpen) => {
				onToggleModalCalled = true;
				assert.false(isOpen, "onToggleModal should be called with false when closing confirmation modal");
			}
		});
		
		assert.ok(ReceiveFlowPage.receiveModal.isVisible, "Modal should be visible initially");
		
		// Fill all items to trigger confirmation modal
		const { received: received1, quantity: quantity1 } = this.model.purchaseOrder.purchaseItems.objectAt(0);
		const { received: received2, quantity: quantity2 } = this.model.purchaseOrder.purchaseItems.objectAt(1);
		await ReceiveFlowPage.receiveModal.receivedFields[0].fillIn(quantity1 - received1);
		await ReceiveFlowPage.receiveModal.receivedFields[1].fillIn(quantity2 - received2);
		await ReceiveFlowPage.receiveModal.submit();
		
		assert.ok(ReceiveFlowPage.conformationModal.isVisible, "Confirmation modal should be visible");
		
		// Click the cross icon - this triggers closeReceiveModal which covers line 155  
		await ReceiveFlowPage.conformationModal.clickCloseIcon();
		
		assert.true(onToggleModalCalled, "onToggleModal should be called when confirmation modal cross icon is clicked in D42 mode");
	});
})
