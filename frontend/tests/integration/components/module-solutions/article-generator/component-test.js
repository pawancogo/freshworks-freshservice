import Service from '@ember/service';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupMirageTracker } from 'freshservice/tests/lib/utils';
import sinon from 'sinon';
import { GENERATE_END_POINT, MAX_RETRY_SUBSCRIPTION } from 'freshservice/constants/solutions/article-generation';
import ArticleGenerator from 'freshservice/tests/pages/components/module-solutions/article-generator';

const MOCK_GENERATED_RESPONSE = {
	success: {
		"msg":'{"message_id": "success"}'
	},
	successWithDiv:{
		"msg":'{"message_id": "successWithDiv"}'
	},
	errors:{
		inErrorCode:{
			"msg":'{"message_id": "errorCode"}'
		},
		inErrorMessage:{
			"msg":'{"message_id": "errorMessage"}'
		},
		inGeneratedText:{
			"msg":'{"message_id": "errorInGeneratedText"}'
		},
		parseError:{
			"msg":'{"message_id": "parseError"}'
		},
		emptySocketMessage:{
			"msg":'{}'
		},
		missingMessage:{
			"msg":'{"message_id": "missingMessage"}'
		},
		internalError:{
			"msg":'{"message_id": "internalError"}'
		}
	}
};

class MockSolutionArticleRtsService extends Service {

	subscribeChannel(){

	}

	getTracerIndex(){
		return 1;
	}
}

module('Integration | Component | module-solutions/article-generator', function(hooks) {

	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(){
		this.owner.register('service:sockets.solution-article-rts', MockSolutionArticleRtsService);
		this.solutionArticleRTS = this.owner.lookup('service:sockets.solution-article-rts');
		this.set('model', {article: {}});
		this.set('isEmptyArticle', true);
		this.set('editAction', false);
		this.set('fillFreddyGeneratedArticle', sinon.spy());
		this.set('disableEditorActions', function(){/* Do nothing */});
		this.set('prompt', null);
	});

	test('Should render article generator component', async function(assert) {
		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		assert.ok(ArticleGenerator.generator.isVisible, 'displays article generator component');
		assert.ok(ArticleGenerator.generator.promptWithText.isVisible, 'displays prompt with sub text');
		assert.notOk(ArticleGenerator.generator.loader.isVisible, 'loader not displayed');
	});

	test('should include article_id in generate payload when articleModel has id', async function(assert) {
		setupMirageTracker(this.server);

		const subscribeChannel = function(channelName, channelSubscribeCallback) {
			channelSubscribeCallback();
		};

		this.set('solutionArticleRTS.subscribeChannel', subscribeChannel);
		this.set('model', { article: { id: 42 } });

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput('zoom issues');
		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		const generateRequest = this.server.pretender.handledRequests.find((req) =>
			req.url.includes(`/api/_/${GENERATE_END_POINT}`)
		);
		assert.ok(generateRequest, 'generate request recorded');

		const generatePayload = JSON.parse(generateRequest.requestBody);
		assert.strictEqual(
			generatePayload.context.article_id,
			42,
			'article_id is sent for copilot callback workspace resolution'
		);
	});

	test('should generate for prompt from query param', async function(assert) {
		this.set('prompt', 'vpn issues');

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);


		assert.ok(ArticleGenerator.generator.loader.isVisible, 'displays article generator loader');
	});

	test('should show overwrite modal if article content exsits', async function(assert) {
		this.set('isEmptyArticle', false);

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput('vpn issues');

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		assert.ok(ArticleGenerator.isOverwriteModalVisible, 'displays overwrite modal');
		await ArticleGenerator.submitOverwriteModal();

		assert.ok(ArticleGenerator.generator.loader.isVisible, 'displays article generator loader after submit modal');
	});

	test('should show error if entered value is less than min length', async function(assert) {

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput('    ');

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		assert.ok(ArticleGenerator.generator.promptWithText.isErrorVisible, 'displays error message');
		await ArticleGenerator.generator.promptWithText.clickClearButton();

		assert.notOk(ArticleGenerator.generator.promptWithText.isErrorVisible, 'error message removed');
	});

	test('should omit article_id and update freddy generated response', async function(assert) {
		setupMirageTracker(this.server);

		const subscribeChannel = function(channelName, channelSubscribeCallback, options){
			channelSubscribeCallback();
			options.messageHandler(MOCK_GENERATED_RESPONSE.success)
		}

		this.set('solutionArticleRTS.subscribeChannel', subscribeChannel);

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput('zoom issues');

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		const generateRequest = this.server.pretender.handledRequests.find((req) =>
			req.url.includes(`/api/_/${GENERATE_END_POINT}`)
		);
		assert.ok(generateRequest, 'generate request recorded');

		const generatePayload = JSON.parse(generateRequest.requestBody);
		assert.notOk(
			Object.prototype.hasOwnProperty.call(generatePayload.context, 'article_id'),
			'article_id key is not present on context without persisted article'
		);
		assert.ok(this.fillFreddyGeneratedArticle.calledOnce, 'updateFreddyGeneratedArticle method called after receiving response');

	});

	test('should show danger flash message if channel subscription fails after retry', async function(assert) {

		const subscribeChannelSpy = sinon.spy(function(channelName, channelSubscribeCallback){
			channelSubscribeCallback('error - something went wrong');
		})

		this.set('solutionArticleRTS.subscribeChannel', subscribeChannelSpy);

		const dangerSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t("fs.errors.something_went_wrong"), 'displays "something went wrong" message');
		});

		this.set('flashMessages', this.owner.lookup('service:flashMessages'));

		this.flashMessages.danger = dangerSpy;

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput('zoom issues');

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		assert.ok(dangerSpy.calledOnce, 'danger flash message shown on failed channel subscription');

		assert.equal(subscribeChannelSpy.callCount, MAX_RETRY_SUBSCRIPTION+1, `Retries subscription ${MAX_RETRY_SUBSCRIPTION} times`);
	});

	test('should show error message on invalid data provided to "generate" api', async function(assert) {

		const INVALID_TOPIC = 'mock-error'; //consider this as the invlid data

		const subscribeChannel = (channelName, channelSubscribeCallback)=>{
			channelSubscribeCallback();
		}

		this.set('solutionArticleRTS.subscribeChannel', subscribeChannel);

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput(INVALID_TOPIC);

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		assert.ok(ArticleGenerator.generator.promptWithText.isErrorVisible, 'error message is shown');

		assert.equal(ArticleGenerator.generator.promptWithText.errorText, this.intl.t("fs.errors.something_went_wrong"), '"something went wrong" message is displayed');
	});
	test('should show respective error message if generated response contains error.code', async function(assert) {
		const DUMMY_INPUT = 'abc';

		const subscribeChannel = function(channelName, channelSubscribeCallback, options){
			channelSubscribeCallback();
			options.messageHandler(MOCK_GENERATED_RESPONSE.errors.inErrorCode)
		}

		this.set('solutionArticleRTS.subscribeChannel', subscribeChannel);

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput(DUMMY_INPUT);

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		assert.ok(ArticleGenerator.generator.promptWithText.isErrorVisible, 'Error in error.code identified');

		assert.equal(ArticleGenerator.generator.promptWithText.errorText, this.intl.t("fs.solutions.article.freddy_article_generator.errors.ood", { prompt: DUMMY_INPUT }), 'respective error message is displayed');
	});

	test('should show respective error message if generated response contains error.message', async function(assert) {
		const DUMMY_INPUT = 'abc';

		const subscribeChannel = function(channelName, channelSubscribeCallback, options){
			channelSubscribeCallback();
			options.messageHandler(MOCK_GENERATED_RESPONSE.errors.inErrorMessage);
		}

		this.set('solutionArticleRTS.subscribeChannel', subscribeChannel);

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput(DUMMY_INPUT);

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		assert.ok(ArticleGenerator.generator.promptWithText.isErrorVisible, 'Error in error.message identified');

		assert.equal(ArticleGenerator.generator.promptWithText.errorText, 'something went wrong', '"something went wrong" error message is displayed');

	});
	test('should show respective error message if generated response contains error in generated_text', async function(assert) {
		const DUMMY_INPUT = 'abc';

		const subscribeChannel = function(channelName, channelSubscribeCallback, options){
			channelSubscribeCallback();
			options.messageHandler(MOCK_GENERATED_RESPONSE.errors.inGeneratedText);
		}

		this.set('solutionArticleRTS.subscribeChannel', subscribeChannel);

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput(DUMMY_INPUT);

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		assert.ok(ArticleGenerator.generator.promptWithText.isErrorVisible, 'Error in generated_text identified');

		assert.equal(ArticleGenerator.generator.promptWithText.errorText, this.intl.t("fs.solutions.article.freddy_article_generator.errors.ood"), 'respective error message is displayed');
	});

	test('should parse article containing div and <article start> splitter', async function(assert) {
		const DUMMY_INPUT = 'abc';

		const subscribeChannel = function(channelName, channelSubscribeCallback, options){
			channelSubscribeCallback();
			options.messageHandler(MOCK_GENERATED_RESPONSE.successWithDiv);
		}

		this.set('solutionArticleRTS.subscribeChannel', subscribeChannel);

		const fillGeneratedArticleSpy = sinon.spy(({title, descriptionHtml})=>{
			assert.equal(title, DUMMY_INPUT, 'given title matches with the generated title');
			assert.equal(descriptionHtml, '<section class="gpt_content"> <div style="padding: 8px 0px;">Test article</div></section>', 'description matches with the generated description');
		})
		this.set('fillFreddyGeneratedArticle', fillGeneratedArticleSpy)

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput(DUMMY_INPUT);

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		assert.ok(fillGeneratedArticleSpy.calledOnce, 'sucessfully parsed article containing div and <article start> splitter');
	});

	test('should show parse error if error while parsing', async function(assert) {
		const DUMMY_INPUT = 'abc';

		const subscribeChannel = function(channelName, channelSubscribeCallback, options){
			channelSubscribeCallback();
			options.messageHandler(MOCK_GENERATED_RESPONSE.errors.parseError);
		}

		this.set('solutionArticleRTS.subscribeChannel', subscribeChannel);

		this.set('editAction', true);
		this.set('model', {article: { id: 1 }});

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput(DUMMY_INPUT);

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		assert.ok(ArticleGenerator.generator.promptWithText.isErrorVisible, 'parse error identified');

		assert.equal(ArticleGenerator.generator.promptWithText.errorText, this.intl.t("fs.solutions.article.freddy_article_generator.errors.parse_issue"), 'parse error message is displayed');
	});

	test('should subscribe channel only on first prompt submit', async function(assert) {
		const DUMMY_INPUT = 'abc';

		const subscribeChannelSpy = sinon.spy(function(channelName, channelSubscribeCallback, options){
			channelSubscribeCallback();
			options.messageHandler(MOCK_GENERATED_RESPONSE.successWithDiv);
		})

		this.set('solutionArticleRTS.subscribeChannel', subscribeChannelSpy);

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput(DUMMY_INPUT);

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		//Reset
		await ArticleGenerator.generator.promptWithText.clickClearButton();

		await ArticleGenerator.generator.promptWithText.fillInput(DUMMY_INPUT);

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		assert.ok(subscribeChannelSpy.calledOnce, 'subscribe channel called only once');
	});

	test('should show error if message id not found in the incomming socket message', async function(assert) {
		const DUMMY_INPUT = 'abc';

		const subscribeChannel = function(channelName, channelSubscribeCallback, options){
			channelSubscribeCallback();
			options.messageHandler(MOCK_GENERATED_RESPONSE.errors.emptySocketMessage);
		}

		this.set('solutionArticleRTS.subscribeChannel', subscribeChannel);

		this.set('editAction', true);
		this.set('model', {article: { id: 1 }});

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput(DUMMY_INPUT);

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		assert.ok(ArticleGenerator.generator.promptWithText.isErrorVisible, 'error displayed');

		assert.equal(ArticleGenerator.generator.promptWithText.errorText, this.intl.t("fs.errors.something_went_wrong"), '"something went wrong" message is displayed');
	});

	test('should show error if message not found for requested message id', async function(assert) {
		const DUMMY_INPUT = 'abc';

		const subscribeChannel = function(channelName, channelSubscribeCallback, options){
			channelSubscribeCallback();
			options.messageHandler(MOCK_GENERATED_RESPONSE.errors.missingMessage);
		}

		this.set('solutionArticleRTS.subscribeChannel', subscribeChannel);

		this.set('editAction', true);
		this.set('model', {article: { id: 1 }});

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput(DUMMY_INPUT);

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		assert.ok(ArticleGenerator.generator.promptWithText.isErrorVisible, 'error displayed');

		assert.equal(ArticleGenerator.generator.promptWithText.errorText, this.intl.t("fs.errors.something_went_wrong"), '"something went wrong" message is displayed');
	});

	test('should show error if fetch message api fails', async function(assert) {
		const DUMMY_INPUT = 'abc';

		const subscribeChannel = function(channelName, channelSubscribeCallback, options){
			channelSubscribeCallback();
			options.messageHandler(MOCK_GENERATED_RESPONSE.errors.internalError);
		}

		this.set('solutionArticleRTS.subscribeChannel', subscribeChannel);

		this.set('editAction', true);
		this.set('model', {article: { id: 1 }});

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput(DUMMY_INPUT);

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		assert.ok(ArticleGenerator.generator.promptWithText.isErrorVisible, 'error displayed');

		assert.equal(ArticleGenerator.generator.promptWithText.errorText, this.intl.t("fs.errors.something_went_wrong"), '"something went wrong" message is displayed');
	});

	test('should block page unload while generating article', async function(assert) {
		const DUMMY_INPUT = 'abc';

		const subscribeChannel = function(channelName, channelSubscribeCallback){
			channelSubscribeCallback();
		}

		this.set('solutionArticleRTS.subscribeChannel', subscribeChannel);

		const preventDefaultSpy = sinon.spy(()=>{/* do nothing */});

		const eventProperties = {
			preventDefault: preventDefaultSpy, returnValue: ''
		}

		await render(hbs`<ModuleSolutions::ArticleGenerator
			@isEditArticle = {{this.editAction}}
			@isArticleEmpty = {{this.isEmptyArticle}}
			@articleModel = {{this.model.article}}
			@updateFreddyGeneratedArticle = {{this.fillFreddyGeneratedArticle}}
			@disableEditorActions = {{this.disableEditorActions}}
			@promptFromQuery = {{this.prompt}}
		/>`);

		await ArticleGenerator.generator.promptWithText.fillInput(DUMMY_INPUT);

		await ArticleGenerator.generator.promptWithText.clickSearchButton();

		await ArticleGenerator.triggerPageUnload(eventProperties);

		assert.ok(preventDefaultSpy.calledOnce, 'preventDefault called from unload event');
	});

});
