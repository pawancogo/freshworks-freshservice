import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import sinon from 'sinon';
import { ENTITY_TYPE_MAP } from 'freshservice/constants/d42';

module('Integration | Component | app-components | associate-ci-modal', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
        this.setProperties({
            isOpen: true,
            modalTitle: 'Associate Assets',
            onCIAssociate: () => {},
            closeAssetModal: () => {},
            requester: { id: 1, name: 'John Doe' }
        });
	});

	test('should render modal with title', async function (assert) {
		await render(hbs`
			<AppComponents::AssociateCiModal
				@toggleAssetModel={{this.isOpen}}
				@modalTitle={{this.modalTitle}}
				@onCIAssociate={{this.onCIAssociate}}
				@requester={{this.requester}}
				@closeAssetModal={{this.closeAssetModal}}
			/>
		`);

		assert.dom('.associate-asset-modal').exists('Modal should be rendered');
		assert.dom('.title').hasText('Associate Assets', 'Modal title should be displayed');
	});

	// ============ Action Tests ============
	test('updateSelectedIds should call onCIAssociate with mapped entity type', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:app-components/associate-ci-modal').class;
		const component = Object.create(ComponentClass.prototype);
		
		const onCIAssociateStub = sinon.stub();
		Object.defineProperty(component, 'args', { 
			get: () => ({ onCIAssociate: onCIAssociateStub }), 
			enumerable: true, 
			configurable: true 
		});

		// Test with devices
		const deviceIds = ['dev-1', 'dev-2'];
		component.updateSelectedIds.bind(component)(deviceIds, 'devices');
		
		const expectedKey = ENTITY_TYPE_MAP['devices'];
		assert.ok(onCIAssociateStub.calledOnce, 'onCIAssociate called');
		assert.ok(onCIAssociateStub.calledWith(
			{ [expectedKey]: deviceIds },
			2,
			'devices'
		), 'Called with correct payload, count and entityType');

		// Test with services
		onCIAssociateStub.resetHistory();
		const serviceIds = ['svc-1'];
		component.updateSelectedIds.bind(component)(serviceIds, 'services');
		
		const expectedServiceKey = ENTITY_TYPE_MAP['services'];
		assert.ok(onCIAssociateStub.calledWith(
			{ [expectedServiceKey]: serviceIds },
			1,
			'services'
		), 'Works with services entity type');
	});

	test('updateSelectedIds should call onCIAssociate directly when isFromPO is true', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:app-components/associate-ci-modal').class;
		const component = Object.create(ComponentClass.prototype);
		
		const onCIAssociateStub = sinon.stub();
		Object.defineProperty(component, 'args', { 
			get: () => ({ onCIAssociate: onCIAssociateStub, isFromPO: true }), 
			enumerable: true, 
			configurable: true 
		});

		const ids = ['id-1', 'id-2'];
		component.updateSelectedIds.bind(component)(ids, 'devices');
		
		// When isFromPO, should call with ids and entityType directly (not wrapped)
		assert.ok(onCIAssociateStub.calledOnce, 'onCIAssociate called');
		assert.ok(onCIAssociateStub.calledWith(ids, 'devices'), 'Called with raw ids and entityType when isFromPO');
	});

	test('updateSelectedIds should transform ids to rich objects when sendSelectedAsRecord is true', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:app-components/associate-ci-modal').class;
		const component = Object.create(ComponentClass.prototype);
		
		const onCIAssociateStub = sinon.stub();
		Object.defineProperty(component, 'args', { 
			get: () => ({ onCIAssociate: onCIAssociateStub, sendSelectedAsRecord: true }), 
			enumerable: true, 
			configurable: true 
		});

		const ids = [{ id: 1, name: 'Asset 1' }, { id: 2, name: 'Asset 2' }];
		component.updateSelectedIds.bind(component)(ids, 'devices');
		
		const expectedKey = ENTITY_TYPE_MAP['devices'];
		assert.ok(onCIAssociateStub.calledOnce, 'onCIAssociate called');
		
		const callArgs = onCIAssociateStub.firstCall.args;
		assert.equal(callArgs[1], 2, 'Count is correct');
		assert.equal(callArgs[2], 'devices', 'EntityType is correct');
		
		// Verify objects have type added
		const payload = callArgs[0];
		assert.strictEqual(payload[expectedKey][0].type, expectedKey, 'Objects have type property added');
	});

	test('closeAssetModal should call args.closeAssetModal', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:app-components/associate-ci-modal').class;
		const component = Object.create(ComponentClass.prototype);
		
		const closeAssetModalStub = sinon.stub();
		Object.defineProperty(component, 'args', { 
			get: () => ({ closeAssetModal: closeAssetModalStub }), 
			enumerable: true, 
			configurable: true 
		});

		component.closeAssetModal.bind(component)();
		
		assert.ok(closeAssetModalStub.calledOnce, 'closeAssetModal called');
	});

	test('closeAssetModal should handle missing callback gracefully', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:app-components/associate-ci-modal').class;
		const component = Object.create(ComponentClass.prototype);
		
		Object.defineProperty(component, 'args', { 
			get: () => ({}), // No closeAssetModal callback
			enumerable: true, 
			configurable: true 
		});

		// Should not throw
		component.closeAssetModal.bind(component)();
		
		assert.ok(true, 'Does not throw when closeAssetModal is not provided');
	});
});