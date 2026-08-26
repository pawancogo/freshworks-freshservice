import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { fileSize } from 'freshservice/helpers/file-size';
import attachmentFixtures from 'freshservice/mirage/fixtures/attachments';
import AttachmentsPage from 'freshservice/tests/pages/components/module-purchase-orders/details/po-attachments'

const MOCK_DATA = {
	purchaseOrderIds: [41],
	fileName: "demo.pdf",
	fileType: "application/pdf",
}

const TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	temp_features: ['attachment_40mb_limit']
};

const TEST_USER = {
	privileges: ['create_and_edit_purchase_orders'],
};

function getUniqueIds(count) {
	return crypto.getRandomValues(new Uint32Array(count));
}

async function renderComponent(thisRef) {
	const purchaseOrder = await thisRef.store.findRecord('purchaseOrder', MOCK_DATA.purchaseOrderIds[0]);

	setProperties(thisRef, { purchaseOrder });
	await render(hbs`<ModulePurchaseOrders::Details::PoAttachments @purchaseOrder={{this.purchaseOrder}}/>`);
}

function generateALocalAttachment() {
	return { ...attachmentFixtures[0], id: getUniqueIds(1)[0] };
}

function generateACloudAttachment() {
	return { ...attachmentFixtures[0], id: getUniqueIds(1)[0], provider: 'google_drive' };
}

module('Integration | Component | module-purchase-orders | details | attachments tab', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		setProperties(this, {
			store: this.owner.lookup('service:store'),
			sinon: getSinonContext(),
		});

		this.server.get('/api/_/purchase_orders/:id/purchase_order_attachments', () => ({
			purchase_order_attachments: {
				attachments: [attachmentFixtures[0]],
				cloud_files: [generateACloudAttachment()],
			},
		}));

		stubCurrentUser(TEST_USER);
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
	});

	test('Should render attachments tab with initial elements', async function (assert) {
		await renderComponent(this);

		assert.ok(AttachmentsPage.isAttachBtnVisible, "Attach button was visible");
		assert.equal(AttachmentsPage.cloudAttachments.length, 1, "Cloud attachments count should match");
		assert.ok(AttachmentsPage.localAttachments.length, 1, "Local attachments count should match");
	});

	test('Should show maximum upload limit for temp_feature attachment_40mb_limit', async function (assert) {
		this.server.get('/api/_/purchase_orders/:id/purchase_order_attachments', () => ({
			purchase_order_attachments: { attachments: [], cloud_files: [] },
		}));

		stubCurrentAccount(TEST_ACCOUNT);
		await renderComponent(this);

		assert.equal(
			AttachmentsPage.attachmentLimitText,
			this.intl.t('fs.purchase_orders.details.attach_limit', { size: 25 }),
			"Attachment Limit message should match",
		)
	});

	test('Should render attachments card properly', async function (assert) {
		await renderComponent(this);

		const firstFile = attachmentFixtures[0];

		const firstLocalFileCard = AttachmentsPage.localAttachments[0];
		const firstCloudFileCard = AttachmentsPage.cloudAttachments[0];

		assert.equal(firstLocalFileCard.filename, firstFile.name, "Local filename should match");
		assert.equal(firstLocalFileCard.filesize, `(${fileSize(firstFile.size)})`, "Local filesize should match");
		assert.equal(firstCloudFileCard.filename, firstFile.name, "Cloud filename should match");
		assert.equal(firstCloudFileCard.provider, this.intl.t('fs.form.attachfile.google_drive'), "Cloud provider name should match");
	});

	test('Should unload data from itilAttachment & cloudFile store on initial load', async function (assert) {
		this.store.pushPayload({ 'itilAttachment': generateALocalAttachment() });
		this.store.pushPayload({ 'cloudFile': generateACloudAttachment() });

		await renderComponent(this);

		assert.equal(AttachmentsPage.localAttachments.length, 1, "Local attachments count should match");
		assert.equal(AttachmentsPage.cloudAttachments.length, 1, "Cloud attachments count should match");
	});

	test('Should be able to delete a local file', async function (assert) {
		const mockRequest = this.sinon.fake();
		this.server.delete('/api/_/itil_attachments/:id', mockRequest);

		await renderComponent(this);

		await AttachmentsPage.localAttachments[0].deleteFile();

		assert.ok(mockRequest.calledOnce, "delete api was called once");
		assert.equal(AttachmentsPage.localAttachments.length, 0, "Local attachments count should be 0");
	});

	test('Should be able to delete a cloud file', async function (assert) {
		const mockRequest = this.sinon.fake();
		this.server.delete('api/_/cloud_files/:id', mockRequest);

		await renderComponent(this);

		await AttachmentsPage.cloudAttachments[0].deleteFile();

		assert.ok(mockRequest.calledOnce, "delete api was called once");
		assert.equal(AttachmentsPage.cloudAttachments.length, 0, "Cloud attachments count should be 0");
	});

	test('Should be able to upload a local file', async function (assert) {
		const newAttachment = generateALocalAttachment();
		const mockRequest1 = this.sinon.fake(() => newAttachment);
		this.server.post('/api/_/itil_attachments', mockRequest1);

		const mockRequest2 = this.sinon.fake();
		this.server.post('/api/_/purchase_orders/:id/attach', mockRequest2);

		await renderComponent(this);

		await AttachmentsPage.addAttachment(MOCK_DATA.fileName, MOCK_DATA.fileType);
		await settled();

		assert.ok(mockRequest1.calledOnce, "itil_attachments api was called once");
		assert.ok(mockRequest2.calledOnce, "PO attach api was called once");
		assert.ok(
			mockRequest2.lastArg.requestBody,
			JSON.stringify({ attachment_id: newAttachment.id }),
			"PO attach api was called with proper request body",
		);
		assert.equal(AttachmentsPage.localAttachments.length, 2, "Attachments count should match");
	});

	test('Should show error flash for po-attach api error', async function (assert) {
		const errorFlash = spyFlashMessage('danger');

		this.server.post('/api/_/itil_attachments', () => generateALocalAttachment());
		this.server.post('/api/_/purchase_orders/:id/attach', {}, 500);

		await renderComponent(this);

		await AttachmentsPage.addAttachment(MOCK_DATA.fileName, MOCK_DATA.fileType);
		await settled();

		assert.ok(errorFlash.calledOnce, "Error flash was called once");
	});
})
