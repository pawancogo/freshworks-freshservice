import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import {render, settled, waitFor, waitUntil} from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import faker from 'faker';
import { set } from '@ember/object';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubRTS, destroyRTS } from 'freshservice/tests/lib/stub-rts';
import sinon from 'sinon';
import { TRANSLATE_SELECTORS, FreddyTranslatorObj } from 'freshservice/tests/pages/components/app-components/freddy/translations';

const translateResponse = ({ freddyTranslationService, requestBody, errorCode = false, returnResponse = false }) => {
	const channelName = requestBody.context.channel_name;
	const response = { ...requestBody, error_messages: []};

	if(!errorCode) {
		// texts is sent as array of segments; return translated_text as array of same length
		response.messages = response.messages.map((message) => {
			const texts = Array.isArray(message.texts) ? message.texts : [];
			return {
				ref: message.ref,
				translated_text: texts.map((text) => `${text} - Translated`)
			};
		});
	} else {
		response.error_messages = response.messages.map(message => {
			return {ref: message.ref, code: errorCode}
		});
		response.messages = [];
	}
	if(returnResponse) {
		return { channelName, response };
	}
	setTimeout(() => freddyTranslationService.socket._socketActionsRts.rtsInstance.pushMockMessage(channelName, response), 100);
};

const setupLanguageDetection = ({ freddyTranslationService, request, isReliable = true, isUnsupported = false }) => {
	const requestBody = JSON.parse(request.requestBody);
	const channelName = requestBody.context.channel_name;

	const response = {
		context: requestBody.context,
		messages: requestBody.messages.map(message => {
			return {
				ref: message.ref,
				detected_language: isUnsupported 
				? '-' 
				: message.text === 'send en' ? 'en' : 'es',
				is_reliable: isReliable
			}
		}),
		error_messages: []
	}
	setTimeout(() => freddyTranslationService.socket._socketActionsRts.rtsInstance.pushMockMessage(channelName, response), 100);

};

const renderComponent = async () => {
	await render(hbs`
		<AppComponents::Freddy::Translate
			@model            = {{this.modelObject}}
			@attributeName    = "content"
			@isRichText       = {{true}}
			@detectedLanguage = {{this.detectedLanguage}}/>`);
}

const renderAndTranslate = async () => {
	await renderComponent.call(this);
	await waitFor(TRANSLATE_SELECTORS.TRANSLATE_BTN);
	await FreddyTranslatorObj.clickTranslateButton();
}

const stubAutoTranslateAccount = async () => {
	stubCurrentAccount({
		temp_features: ['freddy_translations', 'mee_auto_translate'],
		features: ['freddy_transations'],
		subscription: {},
		isFreddyCopilotEnabled: true,
		hasFreddyConfig: () => true,
	});
}

module('Integration | Component | Freddy Translate | Translations', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function(){

		stubCurrentAccount({
			temp_features: ['freddy_translations', 'itsm_lang_detection_reliability_check'],
			features: ['freddy_transations'],
			subscription: {},
			isFreddyCopilotEnabled: true,
			freddy_translations_enabled: true,
			hasFreddyConfig: () => true
		});

		stubCurrentUser({
			privileges: ['freddy_co_pilot']
		});

		this.rtsMock = stubRTS();
		const freddyTranslationService = this.owner.lookup('service:freddy.translations');
		set(this, 'store', this.owner.lookup('service:store'));

		this.server.post('/api/_/languages/translate', (schema, request) => {
			translateResponse({ freddyTranslationService, requestBody: JSON.parse(request.requestBody) });
			return {};
		});

		this.setProperties({
			modelObject      : { content: 'This is a test content' },
			detectedLanguage : 'es'
		});
	});

	hooks.afterEach(function(){
		destroyRTS();
	});

	module('Detection', function(hooks) {
		hooks.beforeEach(function() {
			this.set('detectedLanguage', null);
			const freddyTranslationService = this.owner.lookup('service:freddy.translations');
			this.server.post('/api/_/languages/detect', (schema, request) => {
				setupLanguageDetection({ freddyTranslationService, request, isReliable: true });
				return {};
			});
		})

		// 1. User with no copilot privileges should see the original content
		test('it should render the original content for non copilot users', async function(assert) {
			stubCurrentUser({ privileges: [] })
			await renderComponent.call(this);

			assert.equal(FreddyTranslatorObj.contentText, this.modelObject.content, 'Should render the original content');
			assert.notOk(FreddyTranslatorObj.isTranslateBtnVisible, 'Should not render the translate button');
		});

		// 2. Should start detecting if the parent detected language is not available
		test('it should start detecting if the parent detected language is not available', async function(assert) {
			const ftService = this.owner.lookup('service:freddy.translations');
			ftService.RTSStatusInfo.detect.messageHandler = sinon.spy(ftService.onDetect.bind(ftService));

			this.set('detectedLanguage', null);
			await settled();
			await renderComponent.call(this);
			await waitUntil(() => ftService.RTSStatusInfo.detect.messageHandler.calledOnce, { timeout: 3000 });
			assert.ok(ftService.RTSStatusInfo.detect.messageHandler.calledOnce, 'Should call the detect API');

			await waitFor(TRANSLATE_SELECTORS.TRANSLATE_BTN);
			assert.ok(FreddyTranslatorObj.isTranslateBtnVisible, 'Should render the translate button');
		});

		// 3. Should not show translate button if the detected language is user language
		test('it should not show translate button if the detected lanugage is the user\'s language', async function(assert) {
			this.set('modelObject', { content: 'send en' });

			const ftService = this.owner.lookup('service:freddy.translations');
			ftService.RTSStatusInfo.detect.messageHandler = sinon.spy(ftService.onDetect.bind(ftService));
			await settled();
			await renderComponent.call(this);
			await waitUntil(() => ftService.RTSStatusInfo.detect.messageHandler.calledOnce, { timeout: 3000 });
			assert.notOk(FreddyTranslatorObj.isTranslateBtnVisible, 'Should not render the translate button');
		});

	});

	// 4. Should render the translate button if detected language is different
  test('it should render the translate button is parent detected language is different', async function(assert) {
		await renderComponent.call(this);

		assert.equal(FreddyTranslatorObj.contentText, this.modelObject.content, 'Should render the original content');
		assert.ok(FreddyTranslatorObj.isTranslateBtnVisible, 'Should not render the translate button');
  });

	// 5. Should show the translated content if the user clicks on the translate button
	skip('it should show the translated content if the user clicks on the translate button', async function(assert) {

		await renderComponent.call(this);

		assert.ok(FreddyTranslatorObj.isTranslateBtnVisible, 'Should render the translate button');
		assert.equal(FreddyTranslatorObj.translateBtnText, this.intl.t('fs.freddy_translate.translate'), 'Should display the button text as translate');

		await FreddyTranslatorObj.clickTranslateButton();
		await waitFor(TRANSLATE_SELECTORS.IN_PROGRESS_BTN);

		assert.equal(FreddyTranslatorObj.translateBtnText, this.intl.t('fs.freddy_translate.translating'), 'Should display the button text as translating...');

		await waitUntil(() => FreddyTranslatorObj.contentText.includes('Translated'), { timeout: 2000 });
		assert.equal(FreddyTranslatorObj.contentText, `${this.modelObject.content} - Translated`, 'Should render the translated content');
		assert.equal(FreddyTranslatorObj.translateBtnText, this.intl.t('fs.freddy_translate.show_original'), 'Should change the button text to show original');
  });

	// 6. Should translate only text from the html content
	test('it should translate only text from the html content', async function(assert) {

		const listItems = [
			{ id: 't-1', content: 'First Point Item' },
			{ id: 't-2', content: 'Second Point Item' },
			{ id: 't-3', content: 'Third Point Item' },
		];
		this.set('modelObject', {
			content: `
				<ul>
					${listItems.map(item => `<li id="${item.id}">${item.content}</li>`).join('')}
				</ul>`
			})

		assert.expect(listItems.length);

		await renderAndTranslate.call(this);
		await waitUntil(() => FreddyTranslatorObj.contentText.includes(' - Translated'), { timeout: 2000 });

		listItems.map((item) => {
			assert.equal(document.querySelector(`#${item.id}`).textContent, `${item.content} - Translated`, `Should translate only the text content for list item ${item.id}`)
		});
	});

	// 7. Should display retry button if the translation fails
	test('it should display retry button if the translation fails', async function(assert) {
		this.server.post('/api/_/languages/translate', (schema, request) => {
			const freddyTranslationService = this.owner.lookup('service:freddy.translations');
			translateResponse({ freddyTranslationService, requestBody: JSON.parse(request.requestBody), errorCode: 'TRANSLATE_API_ERROR' });
			return {};
		});

		await renderAndTranslate.call(this);
		await waitFor(TRANSLATE_SELECTORS.ERROR_CONTAINER);
		assert.ok(FreddyTranslatorObj.isRetryBtnVisible, 'Should display the retry button');

		this.server.post('/api/_/languages/translate', (schema, request) => {
			const freddyTranslationService = this.owner.lookup('service:freddy.translations');
			translateResponse({ freddyTranslationService, requestBody: JSON.parse(request.requestBody) });
			return {};
		});

		await FreddyTranslatorObj.clickRetryButton();
		await waitFor(TRANSLATE_SELECTORS.IN_PROGRESS_BTN);
		await waitUntil(() => FreddyTranslatorObj.contentText.includes(' - Translated'), { timeout: 3000 });

		assert.equal(FreddyTranslatorObj.contentText, `${this.modelObject.content} - Translated`, 'Should render the translated content');

	});

	// 8. Should not display retry option but should display the error message if the translation fails due to character validation
	test('it should not display retry button if the translation fails due to limiation from freddy', async function(assert) {
		this.server.post('/api/_/languages/translate', (schema, request) => {
			const freddyTranslationService = this.owner.lookup('service:freddy.translations');
			translateResponse({ freddyTranslationService, requestBody :JSON.parse(request.requestBody), errorCode: 'VALIDATION_FAILED' });
			return {};
		});

		await renderAndTranslate.call(this);

		await waitFor(TRANSLATE_SELECTORS.ERROR_CONTAINER);
		assert.notOk(FreddyTranslatorObj.isRetryBtnVisible, 'Should not display the retry button');
		assert.equal(FreddyTranslatorObj.errorMessage, this.intl.t('fs.freddy_translate.error'), 'Should display the error message');
	});

	// 10. Should translate using DOM Parse if the translation content's nodes count exseads the threshold limit
	test('it should translate using DOM Parse if the translation content\'s nodes count exseads the threshold limit', async function(assert) {
		const THRESHOLD_EXCEED_COUNT = 501;
		this.set('modelObject.content', '');
		for(let i=0; i<THRESHOLD_EXCEED_COUNT; i++) {
			this.modelObject.content += `<p>${faker.lorem.sentence()}</p>`;
		}

		await renderAndTranslate.call(this);

		await waitUntil(() => FreddyTranslatorObj.contentText.includes(' - Translated'), { timeout: 5000 });
		await settled();
		assert.equal(FreddyTranslatorObj.contentText.split(' - Translated').length, THRESHOLD_EXCEED_COUNT + 1, 'Should render the translated content');
	});

	// 11. Should translate on liveTranslate event is fired from the service
	test('it should translate on liveTranslate event is fired from the service', async function(assert) {
		this.set('detectedLanguage', 'es');
		await renderComponent.call(this);
		await waitFor(TRANSLATE_SELECTORS.TRANSLATE_BTN);
		const freddyTranslationService = this.owner.lookup('service:freddy.translations');
		freddyTranslationService.toggleLiveTranslate();
		await settled();
		await waitFor(TRANSLATE_SELECTORS.IN_PROGRESS_BTN);
		await waitUntil(() => FreddyTranslatorObj.contentText.includes(' - Translated'), { timeout: 3000 });
		assert.equal(FreddyTranslatorObj.contentText, `${this.modelObject.content} - Translated`, 'Should render the translated content');
	});

	// 12. Should not translate on liveTranslate event is fired from the service if the content lang is same as user's lang
	test('it should not translate on liveTranslate event is fired from the service if the content lang is same as user\'s lang', async function(assert) {
		this.set('detectedLanguage', 'en');
		await renderComponent.call(this);

		const freddyTranslationService = this.owner.lookup('service:freddy.translations');
		freddyTranslationService.toggleLiveTranslate();
		assert.notOk(FreddyTranslatorObj.isTranslationInProgressVisible, 'Should not render the translation in progress');
	});

	// 13. Should translate if the RTS content fails and message is received from the fallback API
	test('it should translate if the RTS content fails and message is received from the fallback API', async function(assert) {

		this.server.post('/api/_/languages/translate', (schema, request) => {
			const freddyTranslationService = this.owner.lookup('service:freddy.translations');
			const { channelName, response } = translateResponse({
				freddyTranslationService,
				requestBody: JSON.parse(request.requestBody),
			  returnResponse: true
			});

			const hashResponse = { ...response }

			hashResponse.messages = hashResponse.messages.map(message => {
				//eslint-disable-next-line no-unused-vars
				const { translated_text, ...rest } = message;
				return rest;
			});
			hashResponse.message_id = 1234;

			setTimeout(() => freddyTranslationService.socket._socketActionsRts.rtsInstance.pushMockMessage(channelName, hashResponse), 100);

			this.server.get('/api/_/gen-ai/rts-message', () => {
				return { message: JSON.stringify(response) }
			});

		});

		await renderAndTranslate.call(this);

		await waitUntil(() => FreddyTranslatorObj.contentText.includes(' - Translated'), { timeout: 2000 });
		assert.equal(FreddyTranslatorObj.contentText, `${this.modelObject.content} - Translated`, 'Should render the translated content');
	});

	// 14. Should be able to translate even if the html content is not parsed properly
	test('it should be able to translate even if the html content is not parsed properly', async function(assert) {
		this.set('modelObject', { content: '<p>This is a test content</p><div><p>One more tag</p>{{>Sample Partial}}</div>' });
		await renderAndTranslate.call(this);

		await waitFor(TRANSLATE_SELECTORS.IN_PROGRESS_BTN);
		await waitUntil(() => FreddyTranslatorObj.contentText.includes(' - Translated'), { timeout: 2000 });
		assert.equal(FreddyTranslatorObj.contentText.split('- Translated').length, 2, 'Only one content should be sent for translation');
	});

	// 15. Should throw an error if the translation rts times-out
	test('it should throw an error if the translation rts times-out', async function(assert) {

		this.server.post('/api/_/languages/translate', () => null);

		const freddyTranslationService = this.owner.lookup('service:freddy.translations');
		freddyTranslationService.translationPH._initTimeout = function(id) {
      this.timeouts[id] = setTimeout(() => {
				this.log(this.consoleMsgPrefix, 'Translation Timeout');
				this.hasErrors[id] = true;
				this._respondTimeout(id);
			}, 1000);
		}.bind(freddyTranslationService.translationPH);

		await renderAndTranslate.call(this);
		await waitFor(TRANSLATE_SELECTORS.ERROR_CONTAINER);

		assert.ok(FreddyTranslatorObj.isRetryBtnVisible, 'Should display the retry button');
	});

	// 16. Should trigger the metrics API when user clicks the translate button
	test('Should trigger the metrics API once user clicks on the translate button', async function(assert) {

		// eslint-disable-next-line ember/no-private-routing-service
		this.router = this.owner.lookup('router:main');
		this.router.currentRouteName = 'tickets.view.show';
		this.router.setupRouter();

		const configSaveSpy = sinon.spy();
		this.server.post('/api/_/metrics/translator/click', (schema, request) => configSaveSpy(request.requestBody));
		await render(hbs`
			<AppComponents::Freddy::Translate
				@model            = {{this.modelObject}}
				@attributeName    = "content"
				@isRichText       = {{false}}
				@detectedLanguage = "es" />`);


		await FreddyTranslatorObj.clickTranslateButton();
		await waitUntil(() => FreddyTranslatorObj.contentText.includes('Translated'), { timeout: 2000 });
		assert.ok(configSaveSpy.calledOnce, 'Should call the metrics API');
		assert.equal(FreddyTranslatorObj.translateBtnText, this.intl.t('fs.freddy_translate.show_original'), 'Should change the button text to show original');

		await FreddyTranslatorObj.clickTranslateButton();
		assert.equal(FreddyTranslatorObj.translateBtnText, this.intl.t('fs.freddy_translate.translate'), 'Should display the button text as translate');

		await FreddyTranslatorObj.clickTranslateButton();
		assert.notOk(configSaveSpy.calledTwice, 'Should not trigger the metrics API when clicks the translate button second time');
	});


	// TODO:
	// 16. Should translate only when the component is in the viewport

	// 17. Using DOM tree Parse for elements greater than 500
	test('Using DOM tree Parse for elements greater than 500', async function(assert) {

		const listItems = Array.from({ length: 500 }, (obj, index) => ({
			id: `t-${index + 1}`,
			content: `Name ${index + 1}`
		}));

		this.set('modelObject', {
			content: `
				<ul>
					${listItems.map((item) => `<li id="${item.id}">${item.content}</li>`).join('')}
				</ul>`
		})
		assert.expect(listItems.length);
		await renderAndTranslate.call(this);
		await waitUntil(() => FreddyTranslatorObj.contentText.includes(' - Translated'), { timeout: 5000 });
		await settled();
		listItems.map((item) => {
			assert.equal(document.querySelector(`#${item.id}`).textContent, `${item.content} - Translated`, `Should translate only the text content for list item ${item.id}`)
		});
	});

    //18. Unit Test for the Settings Popup
    test('it should show the settings popup on settings icon click', async function (assert) {
      await stubAutoTranslateAccount();
      await render(
        hbs`<AppComponents::Freddy::Translate::FullPageBadge::Settings/>`
      );

      await FreddyTranslatorObj.clickSettingsButton();
      assert.ok(
        FreddyTranslatorObj.isSettingsPopupVisible,
        'Should render the settings popup'
      );
    });

    //19. Click on Save button in the settings popup
    test('it should click on save button', async function (assert) {
      await stubAutoTranslateAccount();
			stubCurrentUser({
				privileges: ['freddy_co_pilot'],
				isAgent: true,
				userId:1,
				preferences: {auto_translate_disabled:null}
			});
			this.store.createRecord('agent',{'id':1});
			this.metricsPayload = {moduleName: "Ticket", moduleId: 1};
      await render(
        hbs`<AppComponents::Freddy::Translate::FullPageBadge::Settings @metricsPayload={{this.metricsPayload}}/>`
      );

      await FreddyTranslatorObj.clickSettingsButton();
      assert.ok(
        FreddyTranslatorObj.isSettingsPopupVisible,
        'Should render the settings popup'
      );

			// eslint-disable-next-line ember/no-private-routing-service
			this.router = this.owner.lookup('router:main');
			this.router.currentRouteName = 'tickets.view.show';
			this.router.setupRouter();
			this.server.put(`api/_/agents/1/preferences`, {}, 200);

			let fetchService = this.owner.lookup('service:fetch');
			let fetchSpy = sinon.spy(fetchService, 'request');
			await FreddyTranslatorObj.clickManualTranslateRadio();
      await FreddyTranslatorObj.clickSaveButton();
			assert.ok(fetchSpy.calledWith('agents/1/preferences'), 'Save User Preference fetch request is made');
			assert.ok(fetchSpy.calledWith('metrics/auto_translate/click'), 'Metrics Call is made');
			assert.true(fetchSpy.getCalls()[0].args[1].body['auto_translate_disabled']);
			assert.equal(fetchSpy.getCalls()[1].args[1].body['module_name'],'Ticket');
			assert.dom(TRANSLATE_SELECTORS.SETTINGS_POPUP).hasStyle({ visibility: 'hidden' }, 'Popup is hidden on hover');
			// Check failure Case as well
			this.server.put(`api/_/agents/1/preferences`, {}, 400);
			await FreddyTranslatorObj.clickManualTranslateRadio();
			await FreddyTranslatorObj.clickSaveButton();
			assert.ok(fetchSpy.called, 'Save User Preference fetch request is made and failed');
		});

    //20. Click on Cancel button in the settings popup
    test('it should click on cancel button', async function (assert) {
      await stubAutoTranslateAccount();
      await render(
        hbs`<AppComponents::Freddy::Translate::FullPageBadge::Settings/>`
      );

      await FreddyTranslatorObj.clickSettingsButton();
      assert.ok(
        FreddyTranslatorObj.isSettingsPopupVisible,
        'Should render the settings popup'
      );
      await FreddyTranslatorObj.clickCancelButton();
			assert.dom(TRANSLATE_SELECTORS.SETTINGS_POPUP).hasStyle({ visibility: 'hidden' }, 'Popup is hidden on hover');
    });

	// 21. Should render translate button if detection reliability flag ON and is_reliable is true
	test('it should render translate button if detection reliability flag is on and the is_reliable is true', async function (assert) {

		this.set('detectedLanguage', null);
		const freddyTranslationService = this.owner.lookup('service:freddy.translations');
		freddyTranslationService.RTSStatusInfo.detect.messageHandler = sinon.spy(freddyTranslationService.onDetect.bind(freddyTranslationService));
		await settled();

		this.server.post('/api/_/languages/detect', (schema, request) => {
			setupLanguageDetection({ freddyTranslationService, request, isReliable: true });
			return {};
		});

		await renderComponent.call(this);
		await waitUntil(() => freddyTranslationService.RTSStatusInfo.detect.messageHandler.calledOnce, { timeout: 3000 });
		await waitFor(TRANSLATE_SELECTORS.TRANSLATE_BTN);
		assert.ok(FreddyTranslatorObj.isTranslateBtnVisible, 'Should display the translate button');

	});

	// 22. should not show translate feature if detection reliability flag ON and is_reliable is false
	test('it should not support translation feature if detection reliability flag is on and the is_reliable is false', async function (assert) {

		this.set('detectedLanguage', null);
		const freddyTranslationService = this.owner.lookup('service:freddy.translations');
		freddyTranslationService.RTSStatusInfo.detect.messageHandler = sinon.spy(freddyTranslationService.onDetect.bind(freddyTranslationService));
		await settled()
		this.server.post('/api/_/languages/detect', (schema, request) => {
			setupLanguageDetection({ freddyTranslationService, request, isReliable: false });
			return {};
		});

		await renderComponent.call(this);
		await waitUntil(() => freddyTranslationService.RTSStatusInfo.detect.messageHandler.calledOnce, { timeout: 3000 });
		assert.notOk(FreddyTranslatorObj.isTranslateBtnVisible, 'Should not render the translate button');
		
	});

	// 23. should not show translate feature if detected language is not supported
	test('it should not support translation feature if detected language is not supported', async function (assert) {
		this.set('detectedLanguage', null);
		const freddyTranslationService = this.owner.lookup('service:freddy.translations');
		freddyTranslationService.RTSStatusInfo.detect.messageHandler = sinon.spy(freddyTranslationService.onDetect.bind(freddyTranslationService));
		await settled()
		this.server.post('/api/_/languages/detect', (schema, request) => {
			setupLanguageDetection({ freddyTranslationService, request, isUnsupported: true });
			return {};
		});

		await renderComponent.call(this);
		await waitUntil(() => freddyTranslationService.RTSStatusInfo.detect.messageHandler.calledOnce, { timeout: 3000 });
		assert.notOk(FreddyTranslatorObj.isTranslateBtnVisible, 'Should not render the translate button');
	})
  }
);
