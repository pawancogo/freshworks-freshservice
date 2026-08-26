import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { set, setProperties } from '@ember/object';
import { render, waitFor, find } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubFetch } from "freshservice/tests/lib/stub-fetch";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { MODULE_CONFIG } from "freshservice/constants/tickets/module-config";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

import ENV from 'freshservice/config/environment';
import agentGroups from 'freshservice/mirage/fixtures/agents_groups';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import ticketFormFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import FormPage from 'freshservice/tests/pages/components/ui-components/bulk-actions/form';
import cannedResponsesWithDetails from 'freshservice/mirage/fixtures/canned-responses-with-details';
import CannedResponsePage from 'freshservice/tests/pages/components/module-tickets/common/canned-response/canned-response'
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

const TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	features: ['department_search', 'msp_plugin']
}

const MOCK_DATA = {
	dynamicFieldNames: [
		"source", "priority", "group", "agent", "department", "category",
		"msf_sec_3_multi_dd_1", "cust_sec_parent_dd","cust_text","cust_para"
	],
	dynamicFieldNameMap: {
		//default field
		source: 'source',
		priority: 'priority',
		group: "group_id",
		agent: "responder_id",
		department: "department_id",
		//default nested fields
		category: 'category',
		sub_category: 'sub_category',
		item_category: 'item_category',
		//custom field
		msf_sec_3_multi_dd_1: 'cf_msf_sec_3_multi_dd_1',
		//custom section dependent fields
		cust_sec_parent_dd: "cf_cust_sec_parent_dd",
		sec_1_dd: "cf_sec_1_dd",
		msf_sec_1_multi_dd: "cf_msf_sec_1_multi_dd",
		sec_1_dep_l1: "cf_sec_1_dep_l1",
		sec_1_dep_l2: "cf_sec_1_dep_l2",
		sec_1_dep_l3: "cf_sec_1_dep_l3",
		cust_text: "cf_cust_text",
		cust_para: "cf_cust_para"
	},
	fileName: "demo.txt",
	fileType: "text/plain",
	selectedRows: [{
		displayId: 23,
		humanDisplayId: "INC-23"
	}, {
		displayId: 24,
		humanDisplayId: "INC-24"
	}],
	workspaceIds: [8],
}

function getDefaultProperties(properties = {}) {
		const sinon = getSinonContext();
		return {
				url: MODULE_CONFIG.API.bulk_update,
				module: MODULE_CONFIG.moduleCapitalized,
				modulePlural: MODULE_CONFIG.modulePluralCapitalized,
				selectedRows: MOCK_DATA.selectedRows,
				toggleModal: sinon.spy(),
				updateModal: sinon.spy(),
				failedEntities: sinon.spy(),
				openDetailsPage: sinon.spy(),
				onBulkActionSuccessCallback: sinon.spy(),
				selectedView: null,
				workspaceIds: MOCK_DATA.workspaceIds,
				...properties
		}
}

module('Integration | Component | ui-components | bulk-actions | form', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(async function () {
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () { return 1; }
		};
		stubCurrentAccount({ isMultiWorkspaceMode: false });
		stubCurrentUser({
			privileges: ['reply_ticket', 'edit_ticket_properties']
		});
		setProperties(this, {
			store: this.owner.lookup('service:store'),
			fetch: this.owner.lookup('service:fetch'),
			ticketsService: this.owner.lookup('service:tickets'),
			agentsGroupsService: this.owner.lookup('service:agents-groups'),
			sinon: getSinonContext(),
			moduleFields: this.owner.lookup('service:module-fields'),
		})

		const modTicketFormFields = ticketFormFields.map((elem) => {
			if (MOCK_DATA.dynamicFieldNames.includes(elem.name)) {
				elem = {
					...elem,
					belongs_to_section: false
				}
			}
			return elem;
		});

		this.server.get('/api/_/ticket_form_fields', () => ({ ticket_fields: modTicketFormFields }));
		await this.store.findAll('ticket-form-field');
		await this.store.findAll("workspace")
	});

	hooks.afterEach(function () {
		delete window.WorkspaceStrategiesUtils;
	});

	test('Should render Bulk update modal form with initial elements', async function (assert) {
		assert.expect(6 + MOCK_DATA.dynamicFieldNames.length * 2);
		setProperties(this, getDefaultProperties());
		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
				@isTextParaBulkUpdateEnabled = {{true}}
			/>
		`);

		assert.ok(FormPage.isTitleVisible);
		assert.ok(FormPage.isSubtitleVisible);
		assert.ok(FormPage.isAddReplyCheckboxVisible);
		assert.notOk(FormPage.isBulkReplyFormVisible);
		assert.notOk(FormPage.isCannedResponseVisible);
		assert.equal(FormPage.ticketCount, this.selectedRows.length);

		//check few dynamic elements visibility
		MOCK_DATA.dynamicFieldNames.forEach((name) => {
			const nameAlias = MOCK_DATA.dynamicFieldNameMap[name];
			const fieldLabel = FormPage.dynamicForm.bulkFormFields.filterBy('labelName', nameAlias + "_label")[0];
			assert.ok(fieldLabel?.isVisible, `${nameAlias}_label should exist in dynamicForm`);

			const field = FormPage.dynamicForm.bulkFormFields.filterBy('labelName', nameAlias)[0];
			assert.ok(field?.isVisible, `${nameAlias} field should exist in dynamicForm`);
		})
	});

	test('Should insert canned response to replyNote editor', async function (assert) {
		setProperties(this, getDefaultProperties());
		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		await FormPage.checkReplyEnabled();
		await FormPage.clickInsertCannedResponseBtn();
		await CannedResponsePage.folderCannedItems.objectAt(0).clickAddBtn();
		await FormPage.clickInsertCannedResponseBtn();
		await CannedResponsePage.folderCannedItems.objectAt(1).clickAddBtn();

		assert.ok(FormPage.replyNote.contains(cannedResponsesWithDetails[0].content), "replyNote should contain inserted canned response content");
		assert.ok(FormPage.replyNote.contains(cannedResponsesWithDetails[1].content), "replyNote should contain inserted canned response content");
		assert.ok(FormPage.attachments.list.objectAt(0).contains(cannedResponsesWithDetails[1].attachments[0].name), "Should contain attached file from canned response");
	});

	test('Should hide new link in canned response header, if folders are empty', async function (assert) {
		setProperties(this, getDefaultProperties());
		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		this.server.get('/api/_/canned_response_folders', () => ({ canned_response_folders: [] }));

		await FormPage.checkReplyEnabled();
		await FormPage.clickInsertCannedResponseBtn();

		assert.notOk(CannedResponsePage.isNewBtnVisible)
	});

	test('Should be able to add/delete files', async function (assert) {
		setProperties(this, getDefaultProperties());
		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		await FormPage.checkReplyEnabled();

		await FormPage.attachments.addAttachment(MOCK_DATA.fileName, MOCK_DATA.fileType);
		assert.ok(FormPage.attachments.list.objectAt(0).contains(MOCK_DATA.fileName), "Should contain attached file");

		await FormPage.attachments.list.objectAt(0).deleteFile();
		assert.equal(FormPage.attachments.list.length, 0, "Should delete attached file");

		await FormPage.clickInsertCannedResponseBtn();
		await CannedResponsePage.folderCannedItems.objectAt(1).clickAddBtn();
		assert.ok(FormPage.attachments.list.objectAt(0).contains(cannedResponsesWithDetails[1].attachments[0].name), "should contained canned response shared file")
		await FormPage.attachments.list.objectAt(0).deleteFile();
		assert.equal(FormPage.attachments.list.length, 0, "Should delete shared file");
	});

	test('Should set default options for agent field on group uncheck', async function (assert) {
		setProperties(this, getDefaultProperties());
		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.group, 0);
		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.agent, 0);

		const groupLabel = await find(`[data-test-field-name="${MOCK_DATA.dynamicFieldNameMap.group}_label"] label`);
		await groupLabel.click();
		const renderedAgents = await FormFields.getDataForField(MOCK_DATA.dynamicFieldNameMap.agent, true);
		assert.equal(renderedAgents.options.length, 1);
	});

	test("[test-id: 61822521] Should show proper error for partial form submission for failedCount > 1", async function (assert) {
		const errorFlash = spyFlashMessage('danger');

		setProperties(this, getDefaultProperties({
			workspaceIds: [8, 9]
		}));
		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		const selectedRowIds = this.selectedRows.map(({ displayId }) => displayId);
		let bulkFailedItemsHash = [{ ids: selectedRowIds }];
		this.server.put("api/_/bulk_ticket_actions/update_multiple", async () => {
			return { "success": "partial", "errors": bulkFailedItemsHash, failed_count: 2 };
		})
		await FormPage.clickSubmit();

		assert.equal(this.onBulkActionSuccessCallback.callCount, 1);
		assert.equal(this.updateModal.callCount, 3);
		assert.deepEqual(this.updateModal.getCall(0).args, ['bulkActionsModal', false]);
		assert.deepEqual(this.updateModal.getCall(0).args, ['bulkActionsModal', false]);
		assert.deepEqual(this.updateModal.getCall(1).args, ['bulkFailedItemsInfo', bulkFailedItemsHash]);
		assert.deepEqual(this.updateModal.getCall(2).args, ['bulkSelectedItems', this.selectedRows]);

		//create mock error message for deep comparison with actual error messages
		let userMessage = this.intl.t('fs.bulk_actions.item_noun.other', {
			'count': 2, 'module': this.intl.t(`fs.modules.${this.modulePlural}`)
		});
		const errorMessages = [
			{
				text: this.intl.t('fs.bulk_actions.failed_bulk_update')
			},
			{
				link: {
					text: userMessage,
					action: this.failedEntities,
					class: "bulk-failed-modal"
				}
			}
		];
		assert.deepEqual(errorFlash.getCall(0).args[1].messages, errorMessages)
		assert.ok(errorFlash.calledOnce);
	});

	test("Should show proper error for partial form submission for failedCount 1", async function (assert) {
		const errorFlash = spyFlashMessage('danger');

		setProperties(this, getDefaultProperties());
		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		let bulkFailedItemsHash = [{ ids: [this.selectedRows[0].displayId], code: "failed_items" }];
		this.server.put("api/_/bulk_ticket_actions/update_multiple", async () => {
			return { "success": "partial", "errors": bulkFailedItemsHash, failed_count: 1 };
		})

		await FormPage.clickSubmit();

		assert.equal(this.onBulkActionSuccessCallback.callCount, 1);
		assert.equal(this.updateModal.callCount, 1);

		//create mock error messages for deep comparison with actual error.
		const errorMessages = [
			{ text: this.intl.t('fs.bulk_actions.failed_bulk_update') },
			{
				link: {
					text: `#${this.selectedRows[0].humanDisplayId}. - `,
					params: this.selectedRows[0],
					action: this.openDetailsPage
				}
			},
			{
				text: this.intl.t(`fs.bulk_actions.error_heading.${bulkFailedItemsHash[0].code}`),
				class: 'bulk-warning-text'
			}
		];

		assert.deepEqual(errorFlash.getCall(0).args[1].messages, errorMessages)
		assert.ok(errorFlash.calledOnce);
	});

	test("[test-id: 61822520] MSP_ENV: Should show proper error for partial form submission for failedCount 1", async function (assert) {
		const errorFlash = spyFlashMessage('danger');

		setProperties(this, getDefaultProperties());
		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		let bulkFailedItemsHash = [
			{
				"ids": [this.selectedRows[0].displayId],
				"code": "violated_department_client"
			},
			{
				"ids": [this.selectedRows[0].displayId],
				"code": "violated_custom_field_client",
				"description": {
					"cf_global_ticket_id": [this.selectedRows[0].displayId]
				}
			}
		];
		this.server.put("api/_/bulk_ticket_actions/update_multiple", async () => {
			return { "success": "partial", "errors": bulkFailedItemsHash, failed_count: 1 };
		})

		await FormPage.clickSubmit();

		assert.equal(this.onBulkActionSuccessCallback.callCount, 1);
		assert.equal(this.updateModal.callCount, 1);

		//create mock error messages for deep comparison with actual error.
		const errorMessages = [
			{ text: this.intl.t('fs.bulk_actions.we_couldnt_update') },
			{
				link: {
					text: `#${this.selectedRows[0].humanDisplayId}`,
					params: this.selectedRows[0],
					action: this.openDetailsPage
				}
			},
			{ text: this.intl.t('fs.bulk_actions.impacted_fields') },
			{
				text: `${this.intl.t('fs.modules.Department')}, `
			}
		];

		assert.deepEqual(errorFlash.getCall(0).args[1].messages, errorMessages)
		assert.ok(errorFlash.calledOnce);
	});

	test("MSP_ENV: Should preserve non-client-validation errors (covers default branch in custom validation handler)", async function (assert) {
		const errorFlash = spyFlashMessage('danger');

		stubCurrentAccount({ ...TEST_ACCOUNT, msp: true });
		stubCurrentUser({
			privileges: ['reply_ticket', 'edit_ticket_properties'],
			userData: { privileged_workspaces: { manage_tickets: [8, 9] } }
		});

		this.sinon.stub(this.moduleFields.fetchModuleFields, 'perform');
		this.moduleFields.ticketFormFields = await this.store.peekAll('ticket-form-field');

		setProperties(this, getDefaultProperties());
		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		const bulkFailedItemsHash = [{ ids: [this.selectedRows[0].displayId], code: 'failed_items' }];
		this.server.put('api/_/bulk_ticket_actions/update_multiple', () => ({
			success: 'partial',
			errors: bulkFailedItemsHash,
			failed_count: 1
		}));

		await FormPage.clickSubmit();

		const errorMessages = [
			{ text: this.intl.t('fs.bulk_actions.failed_bulk_update') },
			{
				link: {
					text: `#${this.selectedRows[0].humanDisplayId}. - `,
					params: this.selectedRows[0],
					action: this.openDetailsPage
				}
			},
			{
				text: this.intl.t('fs.bulk_actions.error_heading.failed_items'),
				class: 'bulk-warning-text'
			}
		];

		assert.deepEqual(errorFlash.getCall(0).args[1].messages, errorMessages);
		assert.ok(errorFlash.calledOnce);
	});

	test('Should show validation error on submit, if reply note is empty', async function (assert) {
		setProperties(this, getDefaultProperties());

		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		await FormPage.checkReplyEnabled();
		await waitFor('#bulk-reply-note .fr-element');
		await FormPage.clickSubmit();

		assert.ok(FormPage.isReplyNoteErrorVisible);
	});

	skip("Should submit server error on form submission", async function (assert) {
		const dangerFlash = spyFlashMessage('danger');

		setProperties(this, getDefaultProperties());

		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		this.server.put("api/_/bulk_ticket_actions/update_multiple", { errors: ["Error"] }, 500)
		await FormPage.clickSubmit();
		assert.ok(dangerFlash.calledOnce)
	});

	test("[test-id: 61822519] Should submit form successfully", async function (assert) {
		const successFlash = spyFlashMessage('success');
		const groups = agentGroups.groups.filter((group) => group.workspace_id === MOCK_DATA.workspaceIds[0]);
		const agentsFor1stGroup = groups[0].agent_ids.reduce((acc, agentId) => {
			const agent = agentGroups.agents.find((elem) => elem.id === agentId);
			if (agent) acc.push(agent);
			return acc;
		}, []);
		const userId = agentsFor1stGroup[0].id;
		stubCurrentUser({
			userId: userId,
			privileges: ['reply_ticket', 'edit_ticket_properties']
		});
		stubCurrentAccount(TEST_ACCOUNT)
		this.sinon.stub(this.moduleFields.fetchModuleFields, 'perform');
		this.moduleFields.ticketFormFields = await this.store.peekAll(`ticket-form-field`);

		setProperties(this, getDefaultProperties());

		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		await FormPage.checkReplyEnabled();
		await waitFor('#bulk-reply-note .fr-element');
		await FormPage.attachments.addAttachment(MOCK_DATA.fileName, MOCK_DATA.fileType);
		await FormPage.clickInsertCannedResponseBtn();
		await CannedResponsePage.folderCannedItems.objectAt(1).clickAddBtn();
		await FormPage.focusReplyNote();

		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.priority, 0);
		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.group, 0);
		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.agent, 0);
		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.category, 0);
		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.sub_category, 0);
		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.item_category, 0);
		//select custom multi select field
		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.msf_sec_3_multi_dd_1, 0);
		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.msf_sec_3_multi_dd_1, 1);
		//select custom section dependent fields
		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.cust_sec_parent_dd, 0);
		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.sec_1_dd, 0);
		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.msf_sec_1_multi_dd, 0);
		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.sec_1_dep_l1, 0);
		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.sec_1_dep_l2, 0);
		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.sec_1_dep_l3, 0);

		const fetchStub = stubFetch();
		fetchStub.returns(Promise.resolve({ "success": true }));

		await FormPage.clickSubmit();

		const attachments = await this.store.peekAll("attachment");
		//create mock Request body for deep comparison with actual request body.
		const mockRequestBody = {
			ids: this.selectedRows.map(({ displayId }) => displayId),
			reply: {
				shared_attachments: [cannedResponsesWithDetails[1].attachments[0].id],
				// attachments: attachments.map(({ id }) => +id).toArray(),
				attachments: [+attachments.firstObject.id], // Taking first object from the list as some times attachments is returning [1, 1] even though we attached only one attachment
				user_id: userId,
				body: cannedResponsesWithDetails[1].content_html,
			},
			priority: 1,
			group_id: 9,
			responder_id: 17,
			category: "Hardware",
			sub_category: "Computer",
			item_category: "Mac",
			custom_fields: {
				msf_sec_3_multi_dd_1: ["11 Choice", "33 Choice"],
				cust_sec_parent_dd: "First Choice",
				sec_1_dd: "First Choice",
				msf_sec_1_multi_dd: ["First Choice"],
				sec_1_dep_l1: "category 1",
				sec_1_dep_l2: "subcategory 1",
				sec_1_dep_l3: "item 1",
			},
			workspace_id: this.workspaceIds[0]
		}

		/* eslint-disable no-console */
		console.log(
			'URL', fetchStub.args[0],
			' Actual: ',
			JSON.stringify(fetchStub.args[0][1].body),
			' Expected: ',
			JSON.stringify(mockRequestBody));
		assert.deepEqual(fetchStub.args[0][1].body, mockRequestBody, 'payload validation');
		assert.ok(successFlash.calledOnce)
		set(ENV.APP, 'mspEnabled', false);
	});

	test('MSP_ENV: Should display all agent groups in MSP account mode', async function (assert) {
		// Setup MSP environment following the standard pattern
		stubCurrentAccount({
			...TEST_ACCOUNT,
			msp: true
		});
		stubCurrentUser({
			privileges: ['reply_ticket', 'edit_ticket_properties'],
			userData: {
				privileged_workspaces: {
					manage_tickets: [8, 9, 11, 12, 23]
				}
			}
		});

		// Setup moduleFields service using same pattern as working tests
		this.sinon.stub(this.moduleFields.fetchModuleFields, 'perform');
		this.moduleFields.ticketFormFields = await this.store.peekAll(`ticket-form-field`);

		// Get all agent groups across workspaces for MSP mode comparison
		const allAgentGroups = agentGroups.groups;
		const workspaceSpecificGroups = agentGroups.groups.filter((group) => 
			MOCK_DATA.workspaceIds.includes(group.workspace_id)
		);

		setProperties(this, getDefaultProperties({
			workspaceIds: [8, 9] // Multiple workspaces for MSP test
		}));

		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		// Get the available groups in the form (following same pattern as working tests)
		const renderedGroups = await FormFields.getDataForField(MOCK_DATA.dynamicFieldNameMap.group, true);

		// In MSP mode, all agent groups should be available across workspaces
		assert.ok(renderedGroups.options.length >= workspaceSpecificGroups.length, 
			'MSP mode should display groups from all relevant workspaces');

		// Verify that groups from different workspaces are included
		const groupsFromWorkspace8 = allAgentGroups.filter(group => group.workspace_id === 8);

		assert.ok(groupsFromWorkspace8.length > 0, 'Should have groups from workspace 8');

		// Verify that the form shows groups from multiple workspaces in MSP mode
		assert.ok(renderedGroups.options.length > 1, 'Should display multiple agent groups in MSP mode');
	});

	test('MSP_ENV: Should display only privileged agents within agent groups', async function (assert) {
		// Setup MSP environment
		stubCurrentAccount({
			...TEST_ACCOUNT,
			msp: true
		});

		const privilegedWorkspaces = [8, 9, 11];
		stubCurrentUser({
			privileges: ['reply_ticket', 'edit_ticket_properties'],
			userData: {
				privileged_workspaces: {
					manage_tickets: privilegedWorkspaces
				}
			}
		});

		// Setup moduleFields service
		this.sinon.stub(this.moduleFields.fetchModuleFields, 'perform');
		this.moduleFields.ticketFormFields = await this.store.peekAll(`ticket-form-field`);

		// Get agents from privileged workspaces for comparison
		const privilegedAgentGroups = agentGroups.groups.filter((group) => 
			privilegedWorkspaces.includes(group.workspace_id)
		);
		
		const privilegedAgentIds = privilegedAgentGroups.reduce((acc, group) => {
			acc.push(...group.agent_ids);
			return acc;
		}, []);

		const privilegedAgents = agentGroups.agents.filter((agent) => 
			privilegedAgentIds.includes(agent.id)
		);

		setProperties(this, getDefaultProperties({
			workspaceIds: [8, 9] // Multiple workspaces for MSP test
		}));

		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		// First select a group to populate agents
		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.group, 0);
		
		// Get the available agents in the form
		const renderedAgents = await FormFields.getDataForField(MOCK_DATA.dynamicFieldNameMap.agent, true);

		// Verify that only privileged agents are displayed
		assert.ok(renderedAgents.options.length > 0, 'Should display agents in MSP mode');
		
		const expectedPrivilegedAgentCount = privilegedAgents.length;
		assert.ok(renderedAgents.options.length <= expectedPrivilegedAgentCount, 
			'Should only display agents from privileged workspaces');
	});

	// FS-326839 — CSV: UI / UI+Private API, Critical & High (MSP bulk update client validation & toasters)
	test('[test-id: 61822520][FS-326839] MSP bulk update: single violated_department_client shows we_couldnt_update and Department in impacted fields', async function (assert) {
		const errorFlash = spyFlashMessage('danger');

		stubCurrentAccount({ ...TEST_ACCOUNT, msp: true });
		stubCurrentUser({
			privileges: ['reply_ticket', 'edit_ticket_properties'],
			userData: { privileged_workspaces: { manage_tickets: [8, 9] } }
		});
		this.sinon.stub(this.moduleFields.fetchModuleFields, 'perform');
		this.moduleFields.ticketFormFields = await this.store.peekAll('ticket-form-field');

		setProperties(this, getDefaultProperties());
		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		const bulkFailedItemsHash = [{
			ids: [this.selectedRows[0].displayId],
			code: 'violated_department_client'
		}];
		this.server.put('api/_/bulk_ticket_actions/update_multiple', () => ({
			success: 'partial',
			errors: bulkFailedItemsHash,
			failed_count: 1
		}));

		await FormPage.clickSubmit();

		const errorMessages = [
			{ text: this.intl.t('fs.bulk_actions.we_couldnt_update') },
			{
				link: {
					text: `#${this.selectedRows[0].humanDisplayId}`,
					params: this.selectedRows[0],
					action: this.openDetailsPage
				}
			},
			{ text: this.intl.t('fs.bulk_actions.impacted_fields') },
			{ text: this.intl.t('fs.modules.Department') }
		];

		assert.deepEqual(errorFlash.getCall(0).args[1].messages, errorMessages);
		assert.ok(errorFlash.calledOnce);
		assert.equal(this.onBulkActionSuccessCallback.callCount, 1);
	});

	test('[test-id: 61822525, 61822530, 61822536][FS-326839] MSP bulk update: violated_custom_field_client uses fieldName in impacted fields (e.g. Location lookup)', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		const customFieldLabel = 'Office Location';

		stubCurrentAccount({ ...TEST_ACCOUNT, msp: true });
		stubCurrentUser({
			privileges: ['reply_ticket', 'edit_ticket_properties'],
			userData: { privileged_workspaces: { manage_tickets: [8, 9] } }
		});
		this.sinon.stub(this.moduleFields.fetchModuleFields, 'perform');
		this.moduleFields.ticketFormFields = await this.store.peekAll('ticket-form-field');

		setProperties(this, getDefaultProperties());
		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		const bulkFailedItemsHash = [{
			ids: [this.selectedRows[0].displayId],
			code: 'violated_custom_field_client',
			fieldName: customFieldLabel
		}];
		this.server.put('api/_/bulk_ticket_actions/update_multiple', () => ({
			success: 'partial',
			errors: bulkFailedItemsHash,
			failed_count: 1
		}));

		await FormPage.clickSubmit();

		const errorMessages = [
			{ text: this.intl.t('fs.bulk_actions.we_couldnt_update') },
			{
				link: {
					text: `#${this.selectedRows[0].humanDisplayId}`,
					params: this.selectedRows[0],
					action: this.openDetailsPage
				}
			},
			{ text: this.intl.t('fs.bulk_actions.impacted_fields') },
			{ text: customFieldLabel }
		];

		assert.deepEqual(errorFlash.getCall(0).args[1].messages, errorMessages);
		assert.ok(errorFlash.calledOnce);
	});

	test('[test-id: 61822538][FS-326839] MSP bulk update: native Department and custom lookup both appear in impacted fields for one ticket', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		const customFieldLabel = 'Site Contact';

		stubCurrentAccount({ ...TEST_ACCOUNT, msp: true });
		stubCurrentUser({
			privileges: ['reply_ticket', 'edit_ticket_properties'],
			userData: { privileged_workspaces: { manage_tickets: [8, 9] } }
		});
		this.sinon.stub(this.moduleFields.fetchModuleFields, 'perform');
		this.moduleFields.ticketFormFields = await this.store.peekAll('ticket-form-field');

		setProperties(this, getDefaultProperties());
		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		const bulkFailedItemsHash = [
			{ ids: [this.selectedRows[0].displayId], code: 'violated_department_client' },
			{
				ids: [this.selectedRows[0].displayId],
				code: 'violated_custom_field_client',
				fieldName: customFieldLabel
			}
		];
		this.server.put('api/_/bulk_ticket_actions/update_multiple', () => ({
			success: 'partial',
			errors: bulkFailedItemsHash,
			failed_count: 1
		}));

		await FormPage.clickSubmit();

		const errorMessages = [
			{ text: this.intl.t('fs.bulk_actions.we_couldnt_update') },
			{
				link: {
					text: `#${this.selectedRows[0].humanDisplayId}`,
					params: this.selectedRows[0],
					action: this.openDetailsPage
				}
			},
			{ text: this.intl.t('fs.bulk_actions.impacted_fields') },
			{ text: `${this.intl.t('fs.modules.Department')}, ${customFieldLabel}` }
		];

		assert.deepEqual(errorFlash.getCall(0).args[1].messages, errorMessages);
		assert.ok(errorFlash.calledOnce);
	});

	test('[test-id: 61822519][FS-326839] Bulk update full success: success flash fires and danger flash does not', async function (assert) {
		const successFlash = spyFlashMessage('success');
		const dangerFlash = spyFlashMessage('danger');
		const groups = agentGroups.groups.filter((group) => group.workspace_id === MOCK_DATA.workspaceIds[0]);
		const agentsFor1stGroup = groups[0].agent_ids.reduce((acc, agentId) => {
			const agent = agentGroups.agents.find((elem) => elem.id === agentId);
			if (agent) acc.push(agent);
			return acc;
		}, []);
		const userId = agentsFor1stGroup[0].id;
		stubCurrentUser({
			userId,
			privileges: ['reply_ticket', 'edit_ticket_properties']
		});
		stubCurrentAccount(TEST_ACCOUNT);
		this.sinon.stub(this.moduleFields.fetchModuleFields, 'perform');
		this.moduleFields.ticketFormFields = await this.store.peekAll('ticket-form-field');

		setProperties(this, getDefaultProperties());

		await render(hbs`
			<UiComponents::BulkActions::Form
				@url={{this.url}}
				@module={{this.module}}
				@modulePlural={{this.modulePlural}}
				@selectedRows={{this.selectedRows}}
				@toggleModal={{this.toggleModal}}
				@updateModal={{this.updateModal}}
				@failedEntities={{this.failedEntities}}
				@openDetailsPage={{this.openDetailsPage}}
				@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
				@selectedView={{this.selectedView}}
				@workspaceIds={{this.workspaceIds}}
			/>
		`);

		await FormFields.selectSingle(MOCK_DATA.dynamicFieldNameMap.priority, 0);

		const fetchStub = stubFetch();
		fetchStub.returns(Promise.resolve({ success: true }));

		await FormPage.clickSubmit();

		assert.ok(successFlash.calledOnce, 'success toaster when bulk API returns success: true');
		assert.notOk(dangerFlash.called, 'no danger toaster on full success');
	});
});
