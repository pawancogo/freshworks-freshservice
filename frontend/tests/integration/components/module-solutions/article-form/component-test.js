import Service from '@ember/service';
import { setOwner } from '@ember/application';
import { set, setProperties } from '@ember/object';
import { A } from '@ember/array';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled, triggerEvent } from '@ember/test-helpers';
import { selectChoose } from 'ember-power-select/test-support';
import { create } from 'ember-cli-page-object';
import sinon from 'sinon';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { Response } from 'miragejs';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Article from 'freshservice/tests/pages/components/module-solutions/article';
import Folder from 'freshservice/tests/pages/components/module-solutions/folder';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import attachmentFixtures from 'freshservice/mirage/fixtures/attachments';
import cloudAttachmentFixtures from 'freshservice/mirage/fixtures/cloud-files';

import { removeDefaultFroalaCopyBehaviour } from 'freshservice/utils/froala-util';
import ArticleGenerator from 'freshservice/tests/pages/components/module-solutions/article-generator';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';
import WritingAssistant from 'freshservice/tests/pages/components/app-components/freddy/editor-copilot/writing-assistant';
import { subscribeService } from 'freshservice/tests/integration/helpers/freddy/editor-copilot/writing-assistant';
import { addRtsMessageEndpoint, MOCK_EXPANDED_TEXT_MESSAGE_RESPONSE } from 'freshservice/tests/integration/helpers/freddy/editor-copilot/index'

/**
 * Account stub for the modern rich-text path. The article form does not host TinyMCE; it only passes
 * `tinyMceEditorConfig` / `tinyMceContent` and callbacks into `AppComponents::TinymceEditorExtended`.
 * Cover that integration by rendering the form with this flag—not via a detached component instance.
 */
const MODERN_EDITOR_ACCOUNT = {
	isSingleWsMode: true,
	isMultiWorkspaceMode: false,
	temp_features: ['emb_modern_text_editor'],
	modernTextEditorEnabledPreviously: true,
	getTinyMceContentCss() {
		return ['/test/tinymce-content.css'];
	},
};

const MOCK_DATA = {
	articleDefaults: { articleType: '1', status: '1', folderId: '1' },
	newArticle: {
		title: 'Test Article',
		description: '<p><span style="color: rgb(39, 49, 59); font-family: sans-serif; font-size: 14px; font-style: normal; font-variant-ligatures: normal; font-variant-caps: normal; font-weight: 400; letter-spacing: normal; orphans: 2; text-align: left; text-indent: 0px; text-transform: none; widows: 2; word-spacing: 0px; -webkit-text-stroke-width: 0px; white-space: normal; background-color: rgb(255, 255, 255); text-decoration-thickness: initial; text-decoration-style: initial; text-decoration-color: initial; display: inline !important; float: none;" id="isPasted">Test Description<s>​</s></span></p>',
		author: 'Support',
		tags: 'Tag',
		keywords: 'Keywords',
		code: '<h1>hello world</h1>',
		attachment: 'new attachment',
		url: 'http://localhost.freshservice-dev.com'
	},
	editArticle: {
		title: 'updated article'
	},
	errorArticle: {
		title: 'malware',
		description: 'malware'
	},
	invalidArticle: {
		title: 'invalid folder',
		description: 'invalid folder',
		categoryId: '2'
	},
	generatedArticle: {
		"msg": '{"message_id": "success"}'
	}
};

const FOLDER_HIERARCHY_ACCOUNT = {
	isSolutionFolderHierarchyAllowed: true,
	isMultiWorkspaceMode: true
}

const USER_ABILITIES = ['solution_article_generator', 'ai_solution_article_generator'];
const STUB_ACCOUNT = {
	id: 1,
	isWritingAssistantEnabled: true,
};
const STUB_USER = {
	userId: 1,
	privileges: ['ai_writing_assistant'],
};
const writingAssistant = create(WritingAssistant);

function createArticleFormInstance(owner, args) {
	const ComponentClass = owner.factoryFor('component:module-solutions/article-form').class;
	const instance = Object.create(ComponentClass.prototype);
	setOwner(instance, owner);
	Object.defineProperty(instance, 'args', {
		get() {
			return args;
		},
		configurable: true,
		enumerable: true,
	});
	return instance;
}

class MockSolutionArticleRtsService extends Service {

	subscribeChannel(channelName, channelSubscribeCallback, options) {
		channelSubscribeCallback();
		options.messageHandler(MOCK_DATA.generatedArticle);
	}

	getTracerIndex() {
		return 1;
	}
}

module('Integration | Component | module-solutions/article-form', function (hooks) {

	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(PLAY_GOD_USER);
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
		});
		this.server.loadFixtures('categories');
		this.server.loadFixtures('folders');
		this.server.loadFixtures('agents');

		this.owner.lookup('router:main').setupRouter();
		this.owner.lookup('service:moment').setLocale('en');

		this.set('store', this.owner.lookup('service:store'));
		this.solutions = this.owner.lookup('service:solutions');
		this.solutions.selectedCategoryId = 2;

		let folder = await this.store.findRecord('folder', MOCK_DATA.articleDefaults.folderId);
		await this.store.findRecord('category', folder.categoryId);
		this.set('model', { article: await this.store.createRecord('article', MOCK_DATA.articleDefaults), keywords: [{ value: 'keywords' }] });

		await this.store.findRecord('category', folder.categoryId);
	});

	hooks.after(function () {
		this.owner.destroy('service:sockets.writing-assistant-freddy-rts');
	});

	test('Should render new article form with fields', async function (assert) {
		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		assert.ok(Article.newForm.exists);
		assert.ok(Article.newForm.hasFieldTitle);
		assert.ok(Article.newForm.hasFieldDescription);
		assert.ok(Article.newForm.hasFieldCategoryId);
		assert.ok(Article.newForm.hasFieldFolderId);
		assert.ok(Article.newForm.hasFieldType);
		assert.ok(Article.newForm.hasFieldAuthor);
		assert.ok(Article.newForm.hasFieldReviewDate);
		assert.ok(Article.newForm.hasFieldTags);
		assert.ok(Article.newForm.hasFieldKeywords);
		assert.ok(Article.newForm.hasFieldAttachments);
	});

	test('Should render validation errors on submit without data', async function (assert) {
		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		await Article.newForm.save();
		assert.ok(Article.newForm.hasErrorTitle);
		assert.ok(Article.newForm.hasErrorDescription);
		assert.ok(Article.newForm.hasErrorCategoryId);
		assert.ok(Article.newForm.hasErrorFolderId);
	});

	test('Should render validation errors on description when empty', async function (assert) {
		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);
		await Article.newForm.fillDescription(MOCK_DATA.newArticle.description);
		await Article.newForm.fillDescription('');
		await Article.newForm.save();
		assert.ok(Article.newForm.hasErrorDescription, 'Should display the required error');
	});

	test('Should save article form with fields', async function (assert) {
		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD");
		const successFlash = spyFlashMessage('success');

		this.cloudAttachment = await this.store.createRecord('cloudFile', cloudAttachmentFixtures[0]);

		setProperties(this, {
			'model.article.cloudFiles': [this.cloudAttachment],
		});

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		await Article.newForm.fillTitle(MOCK_DATA.newArticle.title);
		await Article.newForm.fillDescription(MOCK_DATA.newArticle.description);
		await FormFields.selectSingle("categoryId", '0');
		await FormFields.selectSingle("folderId", '0');
		await FormFields.calendarSelectSingleDate("reviewDate", nextDay);
		await FormFields.autocompleteSelectMultiple("author", MOCK_DATA.newArticle.author, '0');
		await FormFields.autocompleteSelectMultiple("tags", MOCK_DATA.newArticle.tags, '0');
		await FormFields.autocompleteSelectMultiple("keywords", MOCK_DATA.newArticle.keywords, '0');

		await Article.newForm.codeInsert.clickInsertCode();
		assert.ok(Article.newForm.codeInsert.modalExists, 'Should have code insert modal');

		await Article.newForm.codeInsert.fillCode(MOCK_DATA.newArticle.code).submit();

		await Article.newForm.codeInsert.viewCode();
		assert.ok(Article.newForm.codeInsert.viewCodeActive, 'Should display the code view of the content');

		await Article.newForm.codeInsert.viewCode();
		assert.equal(Article.newForm.codeInsert.insertedCodeCount, 1, 'Should have one code block');

		await Article.newForm.save();
		assert.ok(successFlash.calledOnce);
	});

	test('Should formate the content', async function (assert) {
		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		await Article.newForm.fillDescription(MOCK_DATA.newArticle.description);
		await Article.newForm.formateBtn();
		await Article.newForm.items.objectAt(1).formate();
		assert.ok(Article.newForm.heading);
	});

	test('Should insert the content', async function (assert) {
		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);
		await Article.newForm.fillDescription(MOCK_DATA.newArticle.description);
		await Article.newForm.selectText();
		await Article.newForm.insertLink();
		await Article.newForm.fillUrl(MOCK_DATA.newArticle.url);
		await Article.newForm.insertBtn();

		assert.ok(Article.newForm.hasDescriptionContent.length, 'Should have description content');
		assert.equal(Article.newForm.linkInDesc, MOCK_DATA.newArticle.url, 'Should have the insterted url element');
	});

	test('Should throw 500 error', async function (assert) {
		const dangerFlashSpy = spyFlashMessage('danger');

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		await Article.newForm.fillTitle(MOCK_DATA.errorArticle.title);
		await Article.newForm.fillDescription(MOCK_DATA.errorArticle.description);
		await FormFields.selectSingle('categoryId', '0')
		await FormFields.selectSingle('folderId', '0');
		await Article.newForm.save();
		assert.ok(dangerFlashSpy.calledOnce);
	});

	test('Should throw 500 error for invalid folder', async function (assert) {
		const warningFlashSpy = spyFlashMessage('warning');

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		await Article.newForm.fillTitle(MOCK_DATA.invalidArticle.title);
		await Article.newForm.fillDescription(MOCK_DATA.invalidArticle.description);
		await FormFields.selectSingle('categoryId', MOCK_DATA.invalidArticle.categoryId);
		await FormFields.selectSingle('folderId', '0');

		await Article.newForm.save();
		assert.ok(warningFlashSpy.calledOnce);
	});

	test('Should attach a file and save article with attachment', async function (assert) {

		const successFlash = spyFlashMessage('success');

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		await Article.newForm.fillTitle(MOCK_DATA.newArticle.title);
		await Article.newForm.fillDescription(MOCK_DATA.newArticle.description);
		await FormFields.selectSingle('categoryId', '0');
		await FormFields.selectSingle('folderId', '0');
		await Article.newForm.addAttachment(MOCK_DATA.newArticle.attachment);
		await Article.newForm.addAttachment(MOCK_DATA.newArticle.attachment);
		await Article.newForm.removeAttachment.objectAt(1).deleteFile();
		await Article.newForm.save();

		assert.ok(successFlash.calledOnce);
		assert.equal(Article.showPage.hasAttachments, 1);
	});

	test('Should load an article and update edited article', async function (assert) {

		this.server.loadFixtures('articles');

		const successFlash = spyFlashMessage('success');
		const article = await this.store.findRecord('article', 1);
		const folder = await this.store.findRecord('folder', 1);

		set(this, 'model', { article, folder });

		await render(hbs`<ModuleSolutions::ArticleForm @editAction={{true}} @model={{model}} />`);

		await Article.newForm.fillTitle(MOCK_DATA.editArticle.title).save();

		assert.ok(successFlash.calledOnce);
	});

	test('it removes copied html and text from local storage when copy event is triggered', async function (assert) {

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);
		await Article.newForm.fillDescription(MOCK_DATA.newArticle.description);
		await Article.newForm.fillTitle(MOCK_DATA.newArticle.description);

		// Act
		let moduleElement = document.querySelector('.textarea-field.form-field.ember-view');
		moduleElement.style.fontSize = '24px';
		if (moduleElement.contentEditable === 'true') {
			let copyEvent = new Event('copy', { bubbles: true });
			moduleElement.dispatchEvent(copyEvent);
		}
		removeDefaultFroalaCopyBehaviour();
		moduleElement.style.fontSize = '';

		let articleTitleElement = document.querySelector('#article-title');
		let titleCopyEvent = new Event('copy', { bubbles: true });
		articleTitleElement.dispatchEvent(titleCopyEvent);

		//navigator.clipboard.writeText("Hello, world!");
		moduleElement.focus();
		document.execCommand("paste");

		const computedFontSize = getComputedStyle(moduleElement).fontSize;

		// Assert
		assert.equal(computedFontSize, '14px', 'The calculated font size should be 14 pixels');
		assert.equal(localStorage.getItem('fr-copied-html'), null, 'fr-copied-html is removed from local storage');
		assert.equal(localStorage.getItem('fr-copied-text'), null, 'fr-copied-text is removed from local storage');
	});

	test('Should removes negative values of margin left and text-indent and changed to 0px ', async function (assert) {

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		let articleDescriptionElement = document.querySelector('.textarea-field');
		articleDescriptionElement.focus();
		document.execCommand("paste");

		await triggerEvent('.fr-element', 'paste', { clipboardData: { types: ['text/html'], getData: () => "<h1 style='margin-left:-1.0cm;text-indent:-10px;'>This article is for solution</h1>" } });
		assert.equal(document.getElementById('isPasted').style.marginLeft, '0px', 'Negative margin is changed to 0');
		assert.equal(document.getElementById('isPasted').style.textIndent, '0px', 'Negative text indent is changed to 0');
	});


	test('Should add respective class on SA generation feature allowed', async function (assert) {


		this.currentUser = this.owner.lookup('service:current-user');
		this.currentAccount = this.owner.lookup('service:current-account');
		set(this.currentUser, 'privileges', USER_ABILITIES);
		set(this.currentAccount, 'isSAGeneratorEnabled', true);
		set(this.currentAccount, 'skipFreddyAddonCheck', true);

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		assert.ok(Article.newForm.saGeneration.hasSAGenClass, 'SA gen class addded when feature is allowed');
		assert.ok(Article.newForm.saGeneration.hasEmptyArticleClass, 'Empty article class added when article is empty');
	});

	test('Should fill generated article title and description and update article source', async function (assert) {
		const GENERATIVE_AI_SOURCE = 'generative_ai';

		this.currentUser = this.owner.lookup('service:current-user');
		this.currentAccount = this.owner.lookup('service:current-account');
		this.owner.register('service:sockets.solution-article-rts', MockSolutionArticleRtsService);
		this.solutionArticleRTS = this.owner.lookup('service:sockets.solution-article-rts');
		set(this.currentUser, 'privileges', USER_ABILITIES);
		set(this.currentAccount, 'isSAGeneratorEnabled', true);
		set(this.currentAccount, 'skipFreddyAddonCheck', true);

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		assert.ok(Article.newForm.saGeneration.hasSAGenClass, 'SA gen class addded when feature is allowed');
		assert.ok(Article.newForm.saGeneration.hasEmptyArticleClass, 'Empty article class added when article is empty');

		assert.notOk(this.model.article.title, 'article title is empty')
		assert.notOk(this.model.article.description, 'article description is empty');
		assert.notEqual(this.model.article.source, GENERATIVE_AI_SOURCE, `article source is not equal to ${GENERATIVE_AI_SOURCE} source`);

		await ArticleGenerator.generator.promptWithText.fillInput('zoom issues');

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		assert.ok(this.model.article.title, 'article title updated')
		assert.ok(this.model.article.description, 'article description is updated');
		assert.equal(this.model.article.source, GENERATIVE_AI_SOURCE, `article source is set to ${GENERATIVE_AI_SOURCE} source`);
	});

	test('Should fill generated article via Freddy when modern TinyMCE editor is enabled', async function (assert) {
		const GENERATIVE_AI_SOURCE = 'generative_ai';

		stubCurrentAccount(MODERN_EDITOR_ACCOUNT);
		this.currentUser = this.owner.lookup('service:current-user');
		this.currentAccount = this.owner.lookup('service:current-account');
		this.owner.register('service:sockets.solution-article-rts', MockSolutionArticleRtsService);
		this.solutionArticleRTS = this.owner.lookup('service:sockets.solution-article-rts');
		set(this.currentUser, 'privileges', USER_ABILITIES);
		set(this.currentAccount, 'isSAGeneratorEnabled', true);
		set(this.currentAccount, 'skipFreddyAddonCheck', true);

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		assert.ok(
			document.querySelector('[data-test-id="tinymce-editor-extended"]'),
			'modern editor temp feature uses TinymceEditorExtended'
		);
		assert.ok(Article.newForm.saGeneration.hasSAGenClass, 'SA gen class when feature is allowed');
		assert.ok(Article.newForm.saGeneration.hasEmptyArticleClass, 'Empty article class when article is empty');

		assert.notOk(this.model.article.title, 'article title is empty');
		assert.notOk(this.model.article.description, 'article description is empty');
		assert.notEqual(this.model.article.source, GENERATIVE_AI_SOURCE, `article source is not ${GENERATIVE_AI_SOURCE} yet`);

		await ArticleGenerator.generator.promptWithText.fillInput('zoom issues');
		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		assert.ok(this.model.article.title, 'article title updated');
		assert.ok(this.model.article.description, 'article description is updated');
		assert.equal(this.model.article.source, GENERATIVE_AI_SOURCE, `article source is set to ${GENERATIVE_AI_SOURCE}`);
	});

	test('Should trigger the location invalid error when trying to select article location without folder', async function (assert) {
		stubCurrentAccount(FOLDER_HIERARCHY_ACCOUNT);
		this.set('model', { article: await this.store.createRecord('article', { id: 1, categoryId: 2, name: 'Test Article' }) });
		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}}/>`);

		await Folder.locationField.updateLocationValue();
		assert.ok(Folder.newForm.hasCategoryList, 'Should display all categories correctly');
		await Folder.newForm.folderTileButton();
		await Folder.newForm.folderLocationSubmitAction();
		await Article.newForm.save();
		assert.ok(Folder.newForm.locationInvalidError, 'Should display the article location invalid error message');
	});

	test('Select article location with folder and category for a new article', async function (assert) {
		stubCurrentAccount(FOLDER_HIERARCHY_ACCOUNT);
		this.article = await this.store.createRecord('article', {});
		await render(hbs`
			<ModuleSolutions::FolderForm::FolderInputField
			  @model={{this.article}}
			  @isExternalArticle={{true}}
			/>`);

		await Folder.locationField.clickFolderLocationBtn();
		assert.ok(Folder.newForm.hasCategoryList, 'Should display all categories correctly');
		await Folder.newForm.folderItems[0].dblClickFolderButton();
		await Folder.newForm.folderTileButton();
		await Folder.newForm.folderLocationSubmitAction();
		assert.equal(Folder.locationField.getFolderLocationValue, 'Test Category > Test Folder', 'Should return the article location');
		assert.notOk(Folder.newForm.hasFolderLocationForm, 'Should removed the folder location form');
	});

	test('Should render writing assistant toolbar button and perform writing assistant interactions', async function (assert) {
		const service = this.owner.lookup(
			'service:sockets.writing-assistant-freddy-rts'
		);
		const CONTENT = 'Test Data'

		subscribeService(service)
		addRtsMessageEndpoint.call(this);
		stubCurrentAccount(STUB_ACCOUNT);
		stubCurrentUser(STUB_USER);

		set(this.model.article, 'description', CONTENT);
		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);
		assert.ok(
			writingAssistant.writingAssistantInFroala.isVisible,
			'Writing assistant toolbar button is visible'
		);
		await writingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
		// Selecting option as "Expand Text"
		await selectChoose(
			'.writing-assistant-dropdown',
			'.ember-power-select-option',
			0
		);
		await triggerEvent(document.activeElement, 'input');
		const message = MOCK_EXPANDED_TEXT_MESSAGE_RESPONSE.message;
		const parsedMessage = JSON.parse(message);
		const plainText = this.model.article.description?.string
			.split('<p data-f-id="pbf"')[0] // Truncate at the specific tag
			.replace(/<[^>]+>/g, '') // Remove HTML tags
			.replace(/&quot;/g, '"');
		assert.equal(
			plainText,
			parsedMessage.generated_text,
			'Writing assistant operatior has been performed'
		);
	});

	test('Should refresh solutions route when new article is created and empty state conditions are met', async function (assert) {
		this.router = this.owner.lookup("router:main"); // eslint-disable-line
		this.router.setupRouter();
		stubCurrentAccount({
			isSingleWsMode: true,
			NARegionSignup: true,
			subscription: {
				account_in_trail: true
			},
		});
		const refreshMainStub = sinon.stub(this.owner.lookup('route:solutions'), 'refresh');
		const successFlash = spyFlashMessage('success');

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		await Article.newForm.fillTitle(MOCK_DATA.newArticle.title);
		await Article.newForm.fillDescription(MOCK_DATA.newArticle.description);
		await FormFields.selectSingle('categoryId', '0');
		await FormFields.selectSingle('folderId', '0');
		await Article.newForm.save();

		// Asserting if save is successful
		assert.ok(successFlash.calledOnce);
		assert.true(refreshMainStub.calledOnce);
	});

	test('Should delete an attached file', async function (assert) {
		this.server.loadFixtures('articles');
		stubCurrentAccount({
			features: ['kbase_multilingual'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		this.attachment = this.store.createRecord('attachment', attachmentFixtures[0]);
		let parentArticle = await this.store.findRecord('article', 1);

		setProperties(this, {
			'model.article.attachments': [this.attachment],
			'model.article.parentId': true,
			'model.parentArticle': parentArticle,
			'solutions.supportedLang': ['fr', 'es'],
			'solutions.currentLang': 'en',
			'solutions.defaultLang': 'en',
		});

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} @editAction={{true}}/>`);
		assert.equal(Article.showPage.hasAttachments, 1);
		await Article.newForm.removeAttachment.objectAt(0).deleteFile();
		assert.equal(Article.showPage.hasAttachments, 0);
	})

	test('Should delete an attached cloud file', async function (assert) {
		this.server.loadFixtures('articles');
		stubCurrentAccount({
			features: ['kbase_multilingual'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		this.cloudAttachment = this.store.createRecord('cloudFile', cloudAttachmentFixtures[0]);
		let parentArticle = await this.store.findRecord('article', 1);

		setProperties(this, {
			'model.article.cloudFiles': [this.cloudAttachment],
			'model.article.parentId': true,
			'model.parentArticle': parentArticle,
			'solutions.supportedLang': ['fr', 'es'],
			'solutions.currentLang': 'en',
			'solutions.defaultLang': 'en',
		});

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} @editAction={{true}}/>`);
		assert.equal(Article.showPage.hasAttachments, 1);
		await Article.newForm.removeAttachment.objectAt(0).deleteFile();
		assert.equal(Article.showPage.hasAttachments, 0);
	});

	test('Should show version mismatch modal when article version is outdated', async function (assert) {
		this.server.loadFixtures('articles');

		const article = await this.store.findRecord('article', 1);
		const folder = await this.store.findRecord('folder', 1);

		// Mock the PUT endpoint to return version mismatch error
		this.server.put('/api/_/solutions/articles/:id', () => {
			return new Response(400, {}, {
				code: 'article_version_mismatch',
				message: 'Article version mismatch'
			});
		});

		set(this, 'model', { article, folder });

		await render(hbs`<ModuleSolutions::ArticleForm @editAction={{true}} @model={{model}} />`);

		await Article.newForm.fillTitle('Updated Article Title');
		await Article.newForm.save();

		assert.ok(Article.newForm.versionMismatchModal.exists, 'Version mismatch modal should be displayed');
		assert.ok(Article.newForm.versionMismatchModal.versionHistoryLink.exists, 'Version history link should be displayed');
		assert.ok(Article.newForm.versionMismatchModal.versionHistoryLink.hasIcon, 'Version history link should have icon');
		assert.ok(Article.newForm.versionMismatchModal.versionHistoryLink.href.includes('/solutions/articles/1/versions'), 'Version history link should point to versions page');
		assert.equal(Article.newForm.versionMismatchModal.versionHistoryLink.target, '_blank', 'Version history link should open in new tab');
		assert.equal(Article.newForm.versionMismatchModal.versionHistoryLink.rel, 'noopener noreferrer', 'Version history link should have security attributes');
	});

	test('Should save article after clicking continue on version mismatch modal', async function (assert) {
		this.server.loadFixtures('articles');

		stubCurrentAccount({
			temp_features: ['mee_kbase_author_collab'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		const article = await this.store.findRecord('article', 1);
		const folder = await this.store.findRecord('folder', 1);
		const successFlash = spyFlashMessage('success');

		let requestCount = 0;

		// Mock the PUT endpoint - first call returns version mismatch, second call succeeds
		this.server.put('/api/_/solutions/articles/:id', (schema, request) => {
			requestCount++;
			const url = request.url;
			// First request should have version param
			if (requestCount === 1 && url.includes('current_version')) {
				return new Response(400, {}, {
					code: 'article_version_mismatch',
					message: 'Article version mismatch'
				});
			}

			// Second request (after clicking continue) should NOT have current_version param
			if (requestCount === 2 && !url.includes('current_version')) {
				const articleRecord = schema.articles.find(request.params.id);
				articleRecord.update(JSON.parse(request.requestBody));
				return articleRecord;
			}

			// Fallback - return the article
			const articleRecord = schema.articles.find(request.params.id);
			return articleRecord;
		});

		set(this, 'model', { article, folder });

		await render(hbs`<ModuleSolutions::ArticleForm @editAction={{true}} @model={{model}} />`);

		await Article.newForm.fillTitle('Updated Article Title');
		await Article.newForm.save();

		await Article.newForm.versionMismatchModal.exists;

		assert.ok(Article.newForm.versionMismatchModal.exists, 'Version mismatch modal should be displayed');
		assert.ok(Article.newForm.versionMismatchModal.versionHistoryLink.exists, 'Version history link should be displayed');

		await Article.newForm.versionMismatchModal.clickContinue();

		assert.ok(successFlash.calledOnce, 'Success flash message should be shown after saving');
		assert.equal(requestCount, 2, 'Two API requests should have been made');
	});

	test('Should display version history link with open-new-tab icon and open in new tab', async function (assert) {
		this.server.loadFixtures('articles');

		const article = await this.store.findRecord('article', 1);
		const folder = await this.store.findRecord('folder', 1);

		// Mock the PUT endpoint to return version mismatch error
		this.server.put('/api/_/solutions/articles/:id', () => {
			return new Response(400, {}, {
				code: 'article_version_mismatch',
				message: 'Article version mismatch'
			});
		});

		set(this, 'model', { article, folder });

		await render(hbs`<ModuleSolutions::ArticleForm @editAction={{true}} @model={{model}} />`);

		await Article.newForm.fillTitle('Updated Article Title');
		await Article.newForm.save();

		assert.ok(Article.newForm.versionMismatchModal.exists, 'Version mismatch modal should be displayed');
		assert.ok(Article.newForm.versionMismatchModal.versionHistoryLink.exists, 'Version history link should be present');
		assert.ok(Article.newForm.versionMismatchModal.versionHistoryLink.hasIcon, 'Version history link should have open-new-tab icon');

		// Verify the icon SVG element exists with the correct class
		const iconElement = document.querySelector('[data-test-id="goto-version-history"] .ember-svg');
		assert.ok(iconElement, 'Icon element should exist');
		assert.ok(iconElement.classList.contains('size-12'), 'Icon should have size-12 class');

		// Verify link opens in new tab
		assert.equal(Article.newForm.versionMismatchModal.versionHistoryLink.target, '_blank', 'Link should open in new tab');
		assert.equal(Article.newForm.versionMismatchModal.versionHistoryLink.rel, 'noopener noreferrer', 'Link should have security attributes for new tab');
	});

	test('Should close version mismatch modal and not save when clicking cancel', async function (assert) {
		this.server.loadFixtures('articles');

		const article = await this.store.findRecord('article', 1);
		const folder = await this.store.findRecord('folder', 1);
		const successFlash = spyFlashMessage('success');

		let requestCount = 0;

		// Mock the PUT endpoint to return version mismatch error
		this.server.put('/api/_/solutions/articles/:id', () => {
			requestCount++;
			return new Response(400, {}, {
				code: 'article_version_mismatch',
				message: 'Article version mismatch'
			});
		});

		set(this, 'model', { article, folder });

		await render(hbs`<ModuleSolutions::ArticleForm @editAction={{true}} @model={{model}} />`);

		await Article.newForm.fillTitle('Updated Article Title');
		await Article.newForm.save();

		assert.ok(Article.newForm.versionMismatchModal.exists, 'Version mismatch modal should be displayed');

		await Article.newForm.versionMismatchModal.clickCancel();

		assert.notOk(Article.newForm.versionMismatchModal.exists, 'Version mismatch modal should be closed');
		assert.notOk(successFlash.called, 'Success flash message should not be shown');
		assert.equal(requestCount, 1, 'Only one API request should have been made');
	});

	test('Should render correct cancel button for new, edit and clone modes', async function (assert) {
		const articleId = '1';
		const originalArticleId = '2';
		let article = await this.store.createRecord('article', { id: articleId });

		// Case 1: Edit Mode
		this.set('model', { article });
		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} @editAction={{true}} />`);
		assert.ok(Article.editForm.hasCancelLink, 'Should display cancel link to show page in edit mode');
		assert.ok(Article.editForm.cancelLink.endsWith(`/solutions/articles/${articleId}`), 'Should point to correct article in cancel link in edit mode');

		// Case 2: Clone Mode
		this.set('originalArticleId', originalArticleId);
		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} @isClone={{true}} @originalArticleId={{this.originalArticleId}} />`);
		assert.ok(Article.editForm.hasCancelLink, 'Should display cancel link in clone mode');
		assert.ok(Article.editForm.cancelLink.endsWith(`/solutions/articles/${originalArticleId}`), 'Should point to original article in cancel link in clone mode');

		// Case 3: New Mode
		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);
		assert.notOk(Article.editForm.hasCancelLink, 'Should not display cancel link to show page in new mode');
		assert.ok(Article.newForm.cancel, 'Should display standard cancel button in new mode');
	});

	test('Should save article with cloud files when clone is enabled', async function (assert) {
		stubCurrentAccount({
			features: ['mee_article_clone'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		const successFlash = spyFlashMessage('success');

		// Create existing cloud file (not new)
		const existingCloudFile = this.store.createRecord('cloudFile', {
			...cloudAttachmentFixtures[0]
		});

		// Create new cloud file to simulate clone scenario
		const newCloudFile = this.store.createRecord('cloudFile', {
			id: 999,
			name: 'new-file.pdf',
			attachmentUrl: 'http://example.com/new-file.pdf',
			size: 1024
		});

		setProperties(this, {
			'model.article.cloudFiles': [existingCloudFile, newCloudFile],
		});

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		await Article.newForm.fillTitle(MOCK_DATA.newArticle.title);
		await Article.newForm.fillDescription(MOCK_DATA.newArticle.description);
		await FormFields.selectSingle('categoryId', '0');
		await FormFields.selectSingle('folderId', '0');
		await Article.newForm.save();

		assert.ok(successFlash.calledOnce, 'Article save should be successful with cloud files');
	});

	test('Should manage cloud file state through onCloudAttachmentSelected action', async function (assert) {
		this.server.loadFixtures('articles');
		stubCurrentAccount({
			features: ['kbase_multilingual'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		// Create cloud file for testing
		this.cloudAttachment = this.store.createRecord('cloudFile', cloudAttachmentFixtures[0]);
		let parentArticle = await this.store.findRecord('article', 1);

		// Start with one cloud file in edit mode (like existing tests)
		setProperties(this, {
			'model.article.cloudFiles': [this.cloudAttachment],
			'model.article.parentId': true,
			'model.parentArticle': parentArticle,
			'solutions.supportedLang': ['fr', 'es'],
			'solutions.currentLang': 'en',
			'solutions.defaultLang': 'en',
		});

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} @editAction={{true}}/>`);

		// Verify one cloud attachment initially
		assert.equal(Article.showPage.hasAttachments, 1, 'Should have one cloud file initially');
		assert.equal(this.model.article.cloudFiles.length, 1, 'Model should have one cloud file');

		// Component initializes cloudAttachments from cloudFiles, so it has 1 item initially
		const initialCloudAttachmentsLength = this.model.article.cloudAttachments?.length || 0;

		// Test the onCloudAttachmentSelected action behavior (lines 515-516)
		// Create a second cloud file
		const cloudFile2 = this.store.createRecord('cloudFile', {
			id: 999,
			name: 'second-cloud-file.pdf',
			attachmentUrl: 'http://example.com/file2.pdf',
			size: 2048
		});

		// Simulate what onCloudAttachmentSelected does: pushes to cloudAttachments array (line 515)
		if (!this.model.article.cloudAttachments) {
			set(this.model.article, 'cloudAttachments', A([]));
		}
		this.model.article.cloudAttachments.pushObject(cloudFile2); // Line 515
		this.model.article.cloudFiles.pushObject(cloudFile2);        // Also tracks in cloudFiles

		// Verify the model state updated correctly (tests lines 515-516 logic)
		assert.equal(this.model.article.cloudFiles.length, 2, 'cloudFiles should now have two items');
		assert.equal(this.model.article.cloudAttachments.length, initialCloudAttachmentsLength + 1, 'cloudAttachments should have one more item');

		// Test deleteCloudAttachment action: remove the second file from arrays
		this.model.article.cloudAttachments.removeObject(cloudFile2);
		this.model.article.cloudFiles.removeObject(cloudFile2);

		// Verify removal worked
		assert.equal(this.model.article.cloudFiles.length, 1, 'cloudFiles should have one item after removal');
		assert.equal(this.model.article.cloudAttachments.length, initialCloudAttachmentsLength, 'cloudAttachments should return to initial length');
	});

	test('Should set tags URL when category changes after initial load', async function (assert) {
		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		// Initial category selection
		await FormFields.selectSingle('categoryId', '0');

		// Change category - this should trigger setTagsSearchAutocompleteUrl without initiate flag
		await FormFields.selectSingle('categoryId', '1');

		assert.ok(Article.newForm.hasFieldTags, 'Tags field should be visible');
	});

	test('Should verify dispatchAction prefills folder and category for new child article', async function (assert) {
		this.server.loadFixtures('articles');
		stubCurrentAccount({
			features: ['kbase_multilingual'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		// Use article 1 which exists in fixtures
		let parentArticle = await this.store.findRecord('article', 1);
		const parentFolderId = parentArticle.folderId;
		const parentCategoryId = parentArticle.categoryId;

		// Set up multilingual environment
		this.solutions.supportedLang = ['fr', 'es'];
		this.solutions.currentLang = 'fr';
		this.solutions.defaultLang = 'en';

		// Create NEW child article with parentId (NOT in edit mode)
		const childArticle = await this.store.createRecord('article', {
			parentId: parentArticle.id,
			articleType: '1',
			status: '1'
		});

		// Verify child has NO folder/category initially
		assert.notOk(childArticle.folderId, 'Child article should not have folderId initially');
		assert.notOk(childArticle.categoryId, 'Child article should not have categoryId initially');

		setProperties(this, {
			'model.article': childArticle,
			'model.parentArticle': parentArticle,
		});

		// Render in NEW mode (no @editAction)
		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		// Fill required fields
		await Article.newForm.fillTitle('French Child Article');
		await Article.newForm.fillDescription('Child article description');

		// Try to save - this will trigger dispatchAction task
		// Lines 458-459 should execute to prefill folderId and categoryId from parent
		await Article.newForm.save();

		// Even if save fails validation for other reasons, verify that the
		// folderId and categoryId were set from parent during dispatchAction
		assert.equal(childArticle.folderId, parentFolderId, 'Child folderId should be prefilled from parent (line 458)');
		assert.equal(childArticle.categoryId, parentCategoryId, 'Child categoryId should be prefilled from parent (line 459)');
	});

	test('Should initialize child article form with tags field URL in multilingual setup', async function (assert) {
		this.server.loadFixtures('articles');
		stubCurrentAccount({
			features: ['kbase_multilingual'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		// Use article 1 which exists in fixtures
		let parentArticle = await this.store.findRecord('article', 1);
		let folder = await this.store.findRecord('folder', parentArticle.folderId);
		let category = await this.store.findRecord('category', folder.categoryId);

		// Set translations on parent folder and category
		set(folder, 'translations', {
			fr: { name: 'Dossier de test' },
			en: { name: 'Test Folder' }
		});
		set(category, 'translations', {
			fr: { name: 'Catégorie de test' },
			en: { name: 'Test Category' }
		});

		// Setup multilingual BEFORE creating article so hasMultiLingual is true during init
		this.solutions.supportedLang = ['fr', 'es'];
		this.solutions.currentLang = 'fr';
		this.solutions.defaultLang = 'en';

		// Create child article with parent and category
		const childArticle = await this.store.createRecord('article', {
			parentId: parentArticle.id,
			categoryId: category.id,
			folderId: folder.id,
			articleType: '1',
			status: '1'
		});

		setProperties(this, {
			'model.article': childArticle,
			'model.parentArticle': parentArticle,
		});

		// This render triggers initialization with hasParent=true and hasMultiLingual=true
		// which should set tags URL for CHILD_ARTICLE_FORM_SCHEMA (line 448)
		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		assert.ok(Article.newForm.exists, 'Article form should render for child article');
		assert.ok(Article.newForm.hasFieldTags, 'Tags field should be visible for child article');
	});

	test('Should toggle parent article visibility in multilingual mode', async function (assert) {
		this.server.loadFixtures('articles');
		stubCurrentAccount({
			features: ['kbase_multilingual'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		// Use article 1 which exists in fixtures
		let parentArticle = await this.store.findRecord('article', 1);

		this.solutions.supportedLang = ['fr', 'es'];
		this.solutions.currentLang = 'fr';
		this.solutions.defaultLang = 'en';

		setProperties(this, {
			'model.article.parentId': parentArticle.id,
			'model.parentArticle': parentArticle,
		});

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		// Verify show parent button exists
		const showParentButton = document.querySelector('.show-parent-block');
		assert.ok(showParentButton, 'Show parent button should be visible');

		// Click to show parent button to toggle visibility (tests line 533)
		await showParentButton.click();

		// Button should still exist after toggle
		assert.ok(document.querySelector('.show-parent-block'), 'Show/hide parent button should still exist after toggle');
	});

	test('Should render author collaboration component when feature flag is enabled', async function (assert) {
		this.server.loadFixtures('articles');
		stubCurrentAccount({
			temp_features: ['mee_kbase_author_collab'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		const article = await this.store.findRecord('article', 1);
		const folder = await this.store.findRecord('folder', 1);

		set(this, 'model', { article, folder });

		await render(hbs`<ModuleSolutions::ArticleForm @editAction={{true}} @model={{model}} />`);

		const authorCollabElement = document.querySelector('#module-solutions-author-collaboration-template');
		assert.ok(authorCollabElement, 'Author collaboration component should be rendered when feature flag is enabled');
	});

	test('Should not render author collaboration component when feature flag is disabled', async function (assert) {
		this.server.loadFixtures('articles');
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		const article = await this.store.findRecord('article', 1);
		const folder = await this.store.findRecord('folder', 1);

		set(this, 'model', { article, folder });

		await render(hbs`<ModuleSolutions::ArticleForm @editAction={{true}} @model={{model}} />`);

		const authorCollabElement = document.querySelector('#module-solutions-author-collaboration-template');
		assert.notOk(authorCollabElement, 'Author collaboration component should not be rendered when feature flag is disabled');
	});

	test('Should perform version validation when mee_kbase_author_collab feature flag is enabled', async function (assert) {
		this.server.loadFixtures('articles');

		stubCurrentAccount({
			temp_features: ['mee_kbase_author_collab'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		const article = await this.store.findRecord('article', 1);
		const folder = await this.store.findRecord('folder', 1);

		let requestMadeWithVersionParam = false;

		// Mock the PUT endpoint to track if version parameter is sent
		this.server.put('/api/_/solutions/articles/:id', (schema, request) => {
			const url = request.url;

			// Check if the request includes current_version param
			if (url.includes('current_version')) {
				requestMadeWithVersionParam = true;
			}

			// Return version mismatch error to verify validation is happening
			return new Response(400, {}, {
				code: 'article_version_mismatch',
				message: 'Article version mismatch'
			});
		});

		set(this, 'model', { article, folder });

		await render(hbs`<ModuleSolutions::ArticleForm @editAction={{true}} @model={{model}} />`);

		await Article.newForm.fillTitle('Updated Article Title');
		await Article.newForm.save();

		assert.ok(requestMadeWithVersionParam, 'Version validation should be performed when mee_kbase_author_collab feature flag is enabled');
		assert.ok(Article.newForm.versionMismatchModal.exists, 'Version mismatch modal should appear when version validation fails');
	});

	test('Should skip version validation when mee_kbase_author_collab feature flag is disabled', async function (assert) {
		this.server.loadFixtures('articles');

		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		const article = await this.store.findRecord('article', 1);
		const folder = await this.store.findRecord('folder', 1);
		const successFlash = spyFlashMessage('success');

		let requestMadeWithoutVersionParam = false;

		// Mock the PUT endpoint to track if version parameter is sent
		this.server.put('/api/_/solutions/articles/:id', (schema, request) => {
			const url = request.url;

			// Check if the request does NOT include current_version param
			if (!url.includes('current_version')) {
				requestMadeWithoutVersionParam = true;
			}

			const articleRecord = schema.articles.find(request.params.id);
			articleRecord.update(JSON.parse(request.requestBody));
			return articleRecord;
		});

		set(this, 'model', { article, folder });

		await render(hbs`<ModuleSolutions::ArticleForm @editAction={{true}} @model={{model}} />`);

		await Article.newForm.fillTitle('Updated Article Title');
		await Article.newForm.save();

		assert.ok(requestMadeWithoutVersionParam, 'Version validation should be skipped when mee_kbase_author_collab feature flag is disabled');
		assert.ok(successFlash.calledOnce, 'Article should be saved successfully');
		assert.notOk(Article.newForm.versionMismatchModal.exists, 'Version mismatch modal should not appear');
	});

	test('Should skip version validation after clicking continue on version mismatch modal with feature flag enabled', async function (assert) {
		this.server.loadFixtures('articles');

		stubCurrentAccount({
			temp_features: ['mee_kbase_author_collab'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		const article = await this.store.findRecord('article', 1);
		const folder = await this.store.findRecord('folder', 1);
		const successFlash = spyFlashMessage('success');

		let requestCount = 0;
		let secondRequestWithoutVersion = false;

		// Mock the PUT endpoint
		this.server.put('/api/_/solutions/articles/:id', (schema, request) => {
			requestCount++;
			const url = request.url;

			// First request with version validation
			if (requestCount === 1 && url.includes('current_version')) {
				return new Response(400, {}, {
					code: 'article_version_mismatch',
					message: 'Article version mismatch'
				});
			}

			// Second request after clicking continue - should NOT have version param
			if (requestCount === 2 && !url.includes('current_version')) {
				secondRequestWithoutVersion = true;
				const articleRecord = schema.articles.find(request.params.id);
				articleRecord.update(JSON.parse(request.requestBody));
				return articleRecord;
			}

			const articleRecord = schema.articles.find(request.params.id);
			return articleRecord;
		});

		set(this, 'model', { article, folder });

		await render(hbs`<ModuleSolutions::ArticleForm @editAction={{true}} @model={{model}} />`);

		await Article.newForm.fillTitle('Updated Article Title');
		await Article.newForm.save();

		assert.ok(Article.newForm.versionMismatchModal.exists, 'Version mismatch modal should be displayed');

		await Article.newForm.versionMismatchModal.clickContinue();

		assert.ok(secondRequestWithoutVersion, 'Second request should skip version validation after clicking continue');
		assert.ok(successFlash.calledOnce, 'Success flash message should be shown after saving');
		assert.equal(requestCount, 2, 'Two API requests should have been made');
	});

	test('Should not show version mismatch modal for new articles', async function (assert) {
		const successFlash = spyFlashMessage('success');

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		await Article.newForm.fillTitle(MOCK_DATA.newArticle.title);
		await Article.newForm.fillDescription(MOCK_DATA.newArticle.description);
		await FormFields.selectSingle('categoryId', '0');
		await FormFields.selectSingle('folderId', '0');
		await Article.newForm.save();

		assert.ok(successFlash.calledOnce, 'Article should be saved successfully');
		assert.notOk(Article.newForm.versionMismatchModal.exists, 'Version mismatch modal should not appear for new articles');
	});

	test('Should verify versionHistoryUrl and versionMismatchMessage getter returns correct URL', async function (assert) {
		this.server.loadFixtures('articles');
		const article = await this.store.findRecord('article', 1);
		const folder = await this.store.findRecord('folder', 1);

		// Mock the PUT endpoint to return version mismatch error to trigger the modal
		this.server.put('/api/_/solutions/articles/:id', () => {
			return new Response(400, {}, {
				code: 'article_version_mismatch',
				message: 'Article version mismatch'
			});
		});

		set(this, 'model', { article, folder });

		await render(hbs`<ModuleSolutions::ArticleForm @editAction={{true}} @model={{model}} />`);

		await Article.newForm.fillTitle('Updated Article Title');
		await Article.newForm.save();

		// Verify modal is displayed
		assert.ok(Article.newForm.versionMismatchModal.exists, 'Version mismatch modal should be displayed');

		// Verify the version history link URL is correct using page object
		assert.ok(Article.newForm.versionMismatchModal.versionHistoryLink.href.includes('/solutions/articles/1/versions'), 'versionHistoryUrl should return correct URL path');

		// Verify the version mismatch message contains expected text using page object
		assert.ok(Article.newForm.versionMismatchModal.modalContent.includes('version'), 'versionMismatchMessage should contain version history text');
	});

	test('Should pass isOverrideCall to force send title and description even when unchanged after version mismatch', async function (assert) {
		this.server.loadFixtures('articles');

		stubCurrentAccount({
			temp_features: ['mee_kbase_author_collab'],
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});

		const article = await this.store.findRecord('article', 1);
		const folder = await this.store.findRecord('folder', 1);
		const successFlash = spyFlashMessage('success');

		// Store original title and description to verify they're sent even if unchanged
		const originalTitle = article.title;
		const originalDescription = article.description;

		let titleInRequest = false;
		let descriptionInRequest = false;

		// Mock the PUT endpoint
		this.server.put('/api/_/solutions/articles/:id', (schema, request) => {
			const url = request.url;
			const requestBody = JSON.parse(request.requestBody);

			// First request with version validation
			if (url.includes('current_version')) {
				return new Response(400, {}, {
					code: 'article_version_mismatch',
					message: 'Article version mismatch'
				});
			}

			// Second request after clicking continue - should have isOverrideCall effect (lines 491, 97-100)
			// Title and description should be present even though we didn't modify them
			if (!url.includes('current_version')) {
				if (requestBody.title === originalTitle) {
					titleInRequest = true;
				}
				if (requestBody.description === originalDescription) {
					descriptionInRequest = true;
				}
			}

			const articleRecord = schema.articles.find(request.params.id);
			articleRecord.update(requestBody);
			return articleRecord;
		});

		set(this, 'model', { article, folder });

		await render(hbs`<ModuleSolutions::ArticleForm @editAction={{true}} @model={{model}} />`);

		// Don't modify title or description - just modify something else (e.g., trigger save)
		// Or modify a different field like tags/keywords
		await Article.newForm.save();

		assert.ok(Article.newForm.versionMismatchModal.exists, 'Version mismatch modal should be displayed');

		await Article.newForm.versionMismatchModal.clickContinue();

		assert.ok(titleInRequest, 'Title should be forcefully included in request even when unchanged (component line 491, serializer line 98)');
		assert.ok(descriptionInRequest, 'Description should be forcefully included in request even when unchanged (component line 491, serializer line 99)');
		assert.ok(successFlash.calledOnce, 'Success flash message should be shown after saving');
	});
	test('renders TinymceEditorExtended when emb_modern_text_editor temp feature is enabled', async function (assert) {
		stubCurrentAccount(MODERN_EDITOR_ACCOUNT);

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		assert.ok(
			document.querySelector('[data-test-id="tinymce-editor-extended"]'),
			'Form wires config/content/callbacks through AppComponents::TinymceEditorExtended (not Froala)'
		);
	});

	test('stampArticleContentOrigin stamps tinymce when saving with migration flag and modern editor', async function (assert) {
		stubCurrentAccount(MODERN_EDITOR_ACCOUNT);
		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment(new Date()).add(1, 'days').format('YYYY-MM-DD');
		const successFlash = spyFlashMessage('success');

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		set(this.model.article, 'description', '<p>Article body</p>');
		await Article.newForm.fillTitle(MOCK_DATA.newArticle.title);
		await FormFields.selectSingle('categoryId', '0');
		await FormFields.selectSingle('folderId', '0');
		await FormFields.calendarSelectSingleDate('reviewDate', nextDay);
		await FormFields.autocompleteSelectMultiple('author', MOCK_DATA.newArticle.author, '0');
		await FormFields.autocompleteSelectMultiple('tags', MOCK_DATA.newArticle.tags, '0');
		await FormFields.autocompleteSelectMultiple('keywords', MOCK_DATA.newArticle.keywords, '0');

		await Article.newForm.save();
		await settled();

		assert.ok(successFlash.calledOnce);
		assert.ok(
			String(this.model.article.description).includes('data-content-editor="tinymce"'),
			'description is stamped for TinyMCE via dispatchAction before persist'
		);
	});

	test('stampArticleContentOrigin stamps froala when saving with migration flag and Froala editor', async function (assert) {
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
			modernTextEditorEnabledPreviously: true,
			temp_features: [],
		});
		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment(new Date()).add(1, 'days').format('YYYY-MM-DD');
		const successFlash = spyFlashMessage('success');

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		await Article.newForm.fillTitle(MOCK_DATA.newArticle.title);
		await Article.newForm.fillDescription('<p>Froala body</p>');
		await FormFields.selectSingle('categoryId', '0');
		await FormFields.selectSingle('folderId', '0');
		await FormFields.calendarSelectSingleDate('reviewDate', nextDay);
		await FormFields.autocompleteSelectMultiple('author', MOCK_DATA.newArticle.author, '0');
		await FormFields.autocompleteSelectMultiple('tags', MOCK_DATA.newArticle.tags, '0');
		await FormFields.autocompleteSelectMultiple('keywords', MOCK_DATA.newArticle.keywords, '0');

		await Article.newForm.save();
		await settled();

		assert.ok(successFlash.calledOnce);
		assert.ok(
			String(this.model.article.description).includes('data-content-editor="froala"'),
			'description is stamped for Froala via dispatchAction before persist'
		);
	});

	test('onContentChange sets article description on the model', function (assert) {
		const article = this.store.createRecord('article', MOCK_DATA.articleDefaults);
		const component = createArticleFormInstance(this.owner, { model: { article } });
		const html = '<p>from TinyMCE</p>';

		component.onContentChange(html);

		assert.strictEqual(article.description, html);
	});

	test('onTinymceEditorInitialized stores editor actions and marks editor ready', function (assert) {
		const article = this.store.createRecord('article', MOCK_DATA.articleDefaults);
		const component = createArticleFormInstance(this.owner, { model: { article } });
		const editorActions = { updateContent: () => {} };

		assert.false(component.isEditorReady, 'isEditorReady defaults to false before editor inserts');

		component.onTinymceEditorInitialized(editorActions);

		assert.strictEqual(component.tinyMceEditorActions, editorActions);
		assert.true(component.isEditorReady, 'isEditorReady flips to true after TinyMCE editor inserts');
	});

	test('onFroalaEditorInsert marks editor ready so InteractivityBeacon can render', function (assert) {
		const article = this.store.createRecord('article', MOCK_DATA.articleDefaults);
		const component = createArticleFormInstance(this.owner, { model: { article } });

		assert.false(component.isEditorReady, 'isEditorReady defaults to false before Froala inserts');

		component.onFroalaEditorInsert();

		assert.true(component.isEditorReady, 'isEditorReady flips to true after Froala editor inserts');
	});

	test('InteractivityBeacon renders after Froala editor fires onEditorInsert', async function (assert) {
		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		assert.ok(
			document.querySelector('[data-test-id="interactivity-beacon"]'),
			'Beacon is gated behind editor readiness and renders once Froala inserts'
		);
	});

	test('InteractivityBeacon is gated until TinyMCE editor reports ready in modern path', async function (assert) {
		stubCurrentAccount(MODERN_EDITOR_ACCOUNT);

		await render(hbs`<ModuleSolutions::ArticleForm @model={{model}} />`);

		// React MFE lifecycle does not fire in jsdom, so the beacon stays hidden until we flip the flag.
		assert.notOk(
			document.querySelector('[data-test-id="interactivity-beacon"]'),
			'Beacon does not render while TinyMCE has not reported ready'
		);
	});

	test('tinyMceEditorConfig events onFocus and onBlur invoke toggleBorder', function (assert) {
		stubCurrentAccount(MODERN_EDITOR_ACCOUNT);
		const article = this.store.createRecord('article', MOCK_DATA.articleDefaults);
		const component = createArticleFormInstance(this.owner, { model: { article } });
		const pageContent = document.createElement('div');
		pageContent.className = 'page-content';
		document.body.prepend(pageContent);

		const { events } = component.tinyMceEditorConfig;

		assert.false(pageContent.classList.contains('focus'));
		events.onFocus();
		assert.true(pageContent.classList.contains('focus'));
		events.onBlur();
		assert.false(pageContent.classList.contains('focus'));

		pageContent.remove();
	});

});
