import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled, find, triggerEvent, waitUntil } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import sinon from 'sinon';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import { set, setProperties } from '@ember/object';
import { create } from 'ember-cli-page-object';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubFetch } from "freshservice/tests/lib/stub-fetch";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { tick } from 'freshservice/tests/lib/utils';

import { FROALA_TOOLBAR_OPTIONS_ARTICLE_FORM } from 'freshservice/constants/froala-editor/article';
import {
	FROALA_TOOLBAR_OPTIONS_DEFAULT as FROALA_TOOLBAR_OPTIONS_WITH_CANNED_RESPONSE
} from 'freshservice/constants/froala-editor/with-canned-response';
import { EVENT_INSERT_CANNED_RESPONSE } from 'freshservice/constants/tickets/bulk-actions';
import commonUtils from 'freshservice/utils/common';
import cannedResponsesWithDetails from 'freshservice/mirage/fixtures/canned-responses-with-details';
import cannedResponseFolders from "freshservice/mirage/fixtures/canned-response-folders";
import FroalaEditorExtended from 'freshservice/tests/pages/components/froala-editor/froala-editor-extended';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser, setUserThemePreference } from "freshservice/tests/lib/stub-current-user";
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';
import FreddyEditorCopilot from 'freshservice/tests/pages/components/app-components/freddy/editor-copilot';
import WritingAssistant from 'freshservice/tests/pages/components/app-components/freddy/editor-copilot/writing-assistant';
import {
	LIGHT_THEME_CONTENT,
	LIGHT_THEME_CONTENT_IN_HEX,
	EXPECTED_DARK_THEME_CONTENT,
	LIGHT_THEME_CONTENT_SHORT,
	EXPECTED_DARK_THEME_CONTENT_SHORT
} from 'freshservice/tests/constants/rich-text-editor';
import { stampContentOrigin } from 'freshservice/utils/tiny-to-froala-compat-parsers';

const MOCK_DATA = {
	codeToInsert: 'Sample Code which will be inserted into froala editor',
	cannedResponseSearchText: 'sample',
	folderText: cannedResponseFolders[1].name + ' (' + cannedResponseFolders[1].responses_count + ')',
	emptyCannedResponse: {
		canned_responses: [],
		meta: {
			editable_ids: []
		}
	}
};

const STUB_ACCOUNT = {
	id: 1,
	isWritingAssistantEnabled: true,
};
const STUB_USER = {
	userId: 1,
	privileges: ['ai_writing_assistant'],
};
const freddyEditorCopilot = create(FreddyEditorCopilot);
const writingAssistant = create(WritingAssistant);

const getFieldOptions = () => {
	return JSON.parse(JSON.stringify(FROALA_TOOLBAR_OPTIONS_WITH_CANNED_RESPONSE));
};

const addIsPastedIdToFirstElement = (htmlString) => {
	const wrapperElement = document.createElement('div');
	wrapperElement.innerHTML = htmlString;
	const firstElement = wrapperElement.firstChild;
	firstElement.id = 'isPasted';
	return wrapperElement.innerHTML;
}

const FROALA_THEME_APPLIED_ELEMENTS = ['.fr-box', '.fr-toolbar'];

const THEME_CONTENT_MAP = {
	light: {
		initial: {
			renderedContent: LIGHT_THEME_CONTENT_SHORT,
			modelValue: LIGHT_THEME_CONTENT_SHORT
		},
		updated: {
			renderedContent: LIGHT_THEME_CONTENT,
			modelValue: LIGHT_THEME_CONTENT,
			updatedContent: LIGHT_THEME_CONTENT
		},
		paste: {
			pastedContent: LIGHT_THEME_CONTENT_SHORT,
			pastedRenderedContent: LIGHT_THEME_CONTENT_SHORT
		},
		modelUpdated: {
			renderedContent: LIGHT_THEME_CONTENT_SHORT,
			modelValue: LIGHT_THEME_CONTENT_SHORT
		}
	},
	dark: {
		initial: {
			renderedContent: EXPECTED_DARK_THEME_CONTENT_SHORT,
			modelValue: LIGHT_THEME_CONTENT_SHORT
		},
		updated: {
			renderedContent: EXPECTED_DARK_THEME_CONTENT,
			modelValue: LIGHT_THEME_CONTENT_IN_HEX,
			updatedContent: EXPECTED_DARK_THEME_CONTENT
		},
		paste: {
			pastedContent: LIGHT_THEME_CONTENT_SHORT,
			pastedRenderedContent: EXPECTED_DARK_THEME_CONTENT_SHORT
		},
		modelUpdated: {
			renderedContent: EXPECTED_DARK_THEME_CONTENT_SHORT,
			modelValue: LIGHT_THEME_CONTENT_SHORT
		}
	}
}

module('Integration | Component | froala-editor-extended', function (hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1
		});
		stubCurrentUser({
			...PLAY_GOD_USER,
			userData: {
				privileged_workspaces: {
					manage_canned_responses: [8]
				}
			}
		});
		set(this, 'store', this.owner.lookup('service:store'));
		// Mandatory to resolve such third party dependencies before rendering the component.
		await import('froala-editor');
	});

	hooks.afterEach(function () {
		window.localStorage.removeItem('storage:tickets/canned-response');
		resetStorages();
	});

	async function testEditorWorks(assert, theme = 'light', { extraFieldOptions = {} } = {}) {
		setUserThemePreference(theme);
		if (extraFieldOptions.forcedLightTheme) {
			theme = 'light';
		}

		const testCaseContent = THEME_CONTENT_MAP[theme];

		const model = this.store.createRecord('ticket', {
			description: testCaseContent.initial.modelValue
		});
		let { fieldOptions } = getFieldOptions();
		fieldOptions = { ...fieldOptions, ...extraFieldOptions };

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();

		assert.equal(FroalaEditorExtended.editorContent, testCaseContent.initial.renderedContent.trim().replaceAll('\n', ''), 'Model content is rendered as expected');

		await FroalaEditorExtended.fillInEditor(testCaseContent.updated.updatedContent);

		assert.equal(this.model.description.string, testCaseContent.updated.modelValue, 'model is updated with added content');

		// Pasting content works
		const dataTransfer = new DataTransfer();
		dataTransfer.setData('text/html', testCaseContent.paste.pastedContent);

		await triggerEvent(FroalaEditorExtended.editorSelector, 'paste', {
			clipboardData: dataTransfer
		});

		await tick();

		const expectedEditorContentAfterPaste = addIsPastedIdToFirstElement(testCaseContent.paste.pastedRenderedContent + testCaseContent.updated.renderedContent);
		const expectedModelValueAfterPaste = addIsPastedIdToFirstElement(testCaseContent.paste.pastedContent + testCaseContent.updated.modelValue);
		assert.equal(FroalaEditorExtended.editorContent, expectedEditorContentAfterPaste, 'Pasted content is rendered as expected');
		assert.equal(this.model.description.string, expectedModelValueAfterPaste, 'model is updated with pasted content');

		// Model update works
		set(this, 'model.description', testCaseContent.modelUpdated.modelValue);
		await settled();

		assert.equal(FroalaEditorExtended.editorContent, testCaseContent.modelUpdated.renderedContent, 'Model\'s updated content is rendered as expected');
	}

	test('Should render froala editor', async function (assert) {
		let { fieldOptions } = FROALA_TOOLBAR_OPTIONS_ARTICLE_FORM;
		const model = this.store.createRecord('article');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		assert.ok(FroalaEditorExtended.hasFroalaEditor);
	});

	test('Should show canned response button when insertCannedResponse is present in toolbar buttons', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons.rightButtons.buttons = ['insertCannedResponse'];
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		assert.ok(FroalaEditorExtended.hasCannedResponseButton);
	});

	test('Should not show canned response button when insertCannedResponse is not present in toolbar buttons', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons.rightButtons.buttons = [];
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		assert.notOk(FroalaEditorExtended.hasCannedResponseButton);
	});

	test('On click of canned response should open side panel', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons.rightButtons.buttons = ['insertCannedResponse'];
		fieldOptions.backButtonText = 'fs.common.back';
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCannedResponseModal();
		assert.ok(FroalaEditorExtended.hasCannedResponseModal);
	});

	test('should call callback when custom event is true and callback is passed', async function (assert) {
		let fieldOptions = {
			...getFieldOptions().fieldOptions,
			hasCustomEvents: true,
			customEventsArray: [
				{
					event: EVENT_INSERT_CANNED_RESPONSE,
					callback: sinon.spy()
				}
			],
			backButtonText: 'fs.common.back'
		};
		fieldOptions.toolbarButtons.rightButtons.buttons = ['insertCannedResponse'];
		const model = this.store.createRecord('ticket');
		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCannedResponseModal();
		await FroalaEditorExtended.insertCannedResponseContent();
		assert.ok(fieldOptions.customEventsArray[0].callback.calledOnce);
	});

	test('should be able to close the canned response modal', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons.rightButtons.buttons = ['insertCannedResponse'];
		fieldOptions.backButtonText = 'fs.common.back';
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCannedResponseModal();
		assert.ok(FroalaEditorExtended.hasCannedResponseModal);
		await FroalaEditorExtended.closeCannedResponseModal();
		assert.notOk(FroalaEditorExtended.hasCannedResponseModal);
	});

	test('should show recently used canned responses from second time onwards', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons.rightButtons.buttons = ['insertCannedResponse'];
		fieldOptions.backButtonText = 'fs.common.back';
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCannedResponseModal();
		assert.notOk(FroalaEditorExtended.hasRecentCannedResponses);
		await FroalaEditorExtended.insertCannedResponseContent();
		await FroalaEditorExtended.openCannedResponseModal();
		assert.ok(FroalaEditorExtended.hasRecentCannedResponses);
	});

	test('should be able load selected canned response details when canned response is selected', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons.rightButtons.buttons = ['insertCannedResponse'];
		fieldOptions.backButtonText = 'fs.common.back';
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCannedResponseModal();
		await FroalaEditorExtended.toggleSelectedCannedResponse();
		const selectedCannedResponseContent = FroalaEditorExtended.selectedCannedResponseContent.objectAt(0).content;
		assert.equal(selectedCannedResponseContent, cannedResponsesWithDetails[0].content);
	});

	test('should be able to close the selected canned response details section ofter its opened', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons.rightButtons.buttons = ['insertCannedResponse'];
		fieldOptions.backButtonText = 'fs.common.back';
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCannedResponseModal();
		await FroalaEditorExtended.toggleSelectedCannedResponse();
		const selectedCannedResponseContent = FroalaEditorExtended.selectedCannedResponseContent.objectAt(0);
		assert.equal(selectedCannedResponseContent.content, cannedResponsesWithDetails[0].content);
		await FroalaEditorExtended.toggleSelectedCannedResponse();
		assert.equal(selectedCannedResponseContent.content, '');
	});

	test('Should be able to search canned response', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons.rightButtons.buttons = ['insertCannedResponse'];
		fieldOptions.backButtonText = 'fs.common.back';
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCannedResponseModal();
		assert.ok(FroalaEditorExtended.hasCannedResponseModal);
		await FroalaEditorExtended.fillCannedResponseSearch(MOCK_DATA.cannedResponseSearchText);
		await FroalaEditorExtended.searchCannedResponse();
		assert.ok(FroalaEditorExtended.hasRecentCannedResponseItemsCount > 0);
	});

	test('Should show empty state when search results are empty', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons.rightButtons.buttons = ['insertCannedResponse'];
		fieldOptions.backButtonText = 'fs.common.back';
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		const fetchStub = stubFetch();
		fetchStub
			.withArgs('canned_responses/search?search_string=' + MOCK_DATA.cannedResponseSearchText)
			.returns(Promise.resolve(MOCK_DATA.emptyCannedResponse));

		fetchStub
			.withArgs('canned_response_folders/1/canned_responses?insert_to_ticket=true')
			.returns(Promise.resolve(MOCK_DATA.emptyCannedResponse));

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCannedResponseModal();
		assert.ok(FroalaEditorExtended.hasCannedResponseModal);
		await FroalaEditorExtended.fillCannedResponseSearch(MOCK_DATA.cannedResponseSearchText);
		await FroalaEditorExtended.searchCannedResponse();
		assert.notOk(FroalaEditorExtended.hasCannedResponseItems);
		assert.ok(FroalaEditorExtended.hasEmptyCannedResponses);
	});

	test('Should open legacy url when click on new canned response when search results are empty', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons.rightButtons.buttons = ['insertCannedResponse'];
		fieldOptions.backButtonText = 'fs.common.back';
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		const sinon = getSinonContext();
		const commonUtilsStub = sinon.stub(commonUtils, 'openUrl');

		const fetchStub = stubFetch();
		fetchStub
			.withArgs('canned_responses/search?search_string=' + MOCK_DATA.cannedResponseSearchText)
			.returns(Promise.resolve(MOCK_DATA.emptyCannedResponse));

		fetchStub
			.withArgs('canned_response_folders/1/canned_responses?insert_to_ticket=true')
			.returns(Promise.resolve(MOCK_DATA.emptyCannedResponse));

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCannedResponseModal();
		assert.ok(FroalaEditorExtended.hasCannedResponseModal);
		await FroalaEditorExtended.fillCannedResponseSearch(MOCK_DATA.cannedResponseSearchText);
		await FroalaEditorExtended.searchCannedResponse();
		assert.notOk(FroalaEditorExtended.hasCannedResponseItems);
		assert.ok(FroalaEditorExtended.hasEmptyCannedResponses);
		await FroalaEditorExtended.newCannedResponse();
		assert.ok(commonUtilsStub.calledWithMatch('/ws/2/admin/canned_responses/folders'));
		commonUtilsStub.restore();
	});

	test('Should open legacy url when click on new canned response from header', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons.rightButtons.buttons = ['insertCannedResponse'];
		fieldOptions.backButtonText = 'fs.common.back';
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		const sinon = getSinonContext();
		const commonUtilsStub = sinon.stub(commonUtils, 'openUrl');

		const fetchStub = stubFetch();
		fetchStub
			.withArgs('canned_response_folders/1/canned_responses?insert_to_ticket=true')
			.returns(Promise.resolve(MOCK_DATA.emptyCannedResponse));

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCannedResponseModal();
		assert.ok(FroalaEditorExtended.hasCannedResponseModal);
		await FroalaEditorExtended.newCannedResponseFromHeader();
		assert.ok(commonUtilsStub.calledWithMatch('/ws/2/admin/canned_responses/folders'));
		commonUtilsStub.restore();
	});

	test('Should be able to select folder from dropdown', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons.rightButtons.buttons = ['insertCannedResponse'];
		fieldOptions.backButtonText = 'fs.common.back';
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCannedResponseModal();
		await FroalaEditorExtended.folderDropdownTrigger();

		await FroalaEditorExtended.actionChoiceSelectFromFolderDropdown.objectAt(1).click();
		assert.equal(FroalaEditorExtended.selectFolderText, this.intl.t('fs.canned_folders.General') + ' (' + cannedResponseFolders[1].responses_count + ')');
	});

	test('Should show code insert button when codeInsert is present in toolbar buttons', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons = ['codeInsert'];
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		assert.ok(FroalaEditorExtended.hasCodeInsertToolbarItem);
	});

	test('Should not show code insert button when codeInsert is not present in toolbar buttons', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons = [];
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		assert.notOk(FroalaEditorExtended.hasCodeInsertToolbarItem);
	});

	test('On click of insert code menu item should open modal to insert code', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons = ['codeInsert'];
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCodeInsertModal();
		assert.ok(FroalaEditorExtended.hasCodeInsertModal);
	});

	test('should be able to close the code insert modal', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons = ['codeInsert'];
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCodeInsertModal();
		assert.ok(FroalaEditorExtended.hasCodeInsertModal);
		await FroalaEditorExtended.closeCodeInsertModal();
		assert.notOk(FroalaEditorExtended.hasCodeInsertModal);
	});

	test('should be able to insert code into editor', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons = ['codeInsert'];
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCodeInsertModal();
		assert.ok(FroalaEditorExtended.hasCodeInsertModal);
		await FroalaEditorExtended.enterCode(MOCK_DATA.codeToInsert);
		await FroalaEditorExtended.saveCodetoEditor();
		assert.equal(FroalaEditorExtended.highlightedContent, MOCK_DATA.codeToInsert);
	});

	test('should be able to open code insert modal with selected code box', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons = ['codeInsert'];
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCodeInsertModal();
		assert.ok(FroalaEditorExtended.hasCodeInsertModal);
		await FroalaEditorExtended.enterCode(MOCK_DATA.codeToInsert);
		await FroalaEditorExtended.saveCodetoEditor();
		assert.equal(FroalaEditorExtended.highlightedContent, MOCK_DATA.codeToInsert);
		await FroalaEditorExtended.clickHightedCodeFromEditor();
		assert.ok(FroalaEditorExtended.hasCodeInsertModal);
	});

	test('should be able to delete selected code box', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons = ['codeInsert'];
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCodeInsertModal();
		assert.ok(FroalaEditorExtended.hasCodeInsertModal);
		await FroalaEditorExtended.enterCode(MOCK_DATA.codeToInsert);
		await FroalaEditorExtended.saveCodetoEditor();
		assert.equal(FroalaEditorExtended.highlightedContent, MOCK_DATA.codeToInsert);
		await FroalaEditorExtended.clickHightedCodeFromEditor();
		await FroalaEditorExtended.deleteSelectedCodeFromEditor();
		assert.notOk(FroalaEditorExtended.hasCodeInsertModal);
		assert.notOk(FroalaEditorExtended.hasHightedCodeFromEditor);
	});

	test('Should be able to focus the editor right after initialization', async function(assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.focusOnInit = true;
		const model = this.store.createRecord('ticket');
		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await settled();

		const editorElement = await find('.fr-element');

		assert.equal(document.activeElement, editorElement, 'Editor focused on init');
	})

	test('Should render freddy editor copilot footer', async function (assert) {
		stubCurrentAccount(STUB_ACCOUNT);
		stubCurrentUser(STUB_USER);
		const model = this.store.createRecord('ticket')
		const workspaces = await this.store.findAll('workspace');
		setProperties(this, {
			fieldOptions: {
				freddyCopilotOptions: ['writing-assistant'],
				workspaceId: workspaces.firstObject.id,
			},
		  model
		});

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);
		assert.ok(
			freddyEditorCopilot.editorCopilotFooter.isVisible,
			'Freddy editor copilot footer is visible when user has Ai writing assitant privilege'
		);
		STUB_ACCOUNT.skipFreddyAddonCheck = true;
		STUB_USER.privileges = [];
		stubCurrentAccount(STUB_ACCOUNT);
		stubCurrentUser(STUB_USER);
		setProperties(this, {
			fieldOptions: {
				freddyCopilotOptions: ['writing-assistant'],
			},
		});

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);
		assert.ok(
			freddyEditorCopilot.editorCopilotFooter.isVisible,
			'Freddy editor copilot footer is visible when user has skipFreddyAddonCheck feature'
		);
	});

	test('Should render writing assistant toolbar button', async function (assert) {
		stubCurrentAccount(STUB_ACCOUNT);
		stubCurrentUser(STUB_USER);

		let { fieldOptions } = FROALA_TOOLBAR_OPTIONS_ARTICLE_FORM;
    const model = this.store.createRecord('article');
		setProperties(this, {
			fieldOptions,
			model
		});

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);
		assert.ok(
			writingAssistant.writingAssistantInFroala.isVisible,
			'Writing assistant toolbar button in froala is visible'
		);
	});

	test('should be able to open code insert modal with selected code box for solution', async function (assert) {
		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons = ['codeInsert'];
		const model = this.store.createRecord('article');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		await FroalaEditorExtended.openCodeInsertModal();
		assert.ok(FroalaEditorExtended.hasCodeInsertModal, "Code Insert modal must be visible");
		await FroalaEditorExtended.enterCode(MOCK_DATA.codeToInsert);
		await FroalaEditorExtended.saveCodetoEditor();
		assert.equal(FroalaEditorExtended.highlightedContent, MOCK_DATA.codeToInsert, "Mock data should be the same as the editor content");
		await FroalaEditorExtended.clickHightedCodeFromEditor();
		assert.ok(FroalaEditorExtended.hasCodeInsertModal, "Code Insert modal should be visible on edit click");
	});

	test('froala editor works in dark theme', async function (assert) {
		assert.expect(5);
		await testEditorWorks.call(this, assert, 'dark');
	});

	test('froala editor works in light theme', async function (assert) {
		assert.expect(5);
		await testEditorWorks.call(this, assert, 'light');
	});

	test('Global user theme preference update works in froala editor', async function (assert) {
		assert.expect((2 * FROALA_THEME_APPLIED_ELEMENTS.length) + 2);
		let { fieldOptions } = FROALA_TOOLBAR_OPTIONS_ARTICLE_FORM;
		const model = this.store.createRecord('article', {
			description: LIGHT_THEME_CONTENT_SHORT
		});

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();

		// Switching to dark theme
		setUserThemePreference('dark');
		await settled();

		assert.equal(FroalaEditorExtended.editorContent, EXPECTED_DARK_THEME_CONTENT_SHORT, 'Dark theme content rendered in editor');
		FROALA_THEME_APPLIED_ELEMENTS.forEach((selector) => {
			assert.ok(document.querySelector(selector).classList.contains('dark-theme'), `Dark theme class added to element ${selector}`);
		});

		setUserThemePreference('light');
		await settled();

		assert.equal(FroalaEditorExtended.editorContent, LIGHT_THEME_CONTENT_SHORT, 'Dark theme content rendered in editor');
		FROALA_THEME_APPLIED_ELEMENTS.forEach((selector) => {
			assert.notOk(document.querySelector(selector).classList.contains('dark-theme'), `Dark theme class removed from element ${selector}`);
		});
	});

	test('froala editor works with forced Light theme', async function (assert) {
		assert.expect(6);

		await testEditorWorks.call(this, assert, 'dark', { extraFieldOptions: { forcedLightTheme: true } });

		assert.ok(FroalaEditorExtended.hasForcedLightThemeClass, 'Forced light theme class added to froala editor');
	});

	test('Should handle table creation and selection delete of content inside table cell', async function (assert) {
		let { fieldOptions } = FROALA_TOOLBAR_OPTIONS_ARTICLE_FORM;
		fieldOptions.toolbarButtons = ['insertTable'];
		const model = this.store.createRecord('article');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<div class="page-content">
				<FormFields::TextareaField
					@propertyName="description"
					@object={{this.model}}
					@fieldOptions={{this.fieldOptions}}
				/>
			</div>
		`);

		await tick();
		await FroalaEditorExtended.openTableInsertModal();
		await triggerEvent('.fr-table-size', 'mouseenter');
		await FroalaEditorExtended.clickTableDimension();

		assert.ok(FroalaEditorExtended.table.isVisible, 'Table element should be present in editor');
		assert.equal(FroalaEditorExtended.table.cells.length, 9, 'Table should have 9 cells total');
		await FroalaEditorExtended.table.fifthCell.click();
		await FroalaEditorExtended.table.fifthCell.fillText('asdasdasda');

		// selecting the text in the fifth cell to delete its content
		const cell = find('.fr-element table tr:nth-child(2) td:nth-child(2)'); // Fifth cell
		
		// Focus the cell and ensure it's selected in the Froala editor
		await FroalaEditorExtended.table.fifthCell.click();
		
		// Set up selection to ensure editor.selection.element() finds the cell
		const range = document.createRange();
		const selection = window.getSelection();
		range.selectNodeContents(cell);
		selection.removeAllRanges();
		selection.addRange(range);

		// Clear the cell content to make textContent empty so the condition td && !td?.textContent?.trim() passes
		cell.textContent = '';

		await triggerEvent('.fr-element', 'keydown', {
			key: 'Backspace',
			keyCode: 8,
			which: 8,
			bubbles: true,
			cancelable: true
		});
		
		// u200B is zero-width space character that froala adds to empty cells, which needs to be removed manually for assertions
		assert.equal(FroalaEditorExtended.table.fifthCell.text.replace(/\u200B/g, ''), "", 'Table cell should have empty text after selection delete');
		assert.equal(FroalaEditorExtended.table.fifthCell.html().replace(/\u200B/g, ''), "<br>", 'Table cell should have <br> tag after selection delete');
	});

	test('Should show canned response button in MSP mode when msp_canned_resp_ui_v2 feature is enabled', async function (assert) {
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			msp: true,
			mode: 'msp',
			temp_features: ['msp_canned_resp_ui_v2']
		});

		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons.rightButtons.buttons = ['insertCannedResponse'];
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		assert.ok(FroalaEditorExtended.hasCannedResponseButton, 'Canned response button should be visible in MSP mode with feature flag');
	});

	test('Should not show canned response button in MSP mode when msp_canned_resp_ui_v2 feature is disabled', async function (assert) {
		// Stub account before any component setup
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			msp: true,
			mode: 'msp',
			temp_features: []
		});

		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons.rightButtons.buttons = ['insertCannedResponse'];
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		assert.notOk(FroalaEditorExtended.hasCannedResponseButton, 'Canned response button should not be visible in MSP mode without feature flag');
	});

	test('Should show canned response button in non-MSP mode regardless of feature flag', async function (assert) {
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			mode: 'helpdesk',
			temp_features: []
		});

		let { fieldOptions } = getFieldOptions();
		fieldOptions.toolbarButtons.rightButtons.buttons = ['insertCannedResponse'];
		const model = this.store.createRecord('ticket');

		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();
		assert.ok(FroalaEditorExtended.hasCannedResponseButton, 'Canned response button should be visible in non-MSP mode');
	});

	test('Froala initializes with modernTextEditorEnabledPreviously true (runs TinyMCE→Froala migration in onEditorInitialized)', async function (assert) {
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			modernTextEditorEnabledPreviously: true,
		});

		let { fieldOptions } = FROALA_TOOLBAR_OPTIONS_ARTICLE_FORM;
		const model = this.store.createRecord('article');
		// Stamped TinyMCE origin + non-empty body so convertTinyMceContentToFroala runs DOM migration
		// and editor.html.get() is truthy (froala-util.js coverage).
		const tinymceArticleHtml = stampContentOrigin(
			'<p>Article body from TinyMCE era</p>',
			'tinymce'
		);
		set(model, 'description', tinymceArticleHtml);
		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();

		assert.ok(FroalaEditorExtended.hasFroalaEditor);

		await waitUntil(
			() => {
				const el = find('.fr-element');
				return el && el.innerHTML.includes('data-content-editor="froala"');
			},
			{ timeoutMessage: 'Expected convertTinyMceContentToFroala to re-stamp editor HTML with froala origin' }
		);
	});

	test('Froala initializes with modernTextEditorEnabledPreviously false (skips TinyMCE→Froala migration)', async function (assert) {
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			modernTextEditorEnabledPreviously: false,
		});

		let { fieldOptions } = FROALA_TOOLBAR_OPTIONS_ARTICLE_FORM;
		const model = this.store.createRecord('article');
		setProperties(this, { model, fieldOptions });

		await render(hbs`
			<FormFields::TextareaField
				@propertyName="description"
				@object={{this.model}}
				@fieldOptions={{this.fieldOptions}}
		/>`);

		await tick();

		assert.ok(FroalaEditorExtended.hasFroalaEditor);
	});
});
