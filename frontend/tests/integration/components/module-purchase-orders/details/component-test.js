import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled, click } from '@ember/test-helpers';
import { setProperties, set } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import {
	PO_TABLE_COLUMNS,
	STATUSCODES,
	CLOSEDSTATUSCODE,
	PARTLY_REC_STATUSCODE,
	CANCELLED_STATUSCODE,
	REJECTED_STATUSCODE,
	ORDERED_STATUSCODE,
	OPEN_STATUSCODE,
	PENDING_APPROVAL_STATUSCODE,
	APPROVED_STATUSCODE,
	RECEIVED_STATUSCODE
} from 'freshservice/constants/purchase-orders/details';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import PurchaseOrderDetailsPage from 'freshservice/tests/pages/components/module-purchase-orders/details/details'
import poUtil from "freshservice/utils/po-utils";
import TimeUtil from 'freshservice/utils/time-util';
import commonUtils from 'freshservice/utils/common';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

const MOCK_DATA = {
	purchaseOrderIds: [41],
	workspaceIds: [8, 11, 9, 12, 23],
	itemColumns: JSON.parse(JSON.stringify(PO_TABLE_COLUMNS)),
}

const TEST_ACCOUNT = {
	currencySymbol: '$',
	isMultiWorkspaceMode: true,
};

const TEST_USER = {
	privileges: ['create_and_edit_purchase_orders', 'delete_purchase_orders'],
	userData: {
		privileged_workspaces: {
			create_and_edit_purchase_orders: MOCK_DATA.workspaceIds,
		},
	},
};

async function renderComponent(thisRef) {
	const purchaseOrder = await thisRef.store.findRecord('purchaseOrder', MOCK_DATA.purchaseOrderIds[0]);
	const purchaseOrderFields = await thisRef.store.findAll('purchaseOrderField');

	setProperties(thisRef, {
		model: { purchaseOrder, purchaseOrderFields },
	});
	await render(hbs`<ModulePurchaseOrders::Details @model={{this.model}}/>`);
}

module('Integration | Component | module-purchase-orders | details | Overview tab', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks, {
		fs:{
			purchase_orders:{
				"vendor_id": "Vendor",
				"currency_code": "Currency",
				"shipping_address": "Shipping address",
				"billing_address": "Billing address",
				"expected_delivery_date": "Expected delivery date",
				"details": {
					"receive_items": "Receive items",
					"associate_items": "Associate items",
					"actions": "Actions"
				},
				"list": {
					"status_map": {
						"cancelled": "Cancelled",
						"ordered": "Ordered"
					}
				}
			}
		}
	});

	hooks.beforeEach(async function () {
		stubCurrentUser(PLAY_GOD_USER);
		setProperties(this, {
			store: this.owner.lookup('service:store'),
			router: this.owner.lookup('service:router'),
			dateTimeFormats: this.owner.lookup('service:date-time-formats'),
			momentService: this.owner.lookup('service:moment'),
			sinon: getSinonContext(),
		});

		this.server.loadFixtures('users');
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
	});

	test('Should render PO details with initial elements', async function (assert) {
		stubCurrentUser();
		await renderComponent(this);

		const { name, createdBy, createdAt } = this.model.purchaseOrder;

		assert.ok(PurchaseOrderDetailsPage.isReceiveItemsBtnVisible, "Receive Items Button should be visible");
		assert.ok(PurchaseOrderDetailsPage.isReceiveItemsBtnDisabled, "Receive Items Button should be disabled");
		assert.ok(PurchaseOrderDetailsPage.isAddToInventoryBtnVisible, "Add to Inventory button should be visible");
		assert.ok(PurchaseOrderDetailsPage.isAddToInventoryBtnDisabled, "Add to Inventory button should be disabled");
		assert.ok(PurchaseOrderDetailsPage.isDownloadPdfBtnVisible, "Download PDF button should be visible");
		assert.notOk(PurchaseOrderDetailsPage.isDownloadPdfBtnDisabled, "Download PDF button should be enabled");
		assert.notOk(PurchaseOrderDetailsPage.actionDropdown, "Action dropdown should not be visible");
		assert.ok(PurchaseOrderDetailsPage.isStatusDropdownVisible, "Status dropdown should be visible");
		assert.ok(PurchaseOrderDetailsPage.isStatusDropdownDisabled, "Status dropdown should be disabled");

		assert.equal(PurchaseOrderDetailsPage.poName, name, "PO name should match");
		assert.equal(
			PurchaseOrderDetailsPage.poCreatedInfo,
			`${this.intl.t('fs.common.created_by')} ${createdBy.get('name')} ${this.intl.t('fs.common.on')} ${TimeUtil.getAbsoluteDateTextWithoutSecs(createdAt, this.momentService, this.dateTimeFormats)}`,
			"Created by texts should match"
		);
		assert.ok(PurchaseOrderDetailsPage.isOverviewTabActive, "PO overview tab should be active");
		assert.equal(
			PurchaseOrderDetailsPage.poDetailsTitle,
			this.intl.t('fs.purchase_orders.add.general_details'),
			"Purchase details title should match",
		);
	});

	test('Should render correct purchase details above items table', async function (assert) {
		await renderComponent(this);

		const { vendor, poCurrency, department, expectedDeliveryDate, shippingAddress, billingAddress, customFields } = this.model.purchaseOrder;
		const EXPECTED_FIELD_DETAILS = [
			{ label: 'Vendor', value: vendor.get('name') },
			{ label: 'Currency', value: poCurrency.get('name') },
			{ label: 'Company', value: department.get('name') },
			{ label: 'Expected delivery date', value: this.momentService.moment(expectedDeliveryDate).format('DD MMM, YYYY') },
			{ label: 'Shipping address', value: shippingAddress },
			{ label: 'Billing address', value: billingAddress },
			{ label: 'Terms And Conditions', value: customFields.terms_and_conditions },
			{ label: 'Count', value: `${customFields.count}` },
			{ label: 'Country', value: this.model.purchaseOrderFields.findBy('name', 'country').choices.findBy('_id', String(customFields.country)).value },
		];
		const renderedFieldDetails = PurchaseOrderDetailsPage.fieldDetails.toArray().reduce((acc, cur) => {
			const { labels, values } = cur;
			acc.push(...labels.map((label, index) => ({ label, value: values[index] })));
			return acc;
		}, []);

		assert.deepEqual(renderedFieldDetails, EXPECTED_FIELD_DETAILS, "PO details above items table should match");
	});

	test('Should render correct headers for items table', async function (assert) {
		await renderComponent(this);
		const currencySymbol = this.model.purchaseOrder.poCurrency.get('symbol');

		//all Visible columns from PO_TABLE_COLUMNS
		const EXPECTED_HEADERS = MOCK_DATA.itemColumns.filter(({ hidden }) => !hidden).map(({ labelKey, valuePath }) => {
			const label = this.intl.t(labelKey);
			return (valuePath === 'cost' || valuePath === 'total_cost') ? `${label} (${currencySymbol})` : label;
		})
		const renderedHeaders = PurchaseOrderDetailsPage.itemTableHeaders.map(({ text }) => text.trim());
		assert.deepEqual(renderedHeaders, EXPECTED_HEADERS, "Table headers should match");
	});

	test('Should render correct data for items table', async function (assert) {
		await renderComponent(this);

		const { item_name, description, cost, quantity, tax_percentage, total_cost } = this.model.purchaseOrder.purchaseItems.firstObject;
		const EXPECTED_FIRST_ROW = [
			item_name,
			description,
			parseFloat(cost).toFixed(2),
			`${quantity}`,
			`${tax_percentage}`,
			parseFloat(total_cost).toFixed(2),
		];
		const renderedFirstRow = PurchaseOrderDetailsPage.itemTableRows[0].cells.map(({ text }) => text.trim());
		assert.deepEqual(renderedFirstRow, EXPECTED_FIRST_ROW, "First item data should match");
	});

	test('Should render amount summary below items table', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		await renderComponent(this);

		const { poCurrency, poConversionRate, purchaseItems, discountPercentage, taxPercentage, shippingCost, totalCost } = this.model.purchaseOrder;
		const subTotal = purchaseItems.reduce((acc, cur) => acc + cur.total_cost, 0);
		const currencySymbol = poCurrency.get('symbol');
		const helpdeskCurrency = poUtil.roundFloat(totalCost / (poConversionRate ? poConversionRate : 1), 2);
		const EXPECTED_FIELD_DETAILS = [
			{ label: `${this.intl.t('fs.purchase_orders.add.sub_total')}(${currencySymbol})`, value: parseFloat(subTotal).toFixed(2) },
			{ label: this.intl.t('fs.purchase_orders.add.discount'), value: `${discountPercentage}` },
			{ label: this.intl.t('fs.purchase_orders.add.tax_rate'), value: `${taxPercentage}` },
			{ label: `${this.intl.t('fs.purchase_orders.add.shipping')}(${currencySymbol})`, value: parseFloat(shippingCost).toFixed(2) },
			{ label: `${this.intl.t('fs.purchase_orders.add.total')}(${currencySymbol})`, value: `${totalCost}` },
			{ label: `${this.intl.t('fs.purchase_orders.helpdesk_currency')}(${TEST_ACCOUNT.currencySymbol})`, value: parseFloat(helpdeskCurrency).toFixed(2) },
		];

		const renderedFieldDetails = PurchaseOrderDetailsPage.itemsAmountSummary.map(({ label, value }) => ({ label, value }));

		assert.deepEqual(renderedFieldDetails, EXPECTED_FIELD_DETAILS, "Overall Amount summary should match");
	});

	test('Should render correct current-status & dropdown options', async function (assert) {
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await PurchaseOrderDetailsPage.openStatusDropdown();

		const selectedStatus = await FormFields.getBasicDropdownSelectedText('po-status-dd');
		assert.equal(
			selectedStatus,
			this.intl.t(STATUSCODES[this.model.purchaseOrder.status].value),
			"Should show correct current status"
		);

		const EXPECTED_OPTIONS = [
			this.intl.t('fs.purchase_orders.list.status_map.cancelled'),
			this.intl.t('fs.purchase_orders.list.status_map.ordered'),
		];
		const renderedOptions = PurchaseOrderDetailsPage.statusOptions.map(option => option.text.trim());
		assert.deepEqual(renderedOptions, EXPECTED_OPTIONS, "Should render correct status options");
	});

	// D42-specific tests
	test('Should enable D42 features when D42 feature flag is enabled', async function (assert) {
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		await renderComponent(this);

		// Verify D42-specific elements are rendered
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownVisible, "D42 Actions dropdown should be visible");
		assert.ok(PurchaseOrderDetailsPage.isD42StatusDropdownVisible, "D42 Status dropdown should be visible");
		assert.notOk(PurchaseOrderDetailsPage.isReceiveItemsBtnVisible, "Receive Items button should be hidden for D42");
		assert.notOk(PurchaseOrderDetailsPage.isAddToInventoryBtnVisible, "Add to Inventory button should be hidden for D42");
	});

	test('Should disable D42 features when D42 feature flag is disabled', async function (assert) {
		// Mock D42 feature flag disabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: () => false
		});
		
		await renderComponent(this);

		// Verify non-D42 elements are rendered
		assert.notOk(PurchaseOrderDetailsPage.isD42ActionsDropdownVisible, "D42 Actions dropdown should not be visible");
		assert.ok(PurchaseOrderDetailsPage.isReceiveItemsBtnVisible, "Receive Items button should be visible for non-D42");
		assert.ok(PurchaseOrderDetailsPage.isAddToInventoryBtnVisible, "Add to Inventory button should be visible for non-D42");
	});

	test('Should disable actions dropdown for specific statuses', async function (assert) {
		// Set workspace for the purchase order
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		// Stub user with required privileges
		stubCurrentUser(TEST_USER);
		
		await renderComponent(this);
		
		// Test with open status (20)
		set(this, 'model.purchaseOrder.status', 20);
		await settled();
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be disabled for open status");

		// Test with pending_approval status (35)
		set(this, 'model.purchaseOrder.status', 35);
		await settled();
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be disabled for pending_approval status");

		// Test with closed status (15)
		set(this, 'model.purchaseOrder.status', 15);
		await settled();
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be disabled for closed status");

		// Test with approved status (5)
		set(this, 'model.purchaseOrder.status', 5);
		await settled();
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be disabled for approved status");

		// Test with cancelled status (10)
		set(this, 'model.purchaseOrder.status', 10);
		await settled();
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be disabled for cancelled status");

		// Test with rejected status (45)
		set(this, 'model.purchaseOrder.status', 45);
		await settled();
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be disabled for rejected status");
	});

	test('Should enable actions dropdown for allowed statuses', async function (assert) {
		// Set workspace for the purchase order
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		// Stub user with required privileges
		stubCurrentUser(TEST_USER);
		
		await renderComponent(this);
		
		// Test with ordered status (25)
		set(this, 'model.purchaseOrder.status', 25);
		await settled();
		assert.notOk(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be enabled for ordered status");

		// Test with partially_received status (30)
		set(this, 'model.purchaseOrder.status', 30);
		
		// Set allowedActions to include associate_inventory for associate_items to be available
		set(this, 'model.purchaseOrder.allowedActions', ['associate_inventory', 'receive_items', 'update']);
		await settled();
		assert.notOk(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be enabled for partially_received status");

		// Test with received status (40)
		set(this, 'model.purchaseOrder.status', 40);
		
		// Set allowedActions to include associate_inventory for associate_items to be available
		set(this, 'model.purchaseOrder.allowedActions', ['associate_inventory', 'update']);
		await settled();
		assert.notOk(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be enabled for received status");
	});

	test('Should show correct actions dropdown options for ordered status', async function (assert) {
		// Set workspace for the purchase order
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		// Stub user with required privileges
		stubCurrentUser(TEST_USER);
		
		await renderComponent(this);
		set(this, 'model.purchaseOrder.status', 25); // ordered
		await settled();
		
		await PurchaseOrderDetailsPage.openD42ActionsDropdown();
		
		const options = PurchaseOrderDetailsPage.d42ActionsDropdownOptions.map(option => option.text);
		assert.deepEqual(options, [this.intl.t('fs.purchase_orders.details.receive_items')], "Should show only receive_items option for ordered status");
	});

	test('Should show correct actions dropdown options for partially_received status', async function (assert) {
		// Set workspace for the purchase order
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		// Stub user with required privileges
		stubCurrentUser(TEST_USER);
		
		await renderComponent(this);
		set(this, 'model.purchaseOrder.status', 30); // partially_received
		
		// Set allowedActions to include associate_inventory for associate_items to be shown
		set(this, 'model.purchaseOrder.allowedActions', ['associate_inventory', 'receive_items', 'update']);
		await settled();
		
		await PurchaseOrderDetailsPage.openD42ActionsDropdown();
		
		const options = PurchaseOrderDetailsPage.d42ActionsDropdownOptions.map(option => option.text);
		assert.deepEqual(options, [
			this.intl.t('fs.purchase_orders.details.receive_items'),
			this.intl.t('fs.purchase_orders.details.associate_items')
		], "Should show receive_items and associate_items options for partially_received status");
	});

	test('Should show correct actions dropdown options for received status', async function (assert) {
		// Set workspace for the purchase order
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		// Stub user with required privileges
		stubCurrentUser(TEST_USER);
		
		await renderComponent(this);
		set(this, 'model.purchaseOrder.status', 40); // received
		
		// Set allowedActions to include associate_inventory for associate_items to be shown
		set(this, 'model.purchaseOrder.allowedActions', ['associate_inventory', 'update']);
		await settled();
		
		await PurchaseOrderDetailsPage.openD42ActionsDropdown();
		
		const options = PurchaseOrderDetailsPage.d42ActionsDropdownOptions.map(option => option.text);
		assert.deepEqual(options, [this.intl.t('fs.purchase_orders.details.associate_items')], "Should show only associate_items option for received status");
	});

	test('Should disable actions dropdown for non-actionable statuses in D42 mode', async function (assert) {
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		// Set workspace for the purchase order
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		
		// Stub user with required privileges
		stubCurrentUser(TEST_USER);
		
		await renderComponent(this);
		set(this, 'model.purchaseOrder.status', OPEN_STATUSCODE); // open - non-actionable status
		await settled();
		
		// Verify the dropdown is disabled when status is not actionable
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownVisible, "Actions dropdown should be visible");
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be disabled for non-actionable status");
	});

	test('Should handle associate_items action click and modal open/close', async function (assert) {
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		// Set workspace for the purchase order
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		
		// Stub user with required privileges
		stubCurrentUser(TEST_USER);
		
		await renderComponent(this);
		set(this, 'model.purchaseOrder.status', 30); // partially_received
		
		// Set allowedActions to include associate_inventory for associate_items to be available
		set(this, 'model.purchaseOrder.allowedActions', ['associate_inventory', 'receive_items', 'update']);
		await settled();
		
		await PurchaseOrderDetailsPage.openD42ActionsDropdown();
		await PurchaseOrderDetailsPage.clickD42ActionOption('associate_items');
		await settled();
		
		assert.dom('[data-test-id="inventory-selection-modal"]').exists('Inventory selection modal should open');
		
		await click('[data-test-id="modal-cancel"]');
		
		assert.dom('[data-test-id="inventory-selection-modal"]').doesNotExist('Inventory selection modal should close');
	});

	test('Should handle associate_inventory action in isAssetAssociationEnabled', async function (assert) {
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		// Set workspace for the purchase order
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		
		// Stub user with required privileges
		stubCurrentUser(TEST_USER);
		
		await renderComponent(this);
		
		// Test case 1: associate_inventory action is present
		set(this, 'model.purchaseOrder.allowedActions', ['associate_inventory', 'update', 'status_update']);
		set(this, 'model.purchaseOrder.status', 30); // partially_received
		await settled();
		
		// With associate_inventory action, isAssetAssociationEnabled should return true
		// This should allow associate_items to be shown
		await PurchaseOrderDetailsPage.openD42ActionsDropdown();
		
		const options = PurchaseOrderDetailsPage.d42ActionsDropdownOptions.map(option => option.text);
		assert.ok(
			options.includes(this.intl.t('fs.purchase_orders.details.associate_items')),
			"Should show associate_items when associate_inventory action is present"
		);
		
		// Test case 2: associate_inventory action is not present
		set(this, 'model.purchaseOrder.allowedActions', ['update', 'status_update']);
		await settled();
		
		// Without associate_inventory action, isAssetAssociationEnabled should return false
		// This should hide associate_items
		await PurchaseOrderDetailsPage.openD42ActionsDropdown();
		
		const optionsWithoutAssociate = PurchaseOrderDetailsPage.d42ActionsDropdownOptions.map(option => option.text);
		assert.notOk(
			optionsWithoutAssociate.includes(this.intl.t('fs.purchase_orders.details.associate_items')),
			"Should not show associate_items when associate_inventory action is not present"
		);
		
		// Test case 3: allowedActions is null/undefined
		set(this, 'model.purchaseOrder.allowedActions', null);
		await settled();
		
		// With null allowedActions, isAssetAssociationEnabled should return false
		await PurchaseOrderDetailsPage.openD42ActionsDropdown();
		
		const optionsWithNull = PurchaseOrderDetailsPage.d42ActionsDropdownOptions.map(option => option.text);
		assert.notOk(
			optionsWithNull.includes(this.intl.t('fs.purchase_orders.details.associate_items')),
			"Should not show associate_items when allowedActions is null"
		);
	});

	test('Should hide associate_items when associate_inventory action is not present', async function (assert) {
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		// Set workspace for the purchase order
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		
		// Stub user with required privileges
		stubCurrentUser(TEST_USER);
		
		await renderComponent(this);
		
		// Set purchase items with hardware/parts (not software)
		const hardwareItems = [
			{ item_name: 'Hardware 1', item_type: 11, description: 'Test hardware 1' },
			{ item_name: 'Part 1', item_type: 12, description: 'Test part 1' }
		];
		set(this, 'model.purchaseOrder.purchaseItems', hardwareItems);
		
		// Set status to received (where associate_items would normally show)
		set(this, 'model.purchaseOrder.status', 40);
		
		// Test case 1: No associate_inventory action
		set(this, 'model.purchaseOrder.allowedActions', ['update', 'status_update']);
		await settled();
		
		// Check that associate_items is hidden when associate_inventory action is not present
		await PurchaseOrderDetailsPage.openD42ActionsDropdown();
		const options = PurchaseOrderDetailsPage.d42ActionsDropdownOptions.map(option => option.text);
		assert.notOk(
			options.includes(this.intl.t('fs.purchase_orders.details.associate_items')),
			"Should not show associate_items when associate_inventory action is not present"
		);
		
		// Test case 2: With associate_inventory action
		set(this, 'model.purchaseOrder.allowedActions', ['associate_inventory', 'update', 'status_update']);
		await settled();
		
		// Check that associate_items is shown when associate_inventory action is present
		await PurchaseOrderDetailsPage.openD42ActionsDropdown();
		const optionsWithAssociate = PurchaseOrderDetailsPage.d42ActionsDropdownOptions.map(option => option.text);
		assert.ok(
			optionsWithAssociate.includes(this.intl.t('fs.purchase_orders.details.associate_items')),
			"Should show associate_items when associate_inventory action is present"
		);
	});

	test('Should show associate_items when associate_inventory action is present', async function (assert) {
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		// Set workspace for the purchase order
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		
		// Stub user with required privileges
		stubCurrentUser(TEST_USER);
		
		await renderComponent(this);
		
		// Set mixed purchase items (hardware + software)
		const mixedItems = [
			{ item_name: 'Hardware 1', item_type: 11, description: 'Test hardware 1' },
			{ item_name: 'Software 1', item_type: 13, description: 'Test software 1' }
		];
		set(this, 'model.purchaseOrder.purchaseItems', mixedItems);
		
		// Set status to received to show associate_items option
		set(this, 'model.purchaseOrder.status', 40);
		
		// Set associate_inventory action to be present
		set(this, 'model.purchaseOrder.allowedActions', ['associate_inventory', 'update', 'status_update']);
		await settled();
		
		await PurchaseOrderDetailsPage.openD42ActionsDropdown();
		
		// With associate_inventory action present, associate_items should be shown
		const options = PurchaseOrderDetailsPage.d42ActionsDropdownOptions.map(option => option.text);
		assert.ok(
			options.includes(this.intl.t('fs.purchase_orders.details.associate_items')),
			"Should show associate_items when associate_inventory action is present"
		);
	});

	test('Should handle associate item action click without data', async function (assert) {
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		// Set workspace for the purchase order
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		
		// Stub user with required privileges
		stubCurrentUser(TEST_USER);
		
		await renderComponent(this);
		
		// Set status to received to show associate_items option
		set(this, 'model.purchaseOrder.status', 40);
		
		// Set allowedActions to include associate_inventory for associate_items to be available
		set(this, 'model.purchaseOrder.allowedActions', ['associate_inventory', 'update']);
		await settled();
		
		await PurchaseOrderDetailsPage.openD42ActionsDropdown();
		await PurchaseOrderDetailsPage.clickD42ActionOption('associate_items');
		
		assert.ok(true, "Associate items action should be handled without error");
	});

	test('Should trigger receive items modal when receive_items action is clicked', async function (assert) {
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		// Set workspace for the purchase order
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		
		// Stub user with required privileges
		stubCurrentUser(TEST_USER);
		
		await renderComponent(this);
		set(this, 'model.purchaseOrder.status', 25); // ordered
		await settled();
		
		// Verify the actions dropdown is enabled and visible
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownVisible, "D42 Actions dropdown should be visible");
		assert.notOk(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "D42 Actions dropdown should be enabled");
		
		await PurchaseOrderDetailsPage.openD42ActionsDropdown();
		
		// Verify there are options in the dropdown
		assert.ok(PurchaseOrderDetailsPage.d42ActionsDropdownOptions.length > 0, "Should have dropdown options");
		
		await PurchaseOrderDetailsPage.clickD42ActionOption('receive_items');
		await settled();
		
		assert.ok(PurchaseOrderDetailsPage.isD42ReceiveFlowModalVisible, "D42 ReceiveFlow modal should be visible");
	});

	test('Should show readonly status instead of dropdown, if current-status-code is any of closed/partially_received/cancelled/rejected', async function (assert) {
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		assert.ok(PurchaseOrderDetailsPage.isStatusDropdownVisible, "Status dropdown should be visible");

		set(this, 'model.purchaseOrder.status', CLOSEDSTATUSCODE);
		await settled();
		assert.notOk(PurchaseOrderDetailsPage.isStatusDropdownVisible, "Status dropdown should not be visible for closed status");
		assert.equal(
			PurchaseOrderDetailsPage.readOnlyStatus,
			this.intl.t(STATUSCODES[this.model.purchaseOrder.status].value),
			"Read only status should match for closed status"
		);

		set(this, 'model.purchaseOrder.status', PARTLY_REC_STATUSCODE);
		await settled();
		assert.notOk(PurchaseOrderDetailsPage.isStatusDropdownVisible, "Status dropdown should not be visible for partially_received status");
		assert.equal(
			PurchaseOrderDetailsPage.readOnlyStatus,
			this.intl.t(STATUSCODES[this.model.purchaseOrder.status].value),
			"Read only status should match for partially_received status"
		);

		set(this, 'model.purchaseOrder.status', CANCELLED_STATUSCODE);
		await settled();
		assert.notOk(PurchaseOrderDetailsPage.isStatusDropdownVisible, "Status dropdown should not be visible for cancelled status");
		assert.equal(
			PurchaseOrderDetailsPage.readOnlyStatus,
			this.intl.t(STATUSCODES[this.model.purchaseOrder.status].value),
			"Read only status should match for cancelled status"
		);

		set(this, 'model.purchaseOrder.status', REJECTED_STATUSCODE);
		await settled();
		assert.notOk(PurchaseOrderDetailsPage.isStatusDropdownVisible, "Status dropdown should not be visible for rejected status");
		assert.equal(
			PurchaseOrderDetailsPage.readOnlyStatus,
			this.intl.t(STATUSCODES[this.model.purchaseOrder.status].value),
			"Read only status should match for rejected status"
		);
	});

	test('Should show receivedVsOrdered & pending column in items table, when status is changed to Ordered', async function (assert) {
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		const orderedText = this.intl.t('fs.purchase_orders.list.status_map.ordered');
		await FormFields.selectBasicDropdown('po-status-dd', orderedText);
		set(this, 'model.purchaseOrder.status', ORDERED_STATUSCODE);
		await settled();
		const selectedStatus = await FormFields.getBasicDropdownSelectedText('po-status-dd');
		assert.equal(
			selectedStatus,
			orderedText,
			"Should show selected status as ordered"
		);

		const { received, quantity } = this.model.purchaseOrder.purchaseItems.firstObject;

		const EXPECTED_RECEIVED_VS_ORDERED_VALUE = `${received} / ${quantity}`;
		const renderedReceivedVsOrderedValue = PurchaseOrderDetailsPage.receivedVsOrderedCellValue[0];
		assert.equal(
			renderedReceivedVsOrderedValue,
			EXPECTED_RECEIVED_VS_ORDERED_VALUE,
			"Received vs Ordered cell value should match",
		);

		const EXPECTED_PENDING_VALUE = quantity - received;
		const renderedPendingValue = PurchaseOrderDetailsPage.pendingCelValue[0];
		assert.equal(
			renderedPendingValue,
			EXPECTED_PENDING_VALUE,
			"Pending cell value should match",
		);
	});

	test('Should show flash error, if status update api gives error', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		this.server.post('/api/_/purchase_orders/status', {}, 500);

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		const orderedText = this.intl.t('fs.purchase_orders.list.status_map.ordered');
		await FormFields.selectBasicDropdown('po-status-dd', orderedText);

		assert.ok(errorFlash.calledOnce);
	});

	test('Should get new approvals if status is changed to cancelled', async function (assert) {
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		const cancelledText = this.intl.t('fs.purchase_orders.list.status_map.cancelled');
		await FormFields.selectBasicDropdown('po-status-dd', cancelledText);
		set(this, 'model.purchaseOrder.status', CANCELLED_STATUSCODE);
		await settled();

		assert.equal(
			PurchaseOrderDetailsPage.readOnlyStatus,
			this.intl.t(STATUSCODES[CANCELLED_STATUSCODE].value),
			"Read only status should be cancelled",
		);
	});

	test('Should close PO after confirmation, if status is changes to closed', async function (assert) {
		const successFlash = spyFlashMessage('success');

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		set(this, 'model.purchaseOrder.allowedStatus', [CLOSEDSTATUSCODE]);

		const closedText = this.intl.t('fs.purchase_orders.list.status_map.closed');
		await FormFields.selectBasicDropdown('po-status-dd', closedText);
		set(this, 'model.purchaseOrder.status', CLOSEDSTATUSCODE);

		assert.ok(PurchaseOrderDetailsPage.closePOModal.isVisible, "Close PO modal should be visible");
		assert.equal(
			PurchaseOrderDetailsPage.closePOModal.title,
			this.intl.t('fs.purchase_orders.details.close_title'),
			"Modal title should match"
		);
		assert.equal(
			PurchaseOrderDetailsPage.closePOModal.body,
			this.intl.t('fs.purchase_orders.details.close_msg'),
			"Modal body message should match",
		);

		await PurchaseOrderDetailsPage.closePOModal.clickClose();
		assert.ok(successFlash.calledOnce, "Should show success flash after proceed to confirmation");
	});

	test('Should open legacyUrl in new tab, if user/vendor name is clicked', async function (assert) {
		this.sinon.stub(commonUtils, 'openUrl');
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		const { createdBy, vendorId } = this.model.purchaseOrder;

		await PurchaseOrderDetailsPage.clickUsername();
		assert.deepEqual(
			commonUtils.openUrl.getCall(0).args,
			['users', createdBy.get('id'), true],
			"Should open legacyUrl on user name click"
		);

		await PurchaseOrderDetailsPage.clickVendorName();
		assert.deepEqual(
			commonUtils.openUrl.getCall(1).args,
			['vendors', `${vendorId}`, true],
			"Should open legacyUrl on vendor name click"
		);
	});

	test('Should show confirmation modal on delete PO click', async function (assert) {
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		assert.notOk(PurchaseOrderDetailsPage.deletePoModal.isVisible, "Delete PO modal should not be visible");

		const deleteOptionText = this.intl.t('fs.form.button.delete');
		await FormFields.selectBasicDropdown('po-action-dd', deleteOptionText);

		assert.ok(PurchaseOrderDetailsPage.deletePoModal.isVisible, "Delete PO modal should be visible, after delete click");
		assert.equal(
			PurchaseOrderDetailsPage.deletePoModal.title,
			this.intl.t('fs.purchase_orders.delete_title'),
			"Should show proper modal title",
		);
		assert.equal(
			PurchaseOrderDetailsPage.deletePoModal.body,
			this.intl.t('fs.purchase_orders.delete_msg'),
			"Should show proper modal body",
		);
	});

	test('Should delete PO successfully after confirmation', async function (assert) {
		this.sinon.stub(this.router, 'transitionTo');
		const successFlash = spyFlashMessage('success');
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		//click delete & confirm
		const deleteOptionText = this.intl.t('fs.form.button.delete');
		await FormFields.selectBasicDropdown('po-action-dd', deleteOptionText);
		await PurchaseOrderDetailsPage.deletePoModal.clickDelete();

		assert.ok(
			successFlash.calledOnceWithExactly(this.intl.t('fs.purchase_orders.deleted')),
			"Success flash should be called once with proper deleted message"
		);

		assert.ok(
			this.router.transitionTo.calledWithMatch('purchase_orders.index'),
			"Should call transitionTo with proper arguments"
		);
	});

	test('Should show error flash if delete api gives error', async function (assert) {
		this.server.delete('/api/_/purchase_orders/:id', {}, 500);

		this.sinon.stub(this.router, 'transitionTo');
		const errorFlash = spyFlashMessage('danger');
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		//click delete & confirm
		const deleteOptionText = this.intl.t('fs.form.button.delete');
		await FormFields.selectBasicDropdown('po-action-dd', deleteOptionText);
		await PurchaseOrderDetailsPage.deletePoModal.clickDelete();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should sort items table on quantity header click', async function (assert) {
		await renderComponent(this);

		assert.equal(
			PurchaseOrderDetailsPage.itemTableRows[0].cells[0].text,
			this.model.purchaseOrder.purchaseItems.firstObject.item_name,
			"Should render the purchase items in provided sequence"
		);

		//click quantity column header
		const quantityColumnHeaderText = this.intl.t('fs.purchase_orders.details.quantity');
		await PurchaseOrderDetailsPage.itemTableHeaders
			.findOne((elem) => elem.text.trim() === quantityColumnHeaderText)
			.click();

		assert.equal(
			PurchaseOrderDetailsPage.itemTableRows[0].cells[0].text,
			this.model.purchaseOrder.purchaseItems.lastObject.item_name,
			"Should render the purchase items sorted"
		);
	});

	test('Should render workspace related elements', async function (assert) {
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		await this.store.findRecord('workspace', MOCK_DATA.workspaceIds[0]);
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		await renderComponent(this);

		await PurchaseOrderDetailsPage.openActionDropdown();
		const actionOptions = PurchaseOrderDetailsPage.actionDropdownOptions.map((elem) => elem.text.trim());
		assert.ok(
			actionOptions.includes(this.intl.t('fs.form.button.move')),
			"Action dropdown should include move workspace option",
		);

		const EXPECTED_WORKSPACE_INFO = { label: this.intl.t('fs.common.workspace'), name: this.model.purchaseOrder.workspace.get('name') };
		const renderedWorkspaceInfo = { label: PurchaseOrderDetailsPage.workspaceLabel, name: PurchaseOrderDetailsPage.workspaceName };
		assert.deepEqual(renderedWorkspaceInfo, EXPECTED_WORKSPACE_INFO, "Workspace label & name beside status dropdown should match");
	});

	test('Should show move workspace model properly', async function (assert) {
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		await this.store.findRecord('workspace', MOCK_DATA.workspaceIds[0]);
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		await renderComponent(this);

		assert.notOk(PurchaseOrderDetailsPage.poWorkspaceModal.isVisible, "Move workspace model shouldn't be visible");

		//click move workspace
		await FormFields.selectBasicDropdown('po-action-dd', this.intl.t('fs.form.button.move'));

		assert.ok(PurchaseOrderDetailsPage.poWorkspaceModal.isVisible, "Move workspace model should be visible");
		assert.equal(
			PurchaseOrderDetailsPage.poWorkspaceModal.title,
			this.intl.t('fs.purchase_orders.details.move_purchase_order'),
			"Modal title should match",
		);
		assert.ok(
			PurchaseOrderDetailsPage.poWorkspaceModal.isWorkspaceDropdownVisible,
			"Workspace dropdown should be visible",
		);
	});

	test('Should move PO to workspace successfully', async function (assert) {
		const successFlash = spyFlashMessage('success');
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		await this.store.findRecord('workspace', MOCK_DATA.workspaceIds[0]);
		const selectedWorkspace = await this.store.findRecord('workspace', MOCK_DATA.workspaceIds[1]);
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		await renderComponent(this);

		//click move workspace
		await FormFields.selectBasicDropdown('po-action-dd', this.intl.t('fs.form.button.move'));
		await FormFields.selectSingle('workspaceId', 0);
		await PurchaseOrderDetailsPage.poWorkspaceModal.clickMoveWorkspaceBtn();

		assert.ok(
			successFlash.calledOnceWithExactly(this.intl.t('fs.purchase_orders.updated')),
			"success flash should be called once"
		);
		assert.equal(
			PurchaseOrderDetailsPage.workspaceName,
			selectedWorkspace.get('name'),
			"Selected workspace should be updated within UI",
		)
	});

	test('Should show error flash for move workspace action api', async function (assert) {
		this.server.put('/api/_/purchase_orders/:id', {}, 500);
		const errorFlash = spyFlashMessage('danger');
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		await this.store.findRecord('workspace', MOCK_DATA.workspaceIds[0]);

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		//click move workspace
		await FormFields.selectBasicDropdown('po-action-dd', this.intl.t('fs.form.button.move'));
		await FormFields.selectSingle('workspaceId', 0);
		await PurchaseOrderDetailsPage.poWorkspaceModal.clickMoveWorkspaceBtn();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should test D42 receive flow modal open and close via actions dropdown', async function (assert) {
		// Mock the API call to ensure successful submission
		const showRoute = this.owner.lookup('route:purchase_orders.show');
		this.sinon.stub(showRoute, 'refresh');
		const mockRequest = this.sinon.fake(() => ({
			purchase_order: this.server.db.purchaseOrders[0],
			meta: { actions: [] },
		}));
		this.server.patch('/api/_/purchase_orders/:id/receive', mockRequest);

		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		stubCurrentUser(TEST_USER);

		await renderComponent(this);
		// Set status to ordered (25) so "Receive items" action is available
		set(this, 'model.purchaseOrder.status', 25);
		await settled();

		// Click on Actions dropdown and select "Receive items"
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownVisible, "D42 Actions dropdown should be visible");
		await PurchaseOrderDetailsPage.openD42ActionsDropdown();

		await PurchaseOrderDetailsPage.clickD42ActionOption('receive_items');
		assert.ok(PurchaseOrderDetailsPage.isD42ReceiveFlowModalVisible, "D42 receive flow modal should open");

		// Close the modal by clicking the close button to test handleReceiveModalToggle
		await PurchaseOrderDetailsPage.closeD42ReceiveFlowModal();
		assert.notOk(PurchaseOrderDetailsPage.isD42ReceiveFlowModalVisible, "D42 receive flow modal should close when close button is clicked");
	});

	test('Should disable status dropdown for closed status in D42 mode', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		stubCurrentUser(TEST_USER);

		await renderComponent(this);
		set(this, 'model.purchaseOrder.status', CLOSEDSTATUSCODE);
		await settled();

		assert.ok(PurchaseOrderDetailsPage.isStatusDropdownVisible, "Status dropdown should be visible");
		assert.ok(PurchaseOrderDetailsPage.isStatusDropdownDisabled, "Status dropdown should be disabled for closed status");
	});

	test('Should disable status dropdown for cancelled status in D42 mode', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		stubCurrentUser(TEST_USER);

		await renderComponent(this);
		set(this, 'model.purchaseOrder.status', CANCELLED_STATUSCODE);
		await settled();

		assert.ok(PurchaseOrderDetailsPage.isStatusDropdownVisible, "Status dropdown should be visible");
		assert.ok(PurchaseOrderDetailsPage.isStatusDropdownDisabled, "Status dropdown should be disabled for cancelled status");
	});

	test('Should disable status dropdown for rejected status in D42 mode', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		stubCurrentUser(TEST_USER);

		await renderComponent(this);
		set(this, 'model.purchaseOrder.status', REJECTED_STATUSCODE);
		await settled();

		assert.ok(PurchaseOrderDetailsPage.isStatusDropdownVisible, "Status dropdown should be visible");
		assert.ok(PurchaseOrderDetailsPage.isStatusDropdownDisabled, "Status dropdown should be disabled for rejected status");
	});

	test('Should enable status dropdown for active statuses in D42 mode', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		stubCurrentUser(TEST_USER);

		await renderComponent(this);
		set(this, 'model.purchaseOrder.status', ORDERED_STATUSCODE);
		await settled();

		assert.ok(PurchaseOrderDetailsPage.isStatusDropdownVisible, "Status dropdown should be visible");
		assert.notOk(PurchaseOrderDetailsPage.isStatusDropdownDisabled, "Status dropdown should be enabled for ordered status");
	});

	// UI tests for actions dropdown disabled state - covers shouldShowActionsDropdown logic
	test('Actions dropdown should be enabled for actionable statuses (tests shouldShowActionsDropdown logic)', async function (assert) {
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		// Set workspace for the purchase order
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		
		// Stub user with required privileges
		stubCurrentUser(TEST_USER);
		
		await renderComponent(this);
		
		// Test ORDERED_STATUSCODE (25) - should enable dropdown
		set(this, 'model.purchaseOrder.status', ORDERED_STATUSCODE);
		await settled();
		
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownVisible, "Actions dropdown should be visible for ordered status");
		assert.notOk(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be enabled for ordered status (shouldShowActionsDropdown should return true)");

		// Test PARTLY_REC_STATUSCODE (30) - should enable dropdown
		set(this, 'model.purchaseOrder.status', PARTLY_REC_STATUSCODE);
		
		// Set allowedActions to include associate_inventory for associate_items to be available
		set(this, 'model.purchaseOrder.allowedActions', ['associate_inventory', 'receive_items', 'update']);
		await settled();
		
		assert.notOk(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be enabled for partly received status (shouldShowActionsDropdown should return true)");

		// Test RECEIVED_STATUSCODE (40) - should enable dropdown
		set(this, 'model.purchaseOrder.status', RECEIVED_STATUSCODE);
		
		// Set allowedActions to include associate_inventory for associate_items to be available
		set(this, 'model.purchaseOrder.allowedActions', ['associate_inventory', 'update']);
		await settled();
		
		assert.notOk(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be enabled for received status (shouldShowActionsDropdown should return true)");
	});

	test('Actions dropdown should be disabled for non-actionable statuses (tests shouldShowActionsDropdown logic)', async function (assert) {
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		// Set workspace for the purchase order
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		
		// Stub user with required privileges
		stubCurrentUser(TEST_USER);
		
		await renderComponent(this);

		// Test OPEN_STATUSCODE (20) - should disable dropdown
		set(this, 'model.purchaseOrder.status', OPEN_STATUSCODE);
		await settled();
		
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownVisible, "Actions dropdown should be visible for open status");
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be disabled for open status (shouldShowActionsDropdown should return false)");

		// Test PENDING_APPROVAL_STATUSCODE (35) - should disable dropdown
		set(this, 'model.purchaseOrder.status', PENDING_APPROVAL_STATUSCODE);
		await settled();
		
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be disabled for pending approval status (shouldShowActionsDropdown should return false)");

		// Test CLOSEDSTATUSCODE (15) - should disable dropdown
		set(this, 'model.purchaseOrder.status', CLOSEDSTATUSCODE);
		await settled();
		
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be disabled for closed status (shouldShowActionsDropdown should return false)");

		// Test CANCELLED_STATUSCODE (10) - should disable dropdown
		set(this, 'model.purchaseOrder.status', CANCELLED_STATUSCODE);
		await settled();
		
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be disabled for cancelled status (shouldShowActionsDropdown should return false)");

		// Test REJECTED_STATUSCODE (45) - should disable dropdown
		set(this, 'model.purchaseOrder.status', REJECTED_STATUSCODE);
		await settled();
		
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be disabled for rejected status (shouldShowActionsDropdown should return false)");

		// Test APPROVED_STATUSCODE (5) - should disable dropdown
		set(this, 'model.purchaseOrder.status', APPROVED_STATUSCODE);
		await settled();
		
		assert.ok(PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled, "Actions dropdown should be disabled for approved status (shouldShowActionsDropdown should return false)");
	});

	test('Actions dropdown UI state changes correctly across all status codes (comprehensive test for shouldShowActionsDropdown)', async function (assert) {
		assert.expect(9);
		// Mock D42 feature flag enabled
		stubCurrentAccount({
			...TEST_ACCOUNT,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		
		// Set workspace for the purchase order
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });
		
		// Stub user with required privileges
		stubCurrentUser(TEST_USER);
		
		await renderComponent(this);
		
		// Array of test status codes with expected UI behavior
		const testStatusCodes = [
			{ code: ORDERED_STATUSCODE, shouldBeEnabled: true, name: "Ordered" },
			{ code: PARTLY_REC_STATUSCODE, shouldBeEnabled: true, name: "Partly Received" },
			{ code: RECEIVED_STATUSCODE, shouldBeEnabled: true, name: "Received" },
			{ code: OPEN_STATUSCODE, shouldBeEnabled: false, name: "Open" },
			{ code: PENDING_APPROVAL_STATUSCODE, shouldBeEnabled: false, name: "Pending Approval" },
			{ code: CLOSEDSTATUSCODE, shouldBeEnabled: false, name: "Closed" },
			{ code: CANCELLED_STATUSCODE, shouldBeEnabled: false, name: "Cancelled" },
			{ code: REJECTED_STATUSCODE, shouldBeEnabled: false, name: "Rejected" },
			{ code: APPROVED_STATUSCODE, shouldBeEnabled: false, name: "Approved" }
		];

		for (const testCase of testStatusCodes) {
			// Set allowedActions for statuses that need associate_inventory action BEFORE setting status
			if (testCase.code === PARTLY_REC_STATUSCODE) {
				set(this, 'model.purchaseOrder.allowedActions', ['associate_inventory', 'receive_items', 'update']);
			} else if (testCase.code === RECEIVED_STATUSCODE) {
				set(this, 'model.purchaseOrder.allowedActions', ['associate_inventory', 'update']);
			} else {
				// For other statuses, set minimal allowedActions or leave empty
				set(this, 'model.purchaseOrder.allowedActions', ['update']);
			}
			
			set(this, 'model.purchaseOrder.status', testCase.code);
			await settled();
			
			const uiIsDisabled = PurchaseOrderDetailsPage.isD42ActionsDropdownDisabled;
			const expectedDisabledState = !testCase.shouldBeEnabled;
			
			assert.equal(
				uiIsDisabled, 
				expectedDisabledState, 
				`Actions dropdown should be ${testCase.shouldBeEnabled ? 'enabled' : 'disabled'} for ${testCase.name} status (${testCase.code}) - this tests shouldShowActionsDropdown logic`
			);
		}
	});

})
