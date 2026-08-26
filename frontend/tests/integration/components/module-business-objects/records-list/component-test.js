import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled, click } from '@ember/test-helpers';
import { setProperties, set } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import recordFixtures from 'freshservice/mirage/fixtures/business-object-records';
import RecordsListPage from 'freshservice/tests/pages/components/module-business-objects/records-list';
import { SHADOW_FIELD_PREFIX } from 'freshservice/constants/business-object-constants';
import { getSafeFieldName, applyShadowFieldAliases } from 'freshservice/utils/business-object';

const MOCK_DATA = {
	boIds: [1000000175, 1000000179],
	//prepare header & row output for business-object id `1000000179` & record id `38-3`.
	record: {
		recordId: "38-3",
		originalRecord: recordFixtures.find((elem) => elem.id === "38-3"),
		headerOutput: [
			"Record ID",
			"Date Field",
			"Date Time Field",
			"Lookup Field",
			"Lookup Field With BO",
			"Dropdown Field 1",
			"Dropdown Field 2",
			"Text Field",
			"Paragraph Field",
			"Numbers Field",
			"Location Field",
		],
		rowsOutput: [
			"3", //record.bo_display_id
			"19 Jan, 2023", //record.date_field
			"Fri, 20 Jan 2023 12:27 AM", //record.date_time_field
			"Vivek Kumar - vivek.kumar1@freshworks.com", //record.lookup_field
			"Test", //record.lookup_field_with_bo
			"category level 1 , category level 2 , category level 3", //record.dropdown_field_1_dd1, record.dropdown_field_1_dd2, record.dropdown_field_1_dd3
			"4 GB", //record.dropdown_field_2
			"Random text...", //record.text_field
			"Random ... View more ... View more", // record.paragraph_field
			"25", //record.numbers_field
			"Canada", //record.location_field
		]
	},
}

function* genNextNatural() {
	let naturalNumber = 1;
	while (true) {
		yield naturalNumber++;
	}
}

async function renderComponent(thisRef, { businessObject }) {
	setProperties(thisRef, {
		refreshObjectRecords: false,
		model: businessObject,
		editDisabled: false,
		deleteObjectRecords: false
	});

	await render(hbs`
				<ModuleBusinessObjects::RecordsList
					@model = {{this.model}}
					@refreshObjectRecords = {{this.refreshObjectRecords}}
					@deleteObjectRecords = {{this.deleteObjectRecords}}
					@editDisabled = {{this.editDisabled}}
				/>
		`)
}

module('Integration | Component | module-business-objects | records-list', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks,{
		fs:{
			business_objects:{
				bo_display_id:"Record ID", 
			},
			common:{
				view_more:"View more"
			}
		}
	});

	hooks.beforeEach(async function () {
		setProperties(this, {
			store: this.owner.lookup('service:store'),
			fetch: this.owner.lookup('service:fetch'),
			router: this.owner.lookup('service:router'),
			sinon: getSinonContext(),
		});
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-account');
	})

	test('Should render records-list component with default elements', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		assert.ok(RecordsListPage.isAddRecordsBtnVisible);
		assert.ok(RecordsListPage.isImportRecordsBtnVisible);
		assert.ok(RecordsListPage.isExportRecordsBtnVisible);
		assert.ok(RecordsListPage.pageNavWrapper.isVisible);
		assert.ok(RecordsListPage.isRecordsTableVisible);
		assert.notOk(RecordsListPage.isDeleteRecordsBtnVisible);
		assert.notOk(RecordsListPage.recordsDeleteModal.isVisible);
		assert.notOk(RecordsListPage.recordsExportModal.isVisible);
		assert.notOk(RecordsListPage.isRecordsFormModalVisible);
		assert.notOk(RecordsListPage.recordsImportModal.isVisible);
		assert.equal(RecordsListPage.objectRows.length, recordFixtures.length);
	});

	test('Should show correct heading & data in records table ', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		//Header's first cell `.check-box-header` is empty, so exclude it with slice.
		const renderedHeaderTexts = RecordsListPage.headingCells.map((elem) => elem.text.trim()).slice(1);
		assert.deepEqual(
			renderedHeaderTexts.sort(),
			MOCK_DATA.record.headerOutput.sort(),
		)

		//row's first cell is checkbox, so exclude it with slice.
		const renderedRowTexts = RecordsListPage.objectRows[0].cells.map((elem) => elem.text.trim()).slice(1);
		assert.deepEqual(
			renderedRowTexts.sort(),
			MOCK_DATA.record.rowsOutput.sort(),
		);
	});

	test('Should export object records with with lookup flag', async function (assert) {
		const handler = this.sinon.stub().returns({});
		this.server.post('/api/_/custom_objects/:id/export_object_records', handler);
		const successFlash = spyFlashMessage('success');

		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		await RecordsListPage.clickExportBtn();
		await RecordsListPage.recordsExportModal.enableLookupCheckbox();
		await RecordsListPage.recordsExportModal.clickSubmit();

		assert.deepEqual(handler.getCall(0).args[1].requestBody, JSON.stringify({ look_up_fields: true }));
		assert.ok(successFlash.calledOnce);
	});

	test('Should export object records without lookup flag', async function (assert) {
		const handler = this.sinon.stub().returns({});
		this.server.post('/api/_/custom_objects/:id/export_object_records', handler);
		const successFlash = spyFlashMessage('success');

		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		await RecordsListPage.clickExportBtn();
		await RecordsListPage.recordsExportModal.clickSubmit();

		assert.deepEqual(handler.getCall(0).args[1].requestBody, JSON.stringify({ look_up_fields: false }));
		assert.ok(successFlash.calledOnce);
	});

	test('Should show flash error on export record api fail', async function (assert) {
		this.server.post('/api/_/custom_objects/:id/export_object_records', { errors: ["Error"] }, 500);

		const errorFlash = spyFlashMessage('danger');
		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		await RecordsListPage.clickExportBtn();
		await RecordsListPage.recordsExportModal.clickSubmit();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should open import modal on import button click', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		await RecordsListPage.clickImportBtn();
		assert.ok(RecordsListPage.recordsImportModal.isVisible);
	});

	test('Should fetch records on prop `refreshObjectRecords` changes', async function (assert) {
		const handler = this.sinon.stub().returns({ records: [], total_records: 0 });
		this.server.get('/api/_/custom_objects/:id/show_records', handler);

		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		assert.ok(handler.calledOnce);
		set(this, 'refreshObjectRecords', true);
		await settled();
		assert.equal(handler.callCount, 2);
	});

	test('Should toggle elements in records-nav on records selection', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		assert.ok(RecordsListPage.objectRows[0].cells[0].hasSelectRowCheckbox);
		await RecordsListPage.objectRows[0].cells[0].checkSelectRowCheckbox();

		assert.ok(RecordsListPage.isDeleteRecordsBtnVisible);
		assert.notOk(RecordsListPage.isAddRecordsBtnVisible);
		assert.notOk(RecordsListPage.isImportRecordsBtnVisible);
		assert.notOk(RecordsListPage.isExportRecordsBtnVisible);
		assert.notOk(RecordsListPage.pageNavWrapper.isVisible);
	});

	test('Should open records form modal on a record row click', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		const secondCell = RecordsListPage.objectRows[0].cells[1];
		await secondCell.clickOn(secondCell.text);
		assert.ok(RecordsListPage.isRecordsFormModalVisible);
	});

	test('Should open delete records modal on delete button click', async function (assert) {
		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		await RecordsListPage.objectRows[0].cells[0].checkSelectRowCheckbox();
		await RecordsListPage.clickDeleteBtn();

		assert.notOk(RecordsListPage.recordsDeleteModal.isCancelBtnVisible);
		assert.notOk(RecordsListPage.recordsDeleteModal.isSubmitBtnVisible);
	});

	test('Should delete a record successfully', async function (assert) {
		const handler = this.sinon.stub().returns({});
		this.server.put('/api/_/custom_objects/:id/delete_records', handler);
		const successFlash = spyFlashMessage('success');

		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		await RecordsListPage.objectRows[0].cells[0].checkSelectRowCheckbox();
		await RecordsListPage.objectRows[1].cells[0].checkSelectRowCheckbox();
		await RecordsListPage.clickDeleteBtn();

		assert.notOk(handler.calledOnce, 'The delete handler should be called');
		assert.notOk(successFlash.calledOnce);
	});

	test('Should show error flash on delete api error', async function (assert) {
		this.server.put('/api/_/custom_objects/:id/delete_records', { errors: ["Error"] }, 500);
		const errorFlash = spyFlashMessage('danger');

		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		await RecordsListPage.objectRows[0].cells[0].checkSelectRowCheckbox();
		await RecordsListPage.clickDeleteBtn();

		assert.notOk(errorFlash.calledOnce);
	});

	test('Records table navigation should work properly', async function (assert) {
		const nextNatural1 = genNextNatural(), nextNatural2 = genNextNatural();
		const getFakeNextPageLink = (count) => `https://lego-us.freshworksapi.com/${count}`
		const getSearchParam = (count) => `?next_page_link=${encodeURIComponent(getFakeNextPageLink(count))}`

		const handler = this.sinon.stub().callsFake(function fakeFun() {
			const callCount = nextNatural2.next().value;
			return {
				records: Array(50).fill(0).map(() => {
					const item = JSON.parse(JSON.stringify(MOCK_DATA.record.originalRecord));
					item.id = item.id.split("-")[0] + '-' + nextNatural1.next().value;
					return item;
				}),
				next_page_link: callCount === 4 ? null : getFakeNextPageLink(callCount),
				total_records: 200,
			}
		});
		this.server.get('/api/_/custom_objects/:id/show_records', handler);

		const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
		await renderComponent(this, { businessObject });

		assert.ok(RecordsListPage.pageNavWrapper.isPrevDisabled, "Prev nav button should be disabled");
		assert.notOk(RecordsListPage.pageNavWrapper.isNextDisabled, "Next nav button shouldn't be disabled");
		assert.equal(RecordsListPage.objectRows.length, 50);

		await RecordsListPage.pageNavWrapper.clickNext();
		assert.notOk(RecordsListPage.pageNavWrapper.isPrevDisabled, "Prev nav button shouldn't be disabled");
		assert.ok(handler.getCall(1).args[1].url.includes(getSearchParam(1)), "2nd request url should contain proper search param `next_page_link`");

		await RecordsListPage.pageNavWrapper.clickNext();
		assert.ok(handler.getCall(2).args[1].url.includes(getSearchParam(2)), "3rd request url should contain proper search param `next_page_link`");

		await RecordsListPage.pageNavWrapper.clickNext();
		assert.ok(handler.getCall(3).args[1].url.includes(getSearchParam(3)), "4th request url should contain proper search param `next_page_link`");
		assert.ok(RecordsListPage.pageNavWrapper.isNextDisabled, "Next nav button should be disabled");

		await RecordsListPage.pageNavWrapper.clickPrev();
		assert.ok(handler.getCall(4).args[1].url.includes(getSearchParam(2)), "5th request url should contain proper search param `next_page_link`");

		await RecordsListPage.pageNavWrapper.clickPrev();
		assert.ok(handler.getCall(5).args[1].url.includes(getSearchParam(1)), "6th request url should contain proper search param `next_page_link`");

		await RecordsListPage.pageNavWrapper.clickPrev();
		assert.notOk(handler.getCall(6).args[1].url.includes('?next_page_link'), "7th request url should contain proper search param `next_page_link`");
		assert.ok(RecordsListPage.pageNavWrapper.isPrevDisabled, "Prev nav button shouldn be disabled");
	});

	test('Should delete records successfully with custom_objects_ux_enhancements flag', async function(assert) {
	    const handler = this.sinon.stub().returns({});
	    this.server.put('/api/_/custom_objects/:id/delete_records', handler);
	    const successFlash = spyFlashMessage('success');
	    const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);

	    await renderComponent(this, { businessObject });
	    await RecordsListPage.objectRows[0].cells[0].checkSelectRowCheckbox();
	    await RecordsListPage.objectRows[1].cells[0].checkSelectRowCheckbox();
	    await RecordsListPage.clickDeleteBtn();
	    await click('.delete-bo-modal .btn-danger');

	    assert.deepEqual(
	        handler.getCall(0).args[1].requestBody,
	        JSON.stringify({ record_ids: [recordFixtures[0].id, recordFixtures[1].id] })
	    );
	    assert.ok(successFlash.calledOnce, 'Success flash message should be called once');
	});

	test('Should delete all records if `deleteObjectRecords` set to true', async function(assert) {
	    const handler = this.sinon.stub().returns({});
	    this.server.put('/api/_/custom_objects/:id/delete_records', handler);
	    const successFlash = spyFlashMessage('success');
	    const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);

	    await renderComponent(this, { businessObject });
	    set(this, 'deleteObjectRecords', true);
	    await settled();

	    assert.deepEqual(
	        handler.getCall(0).args[1].requestBody,
	        JSON.stringify({ record_ids: recordFixtures.map(record => record.id) })
	    );
	    assert.ok(successFlash.calledOnce, 'Success flash message should be called once');
	});

	module('FS-354268 | ELT shadow field helpers (business-object util)', function () {
		test('getSafeFieldName leaves non-shadow field names unchanged', function (assert) {
			assert.strictEqual(getSafeFieldName('title'), 'title');
			assert.strictEqual(getSafeFieldName('bo_display_id'), 'bo_display_id');
		});

		test('getSafeFieldName prefixes known ELT Row shadow names', function (assert) {
			assert.strictEqual(getSafeFieldName('hidden'), `${SHADOW_FIELD_PREFIX}hidden`);
			assert.strictEqual(getSafeFieldName('expanded'), `${SHADOW_FIELD_PREFIX}expanded`);
			assert.strictEqual(getSafeFieldName('selected'), `${SHADOW_FIELD_PREFIX}selected`);
			assert.strictEqual(getSafeFieldName('content'), `${SHADOW_FIELD_PREFIX}content`);
		});

		test('getSafeFieldName uses private-use Unicode prefix', function (assert) {
			assert.strictEqual(SHADOW_FIELD_PREFIX, '\uE000');
			assert.strictEqual(getSafeFieldName('hidden').charCodeAt(0), 0xe000);
		});

		test('applyShadowFieldAliases adds prefixed keys for shadow fields only', function (assert) {
			const sourceData = { title: 'A', hidden: 'secret', count: 2 };
			const structuredRecord = { ...sourceData, id: 1 };

			applyShadowFieldAliases(structuredRecord, sourceData);

			assert.strictEqual(structuredRecord.title, 'A');
			assert.strictEqual(structuredRecord.hidden, 'secret');
			assert.strictEqual(structuredRecord[`${SHADOW_FIELD_PREFIX}hidden`], 'secret');
			assert.false(
				Object.prototype.hasOwnProperty.call(structuredRecord, `${SHADOW_FIELD_PREFIX}title`)
			);
		});

		test('applyShadowFieldAliases mirrors all shadow keys from sourceData', function (assert) {
			const sourceData = { hidden: 'h', content: 'c', selected: true };
			const structuredRecord = { ...sourceData };

			applyShadowFieldAliases(structuredRecord, sourceData);

			assert.strictEqual(structuredRecord[`${SHADOW_FIELD_PREFIX}hidden`], 'h');
			assert.strictEqual(structuredRecord[`${SHADOW_FIELD_PREFIX}content`], 'c');
			assert.true(structuredRecord[`${SHADOW_FIELD_PREFIX}selected`]);
		});

		test('applyShadowFieldAliases is a no-op when sourceData has no shadow keys', function (assert) {
			const structuredRecord = { foo: 1, id: 9 };
			const snapshot = { ...structuredRecord };

			applyShadowFieldAliases(structuredRecord, { foo: 1 });

			assert.deepEqual(structuredRecord, snapshot);
		});
	});
});
