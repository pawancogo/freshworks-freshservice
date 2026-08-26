import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, settled, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { ITEM_TYPE } from 'freshservice/constants/purchase-orders/new';

const MOCK_PURCHASE_ORDER = {
	id: 123,
	purchaseItems: [
		{ item_id: 'hw-1', item_name: 'Hardware Model 1', item_type: ITEM_TYPE.D42_HARDWARE },
		{ item_id: 'part-1', item_name: 'Part Model 1', item_type: ITEM_TYPE.D42_PART }
	]
};

// Helper to create a mock inventory component instance for direct method testing
function createMockInventoryComponent(owner, { onCloseStub, selectedItemData }) {
	const InventoryModalClass = owner.factoryFor('component:app-components/inventory-selection-modal').class;
	const component = Object.create(InventoryModalClass.prototype);
	
	const args = { purchaseOrder: MOCK_PURCHASE_ORDER, onClose: onCloseStub };
	Object.defineProperty(component, 'args', { get: () => args, enumerable: true, configurable: true });
	
	component.fetch = owner.lookup('service:fetch');
	component.flashMessages = owner.lookup('service:flashMessages');
	component.intl = owner.lookup('service:intl');
	component.selectedItemData = selectedItemData || { id: 'hw-1', typeName: 'HARDWARE' };
	component.isD42AssociateTableModalOpen = true;
	
	return component;
}

module('Integration | Component | app-components | inventory-selection-modal', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.onCloseStub = getSinonContext().stub();
		this.set('purchaseOrder', MOCK_PURCHASE_ORDER);
		this.set('onClose', this.onCloseStub);
		this.set('isOpen', true);
	});

	async function renderComponent() {
		await render(hbs`
			<AppComponents::InventorySelectionModal
				@purchaseOrder={{this.purchaseOrder}}
				@isOpen={{this.isOpen}}
				@onClose={{this.onClose}}
			/>
		`);
	}

	test('should render modal with inventory items', async function (assert) {
		await renderComponent();
		
		assert.dom('[data-test-id="inventory-selection-modal"]').exists('Modal should be rendered');
		assert.dom('[data-test-id="radio-h-hw-1"]').exists('Hardware item radio should exist');
		assert.dom('[data-test-id="radio-p-part-1"]').exists('Part item radio should exist');
	});

	test('should initialize with first item selected', async function (assert) {
		await renderComponent();
		
		assert.dom('[data-test-id="radio-h-hw-1"]').isChecked('First hardware item should be checked');
		assert.dom('[data-test-id="radio-p-part-1"]').isNotChecked('Part item should not be checked initially');
	});

	test('should handle selectItem action when clicking radio', async function (assert) {
		await renderComponent();
		
		await click('[data-test-id="radio-p-part-1"]');
		
		assert.dom('[data-test-id="radio-p-part-1"]').isChecked('Part item should be selected after click');
		assert.dom('[data-test-id="radio-h-hw-1"]').isNotChecked('Hardware item should be unchecked');
	});

	test('should handle handleNextStep and closeModal actions', async function (assert) {
		await renderComponent();
		
		// Test next button
		await click('[data-test-id="modal-submit"]');
		assert.ok(this.onCloseStub.called, 'Should call onClose when next is clicked');

		// Reset and test cancel button
		this.onCloseStub.resetHistory();
		await click('[data-test-id="modal-cancel"]');
		assert.ok(this.onCloseStub.called, 'Should call onClose when cancel is clicked');
	});

	test('should not render items when purchaseOrder is null or missing purchaseItems', async function (assert) {
		this.set('purchaseOrder', null);
		await renderComponent();
		assert.dom('[data-test-id="radio-h-hw-1"]').doesNotExist('Should not render items when purchaseOrder is null');

		this.set('purchaseOrder', { id: 123 });
		await renderComponent();
		assert.dom('[data-test-id="radio-h-hw-1"]').doesNotExist('Should not render items when purchaseItems is missing');
	});

	test('Should open D42 associate modal when clicking next', async function (assert) {
		await renderComponent();
		
		await click('[data-test-id="modal-submit"]');
		
		assert.dom('[data-test-id="inventory-selection-modal"]').exists('Inventory selection modal should be rendered');
		assert.dom('.associate-asset-modal').exists('D42 associate modal should be opened after clicking next');
	});

	test('Should handle handleAssetAssociation for HARDWARE', async function (assert) {
		const successSpy = spyFlashMessage('success');
		const fetchService = this.owner.lookup('service:fetch');
		const fetchStub = getSinonContext().stub(fetchService, 'request').resolves({});
		const onCloseStub = getSinonContext().stub();
		
		const component = createMockInventoryComponent(this.owner, {
			onCloseStub,
			selectedItemData: { id: 'hw-1', typeName: 'HARDWARE' }
		});
		
		await component.handleAssetAssociation.bind(component)(['device-1', 'device-2'], 'HARDWARE');
		await settled();
		
		assert.ok(fetchStub.calledOnce, 'Should call fetch.request');
		const [url, options] = fetchStub.firstCall.args;
		assert.ok(url.includes('/devices?hardware_model_id=hw-1'), 'Should use correct URL for hardware');
		assert.deepEqual(options.body, { device_ids: ['device-1', 'device-2'] }, 'Should send correct payload');
		assert.ok(successSpy.calledOnce, 'Should show success message');
		
		fetchStub.restore();
	});

	test('Should handle handleAssetAssociation for PART', async function (assert) {
		const successSpy = spyFlashMessage('success');
		const fetchService = this.owner.lookup('service:fetch');
		const fetchStub = getSinonContext().stub(fetchService, 'request').resolves({});
		const onCloseStub = getSinonContext().stub();
		
		const component = createMockInventoryComponent(this.owner, {
			onCloseStub,
			selectedItemData: { id: 'part-1', typeName: 'PART' }
		});
		
		await component.handleAssetAssociation.bind(component)(['part-1', 'part-2'], 'PART');
		await settled();
		
		assert.ok(fetchStub.calledOnce, 'Should call fetch.request');
		const [url] = fetchStub.firstCall.args;
		assert.ok(url.includes('/parts?part_model_id=part-1'), 'Should use correct URL for parts');
		assert.ok(successSpy.calledOnce, 'Should show success message');
		assert.ok(onCloseStub.calledOnce, 'Should call onClose');
		
		fetchStub.restore();
	});

	test('Should handle handleAssetAssociation error', async function (assert) {
		const dangerSpy = spyFlashMessage('danger');
		const consoleErrorStub = getSinonContext().stub(console, 'error');
		const fetchService = this.owner.lookup('service:fetch');
		const fetchStub = getSinonContext().stub(fetchService, 'request').rejects(new Error('API Error'));
		const onCloseStub = getSinonContext().stub();
		
		const component = createMockInventoryComponent(this.owner, { onCloseStub });
		
		await component.handleAssetAssociation.bind(component)(['device-1'], 'HARDWARE');
		await settled();
		
		assert.ok(dangerSpy.calledOnce, 'Should show error message');
		assert.ok(consoleErrorStub.calledOnce, 'Should log error');
		assert.ok(onCloseStub.calledOnce, 'Should call onClose even on error');
		
		fetchStub.restore();
		consoleErrorStub.restore();
	});

	test('Should return early if ids is empty in handleAssetAssociation', async function (assert) {
		const fetchService = this.owner.lookup('service:fetch');
		const fetchStub = getSinonContext().stub(fetchService, 'request');
		const onCloseStub = getSinonContext().stub();
		
		const component = createMockInventoryComponent(this.owner, { onCloseStub });
		
		await component.handleAssetAssociation.bind(component)([], 'HARDWARE');
		
		assert.notOk(fetchStub.called, 'Should not call fetch if ids is empty');
		assert.notOk(onCloseStub.called, 'Should not call onClose if ids is empty');
		
		fetchStub.restore();
	});

	test('Should handle closeD42AssociateTableModal action', async function (assert) {
		const onCloseStub = getSinonContext().stub();
		
		const component = createMockInventoryComponent(this.owner, { onCloseStub });
		component.selectedInventoryItem = { id: 'test' };
		
		component.closeD42AssociateTableModal.bind(component)();
		
		assert.notOk(component.isD42AssociateTableModalOpen, 'Should close D42 modal');
		assert.notOk(component.selectedInventoryItem, 'Should clear selected item');
		assert.ok(onCloseStub.calledOnce, 'Should call onClose');
	});
});
