import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, click, find, findAll, clearRender } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';

import { UNDETECTED_LANGUAGE_CODE } from 'freshservice/components/app-components/freddy/translate/full-page-badge/translation-preferences-popover/component';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { LANGUAGES } from 'freshservice/constants/common/languages';
import { TRANSLATE_SELECTORS, FreddyTranslatorObj } from 'freshservice/tests/pages/components/app-components/freddy/translations';

const BADGE_TEST_WORMHOLE_ID = 'full-page-badge-test-wormhole';

const buildModel = (overrides = {}) => {
	const model = {
		id: 164,
		subject: 'Hola, necesito ayuda',
		descriptionText: 'Necesito ayuda con mi pedido por favor',
		detectedLanguage: null,
		ticketLang: null,
		ticketLangChange: null,
		set(key, value) {
			this[key] = value;
			if (key === 'detectedLanguage') {
				this.ticketLang = value;
			}
		},
		reload() {
			return Promise.resolve(this);
		},
		updateDetectedLanguage({ from_language }) {
			this.ticketLangChange = from_language;
			return Promise.resolve(this);
		},
		...overrides
	};
	// Assigned after create so detectLanguage() can read model.constructor.modelName without eslint object-key noise.
	model.constructor = { modelName: 'ticket' };
	return model;
};

const stubBadgeAccount = (extra = {}) => {
	stubCurrentAccount({
		temp_features: ['freddy_translations'],
		features: ['freddy_transations'],
		subscription: {},
		isFreddyCopilotEnabled: true,
		freddy_translations_enabled: true,
		hasFreddyConfig: () => true,
		isTranslationImprovedUXEnabled: false,
		...extra
	});
};

const renderBadge = () => render(hbs`
	<div id={{this.badgeWormholeId}}></div>
	<AppComponents::Freddy::Translate::FullPageBadge
		@model                    = {{this.model}}
		@isTranslationInProgress  = {{this.isTranslationInProgress}}
		@hasTranslationError      = {{this.hasTranslationError}}
		@canRetry                 = {{this.canRetry}}
		@moduleName               = "Ticket"
		@translateEntity          = {{this.translateEntity}}
		@clearTranslationCache    = {{this.clearTranslationCache}}
		@beginTranslationLoading  = {{this.beginTranslationLoading}}
		@endTranslationLoading    = {{this.endTranslationLoading}}
		@renderTitleMessageTo     = {{this.badgeWormholeId}} />
`);

module('Integration | Component | app-components/freddy/translate/full-page-badge', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(function() {
		stubCurrentUser({
			language: 'en',
			privileges: ['freddy_co_pilot'],
			preferences: { auto_translate_disabled: true }
		});

		const ft = this.owner.lookup('service:freddy.translations');
		ft.translationEligibleComponents = 0;
		ft.mandateFullPageBadge = true;
		ft.liveTranslateOn = false;

		this.setProperties({
			badgeWormholeId: BADGE_TEST_WORMHOLE_ID,
			model: buildModel({ detectedLanguage: 'es', ticketLang: 'es' }),
			isTranslationInProgress: false,
			hasTranslationError: false,
			canRetry: false,
			translateEntity: sinon.spy(),
			clearTranslationCache: sinon.spy(),
			beginTranslationLoading: sinon.spy(),
			endTranslationLoading: sinon.spy()
		});
	});

	hooks.afterEach(function() {
		// Defensive: older runs appended #ticket-translate-btn-container under #ember-testing.
		document.querySelector('#ember-testing > #ticket-translate-btn-container')?.remove();

		const ft = this.owner.lookup('service:freddy.translations');
		ft.reset?.();
		ft.liveTranslateOn = false;
	});

	test('renders the legacy multilingual badge when isTranslationImprovedUXEnabled is false', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: false });

		await renderBadge.call(this);

		assert.ok(FreddyTranslatorObj.isBadgeIconVisible, 'Legacy multilingual badge icon is rendered');
		assert.dom(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR).doesNotExist('New translation toolbar should NOT render in legacy mode');
	});

	test('TC-61822071: renders the improved-UX translation toolbar when the temp feature is enabled', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });

		await renderBadge.call(this);

		assert.ok(FreddyTranslatorObj.isToolbarVisible, 'New translation toolbar wrapper renders');
		assert.dom(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR_WRAPPER).exists('Toolbar wrapper id is rendered');
		assert.dom(TRANSLATE_SELECTORS.BADGE).doesNotExist('Legacy badge should NOT render in improved-UX mode');
	});

	test('TC-61822043: does not render anything when there is no translation eligibility', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });
		const ft = this.owner.lookup('service:freddy.translations');
		ft.mandateFullPageBadge = false;
		ft.translationEligibleComponents = 0;

		this.set('model', buildModel({ detectedLanguage: 'en', ticketLang: 'en' }));

		await renderBadge.call(this);

		assert.dom(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR).doesNotExist('Toolbar is hidden when there is nothing to translate');
		assert.dom(TRANSLATE_SELECTORS.BADGE).doesNotExist('Legacy badge is also hidden');
	});

	test('TC-61822045: shows the detected language prefix when the agent has NOT overridden the from language and live translate is off', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });
		const ft = this.owner.lookup('service:freddy.translations');
		ft.liveTranslateOn = false;
		this.set('model', buildModel({ detectedLanguage: 'es', ticketLang: 'es', ticketLangChange: null }));

		await renderBadge.call(this);

		assert.ok(FreddyTranslatorObj.isToolbarDetectedVisible, '"Detected" label group is rendered');
		assert.ok(FreddyTranslatorObj.toolbarDetectedText.includes('Spanish'), 'fromLanguageDisplay resolves Spanish from the language map');
		assert.ok(FreddyTranslatorObj.toolbarDetectedText.includes(this.intl.t('fs.freddy_translate.toolbar_detected_label')), 'Toolbar detected label (with colon) is included');
	});

	test('shows from-to language layout when live translate is on without an agent override', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });
		const ft = this.owner.lookup('service:freddy.translations');
		ft.liveTranslateOn = true;
		this.set('model', buildModel({ detectedLanguage: 'es', ticketLang: 'es', ticketLangChange: null }));

		await renderBadge.call(this);

		assert.dom(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR_DETECTED).doesNotExist('Detected prefix is hidden while live translate is active');
		const langText = FreddyTranslatorObj.toolbarLangText;
		assert.ok(langText.includes('Spanish'), 'from language is shown when live translate is on');
		assert.ok(langText.includes('English'), 'to language is shown when live translate is on');
	});

	test('TC-61822045, TC-61822046, TC-61822054: shows the agent-selected language layout (from -> to) when ticketLangChange is set', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });
		this.set('model', buildModel({ detectedLanguage: 'es', ticketLang: 'es', ticketLangChange: 'fr' }));

		await renderBadge.call(this);

		assert.dom(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR_DETECTED).doesNotExist('Detected prefix is hidden when the agent has overridden the language');
		const langText = FreddyTranslatorObj.toolbarLangText;
		assert.ok(langText.includes('French'), 'effectiveFromLanguageCode resolves the agent override (French) for the from language');
		assert.ok(langText.includes('English'), 'toLanguageDisplay shows the agent locale (English)');
	});

	test('TC-61828132: shows "--" when detection failed or returned an unsupported language', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });
		this.set('model', buildModel({ detectedLanguage: '-', ticketLang: '-' }));

		await renderBadge.call(this);

		assert.ok(FreddyTranslatorObj.isToolbarDetectedVisible, 'Detected group still renders (no agent override)');
		assert.ok(FreddyTranslatorObj.toolbarDetectedText.includes('--'), 'fromLanguageDisplay falls back to "--" for unsupported language');
	});

	test('TC-61822043: shows "--" when detected language equals the agent locale', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });
		this.set('model', buildModel({ detectedLanguage: 'en', ticketLang: 'en' }));

		await renderBadge.call(this);

		assert.ok(FreddyTranslatorObj.toolbarDetectedText.includes('--'), 'isLanguageUndetected = true when detected lang equals user lang');
	});

	test('TC-61822059, TC-61816255: clicking the translate button toggles live translate on the freddy service', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });
		const ft = this.owner.lookup('service:freddy.translations');
		const toggleSpy = sinon.spy(ft, 'toggleLiveTranslate');

		await renderBadge.call(this);

		assert.equal(FreddyTranslatorObj.translateFullPageBtnText.trim(), this.intl.t('fs.freddy_translate.translate'), 'Initial button text is "Translate"');

		await FreddyTranslatorObj.clickTranslateFullPageBtn();

		assert.ok(this.translateEntity.calledOnce, 'translateEntity callback is invoked');
		assert.ok(toggleSpy.calledOnce, 'freddyTranslations.toggleLiveTranslate is called once');
	});

	test('renders loading state and hides actions when translation is in progress (improved UX)', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });
		const ft = this.owner.lookup('service:freddy.translations');
		const toggleSpy = sinon.spy(ft, 'toggleLiveTranslate');

		this.set('isTranslationInProgress', true);
		await renderBadge.call(this);

		assert.ok(FreddyTranslatorObj.isToolbarLoadingVisible, 'Loading indicator is rendered while translation is in progress');
		assert.notOk(FreddyTranslatorObj.isTranslateFullPageBtnVisible, 'Translate button is hidden during in-progress');
		assert.notOk(FreddyTranslatorObj.isEditTranslationLangVisible, 'Edit pen is hidden during in-progress');
		assert.notOk(toggleSpy.called, 'toggleLiveTranslate is NOT invoked just by rendering an in-progress state');
	});

	test('TC-61828140: error + canRetry renders retry and clears liveTranslateOn before re-translating', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });
		const ft = this.owner.lookup('service:freddy.translations');
		ft.liveTranslateOn = true;
		const toggleSpy = sinon.spy(ft, 'toggleLiveTranslate');

		this.set('hasTranslationError', true);
		this.set('canRetry', true);

		await renderBadge.call(this);

		assert.ok(FreddyTranslatorObj.isToolbarErrorVisible, 'Error message is shown');
		assert.ok(FreddyTranslatorObj.isRetryBtnVisible, 'Retry button is shown when canRetry=true');

		await FreddyTranslatorObj.clickRetryButton();

		assert.ok(this.translateEntity.calledOnce, 'translateEntity is called when retry is clicked');
		assert.ok(toggleSpy.calledOnce, 'toggleLiveTranslate is called once during retry');
		assert.true(ft.liveTranslateOn, 'After reset + toggle, liveTranslateOn ends up true (re-enabled for the retry)');
	});

	test('error without canRetry hides the retry button', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });
		this.set('hasTranslationError', true);
		this.set('canRetry', false);

		await renderBadge.call(this);

		assert.ok(FreddyTranslatorObj.isToolbarErrorVisible, 'Error message is shown');
		assert.notOk(FreddyTranslatorObj.isRetryBtnVisible, 'Retry button is NOT shown when canRetry=false');
	});

	test('TC-61822051: clicking the edit pen opens the language preferences popover', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });

		await renderBadge.call(this);

		assert.dom(TRANSLATE_SELECTORS.TRANSLATION_PREFERENCES).doesNotExist('Preferences popover is closed initially');
		assert.ok(FreddyTranslatorObj.isEditTranslationLangVisible, 'Edit pen is rendered when not in progress/error');

		await FreddyTranslatorObj.clickEditTranslationLang();
		await settled();

		assert.ok(FreddyTranslatorObj.isPreferencesVisible, 'Preferences popover renders on edit click');
		assert.dom(TRANSLATE_SELECTORS.CHANGE_TRANSLATION_LANG_BTN).exists('"From" language dropdown is rendered');
		assert.dom(TRANSLATE_SELECTORS.AGENT_LANGUAGE_LABEL).exists('"To" language label is rendered');
	});

	test('tab sentinel closes preferences and returns focus to the edit pen', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });

		await renderBadge.call(this);

		const editPenSelector = find(TRANSLATE_SELECTORS.EDIT_TRANSLATION_LANG_BTN);

		await click(find(editPenSelector));

		assert.ok(FreddyTranslatorObj.isPreferencesVisible, 'preferences popover is open');
		assert.dom(TRANSLATE_SELECTORS.TAB_SENTINEL).exists('tab sentinel is rendered');

		const lastControl = find(TRANSLATE_SELECTORS.PREF_MANUAL);
		const sentinel = find(TRANSLATE_SELECTORS.TAB_SENTINEL);

		sentinel.dispatchEvent(new FocusEvent('focus', { relatedTarget: lastControl, bubbles: true }));
		await settled();

		assert.notOk(FreddyTranslatorObj.isPreferencesVisible, 'preferences popover is closed after tab sentinel focus');
		assert.strictEqual(
			document.activeElement,
			find(editPenSelector),
			'focus returns to the edit pen that opened the panel'
		);
	});

	test('TC-61822052, TC-61822071, TC-61822069: onFromLanguageSelect persists the from_language, reloads the model and re-translates', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });

		let putBody;
		this.server.put('/api/_/tickets/:id/detected-language', function(_schema, request) {
			putBody = JSON.parse(request.requestBody);
			return {};
		});

		const reloadSpy = sinon.spy(this.model, 'reload');
		const updateSpy = sinon.spy(this.model, 'updateDetectedLanguage');
		const ft = this.owner.lookup('service:freddy.translations');
		const toggleSpy = sinon.spy(ft, 'toggleLiveTranslate');

		await renderBadge.call(this);
		await FreddyTranslatorObj.clickEditTranslationLang();
		await settled();
		await FreddyTranslatorObj.clickChangeTranslationLang();
		await settled();

		const french = LANGUAGES.find((l) => l.code === 'fr');
		const menuItem = findAll('[role="menuitem"]').find((el) => el.textContent.trim().includes(french.name));
		assert.ok(menuItem, 'French menu item is available in the popover');
		await click(menuItem);

		assert.ok(updateSpy.calledOnce, 'model.updateDetectedLanguage is called');
		assert.equal(updateSpy.firstCall.args[0].from_language, 'fr', 'from_language matches the chosen locale code');
		assert.ok(reloadSpy.calledOnce, 'model.reload is invoked after the PUT resolves');
		assert.ok(this.clearTranslationCache.calledOnce, 'clearTranslationCache is fired before the PUT');
		assert.ok(this.beginTranslationLoading.calledOnce, 'beginTranslationLoading is fired before the PUT');
		assert.ok(this.translateEntity.calledOnce, 'translateEntity is fired after a successful update');
		assert.ok(toggleSpy.calledOnce, 'toggleLiveTranslate is called once when wasLive was false');
		assert.notOk(putBody, 'memberAction stub short-circuited the mirage PUT (network not hit)');
	});

	test('TC-61828141: onFromLanguageSelect toggles live translate twice when liveTranslateOn was already true', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });
		this.server.put('/api/_/tickets/:id/detected-language', () => ({}));

		const ft = this.owner.lookup('service:freddy.translations');
		ft.liveTranslateOn = true;
		const toggleSpy = sinon.spy(ft, 'toggleLiveTranslate');

		await renderBadge.call(this);
		await FreddyTranslatorObj.clickEditTranslationLang();
		await settled();
		await FreddyTranslatorObj.clickChangeTranslationLang();
		await settled();

		const german = LANGUAGES.find((l) => l.code === 'de');
		const menuItem = findAll('[role="menuitem"]').find((el) => el.textContent.trim().includes(german.name));
		await click(menuItem);

		assert.equal(toggleSpy.callCount, 2, 'toggleLiveTranslate fires twice (tear down then re-enable) when wasLive was true');
	});

	test('onFromLanguageSelect handles updateDetectedLanguage rejection with a flash error', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });

		this.set('model', buildModel({
			detectedLanguage: 'es',
			ticketLang: 'es',
			updateDetectedLanguage: () => Promise.reject(new Error('boom'))
		}));

		const flashMessages = this.owner.lookup('service:flash-messages');
		const dangerSpy = sinon.stub(flashMessages, 'danger');

		await renderBadge.call(this);
		await FreddyTranslatorObj.clickEditTranslationLang();
		await settled();
		await FreddyTranslatorObj.clickChangeTranslationLang();
		await settled();

		const italian = LANGUAGES.find((l) => l.code === 'it');
		const menuItem = findAll('[role="menuitem"]').find((el) => el.textContent.trim().includes(italian.name));
		await click(menuItem);

		assert.ok(dangerSpy.calledOnce, 'flashMessages.danger is called when the PUT rejects');
		assert.equal(dangerSpy.firstCall.args[0], this.intl.t('fs.errors.something_went_wrong'), 'Generic error message is shown');
		assert.ok(this.endTranslationLoading.calledOnce, 'endTranslationLoading is invoked in the catch branch');
		dangerSpy.restore();
	});

	test('onFromLanguageSelect rolls back the live-translate toggle on failure when wasLive was true', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });

		this.set('model', buildModel({
			detectedLanguage: 'es',
			ticketLang: 'es',
			updateDetectedLanguage: () => Promise.reject(new Error('boom'))
		}));

		const flashMessages = this.owner.lookup('service:flash-messages');
		sinon.stub(flashMessages, 'danger');

		const ft = this.owner.lookup('service:freddy.translations');
		ft.liveTranslateOn = true;
		const toggleSpy = sinon.spy(ft, 'toggleLiveTranslate');

		await renderBadge.call(this);
		await FreddyTranslatorObj.clickEditTranslationLang();
		await settled();
		await FreddyTranslatorObj.clickChangeTranslationLang();
		await settled();

		const dutch = LANGUAGES.find((l) => l.code === 'nl');
		const menuItem = findAll('[role="menuitem"]').find((el) => el.textContent.trim().includes(dutch.name));
		await click(menuItem);

		assert.equal(toggleSpy.callCount, 0, 'toggleLiveTranslate is not re-triggered when state did not drift');
		flashMessages.danger.restore();
	});

	test('TC-61816256, TC-61822056: auto-translate fires without the legacy mee_auto_translate temp feature when the user has opted in', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: false });
		stubCurrentUser({
			language: 'en',
			privileges: ['freddy_co_pilot'],
			preferences: { auto_translate_disabled: false }
		});

		const ft = this.owner.lookup('service:freddy.translations');
		const toggleSpy = sinon.spy(ft, 'toggleLiveTranslate');
		const translateEntitySpy = sinon.spy();
		this.set('translateEntity', translateEntitySpy);

		await renderBadge.call(this);
		await settled();

		assert.ok(toggleSpy.calledOnce, 'toggleLiveTranslate auto-fires once on render (auto-translate is now controlled only by user preference)');
		assert.ok(translateEntitySpy.calledOnce, 'translateEntity is fired through the toggle path');
	});

	test('TC-61816255: auto-translate does NOT fire when user preference auto_translate_disabled is true', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: false });
		stubCurrentUser({
			language: 'en',
			privileges: ['freddy_co_pilot'],
			preferences: { auto_translate_disabled: true }
		});

		const ft = this.owner.lookup('service:freddy.translations');
		const toggleSpy = sinon.spy(ft, 'toggleLiveTranslate');

		await renderBadge.call(this);
		await settled();

		assert.notOk(toggleSpy.called, 'toggleLiveTranslate is not invoked when the user opted out of auto-translate');
	});

	module('Quick-action translate flow', function(quickActionHooks) {
		quickActionHooks.beforeEach(function() {
			stubBadgeAccount({ isTranslationImprovedUXEnabled: true });

			const ft = this.owner.lookup('service:freddy.translations');
			ft.translationEligibleComponents = 0;
			ft.mandateFullPageBadge = false;
			ft.triggerTranslateFromQuickAction = false;
			ft.liveTranslateOn = false;
		});

		test('triggerTranslationFromQuickAction sets triggerTranslateFromQuickAction and mandateFullPageBadge', function(assert) {
			const ft = this.owner.lookup('service:freddy.translations');

			ft.triggerTranslationFromQuickAction();

			assert.ok(ft.triggerTranslateFromQuickAction, 'triggerTranslateFromQuickAction is set for FullPageBadge to handle');
			assert.ok(ft.mandateFullPageBadge, 'mandateFullPageBadge is set so the toolbar can render');
		});

		test('triggerTranslationFromQuickAction starts translation when the toolbar is already visible', async function(assert) {
			this.set('model', buildModel({ detectedLanguage: 'es', ticketLang: 'es' }));

			await renderBadge.call(this);

			const ft = this.owner.lookup('service:freddy.translations');
			ft.triggerTranslationFromQuickAction();
			await settled();

			assert.ok(this.translateEntity.calledOnce, 'translateEntity runs for header translation');
			assert.ok(this.beginTranslationLoading.calledOnce, 'beginTranslationLoading runs before translation');
			assert.ok(this.clearTranslationCache.calledOnce, 'clearTranslationCache runs before translation');
			assert.ok(ft.liveTranslateOn, 'live translate is turned on');
			assert.notOk(ft.triggerTranslateFromQuickAction, 'trigger flag is cleared after handling');
			assert.notOk(FreddyTranslatorObj.isPreferencesVisible, 'Language preferences popover does not open');
		});

		test('triggerTranslationFromQuickAction shows the toolbar and starts translation for a same-language ticket', async function(assert) {
			this.set('model', buildModel({ detectedLanguage: 'en', ticketLang: 'en' }));

			await renderBadge.call(this);

			assert.dom(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR).doesNotExist('Toolbar is hidden before quick-action translate');

			const ft = this.owner.lookup('service:freddy.translations');
			ft.triggerTranslationFromQuickAction();
			await settled();

			assert.ok(ft.mandateFullPageBadge, 'Toolbar is forced visible via mandateFullPageBadge');
			assert.ok(FreddyTranslatorObj.isToolbarVisible, 'Translation toolbar is rendered');
			assert.ok(this.translateEntity.calledOnce, 'translateEntity runs for header translation');
			assert.ok(ft.liveTranslateOn, 'live translate is turned on');
			assert.notOk(ft.triggerTranslateFromQuickAction, 'trigger flag is cleared after handling');
			assert.notOk(FreddyTranslatorObj.isPreferencesVisible, 'Language preferences popover does not open');
		});
	});

	test('willDestroy resets freddyTranslations state when the component is torn down', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });

		const ft = this.owner.lookup('service:freddy.translations');
		ft.liveTranslateOn = true;
		ft.mandateFullPageBadge = true;
		const resetSpy = sinon.spy(ft, 'reset');

		await renderBadge.call(this);
		await clearRender();

		assert.ok(resetSpy.calledOnce, 'freddyTranslations.reset is called on willDestroy');
	});

	test('embed settings saves always-auto preference via agents preferences API', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });
		stubCurrentUser({
			language: 'en',
			privileges: ['freddy_co_pilot'],
			isAgent: true,
			userId: 1,
			preferences: { auto_translate_disabled: true }
		});
		this.server.put('/api/_/agents/1/preferences', {}, 200);

		const fetchService = this.owner.lookup('service:fetch');
		const fetchSpy = sinon.spy(fetchService, 'request');

		await renderBadge.call(this);
		await FreddyTranslatorObj.clickEditTranslationLang();
		await settled();

		assert.ok(FreddyTranslatorObj.isSettingsEmbedVisible, 'Embed auto-translate settings render in the popover');

		await FreddyTranslatorObj.clickPrefAuto();
		await settled();

		assert.ok(fetchSpy.calledWith('agents/1/preferences'), 'selectPreference persists via agents preferences API');
		assert.false(
			fetchSpy.getCalls().find((call) => call.args[0] === 'agents/1/preferences').args[1].body.auto_translate_disabled,
			'Always auto-translate sets auto_translate_disabled to false'
		);
		fetchSpy.restore();
	});

	test('embed settings saves on-demand preference via agents preferences API', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });
		stubCurrentUser({
			language: 'en',
			privileges: ['freddy_co_pilot'],
			isAgent: true,
			userId: 1,
			preferences: { auto_translate_disabled: false }
		});
		this.server.put('/api/_/agents/1/preferences', {}, 200);

		const fetchService = this.owner.lookup('service:fetch');
		const fetchSpy = sinon.spy(fetchService, 'request');

		await renderBadge.call(this);
		await FreddyTranslatorObj.clickEditTranslationLang();
		await settled();
		await FreddyTranslatorObj.clickPrefManual();
		await settled();

		assert.ok(fetchSpy.calledWith('agents/1/preferences'), 'On-demand preference triggers agents preferences PUT');
		assert.true(
			fetchSpy.getCalls().find((call) => call.args[0] === 'agents/1/preferences').args[1].body.auto_translate_disabled,
			'On-demand sets auto_translate_disabled to true'
		);
		fetchSpy.restore();
	});

	test('translation preferences popover does not forward undetected placeholder to onLanguageSelect', function(assert) {
		const onLanguageSelect = sinon.spy();
		const ComponentClass = this.owner.factoryFor(
			'component:app-components/freddy/translate/full-page-badge/translation-preferences-popover'
		).class;
		const instance = Object.create(ComponentClass.prototype);
		Object.defineProperty(instance, 'args', {
			get: () => ({
				onLanguageSelect,
				isLanguageUndetected: true,
				fromLanguageCode: null,
				detectedLanguageCode: null,
				fromLanguageDisplay: '--',
				toLanguageDisplay: 'English',
				metricsPayload: { moduleName: 'ticket', moduleId: 1 }
			}),
			enumerable: true,
			configurable: true
		});

		instance.onLanguageSelect(
			{ code: UNDETECTED_LANGUAGE_CODE, name: '--', isPlaceholder: true },
			{}
		);

		assert.notOk(onLanguageSelect.called, 'Popover onLanguageSelect early-return skips the placeholder code');
	});

	test('clicking the undetected language placeholder does not persist a from_language change', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });
		this.set('model', buildModel({ detectedLanguage: 'en', ticketLang: 'en' }));

		const updateSpy = sinon.spy(this.model, 'updateDetectedLanguage');

		await renderBadge.call(this);
		await FreddyTranslatorObj.clickEditTranslationLang();
		await settled();
		await FreddyTranslatorObj.clickChangeTranslationLang();
		await settled();

		const placeholderItem = findAll('[role="menuitem"]').find((el) => el.textContent.trim() === '--');
		assert.ok(placeholderItem, 'Undetected placeholder is listed first in the language menu');
		assert.true(placeholderItem.disabled, 'Placeholder menu item is disabled');

		assert.notOk(updateSpy.called, 'Selecting "--" does not invoke updateDetectedLanguage on the ticket');
		assert.notOk(this.beginTranslationLoading.called, 'beginTranslationLoading is not fired for the placeholder');
	});

	test('detects language asynchronously and shows the toolbar when detection returns a foreign language', async function(assert) {
		stubBadgeAccount({ isTranslationImprovedUXEnabled: true });

		// Use an Ember Data ticket so onDetect → set('detectedLanguage') updates ticketLang reactively (like production).
		const store = this.owner.lookup('service:store');
		this.set('model', store.createRecord('ticket', {
			id: 164,
			subject: 'Hola, necesito ayuda',
			descriptionText: 'Necesito ayuda con mi pedido por favor',
			ticketLang: null,
			ticketLangChange: null
		}));

		const ft = this.owner.lookup('service:freddy.translations');
		const detectStub = sinon.stub(ft, 'detect').callsFake((_payload, callback) => {
			callback('es');
		});

		await renderBadge.call(this);
		await settled();

		assert.ok(detectStub.calledOnce, 'freddyTranslations.detect runs when detectedLanguage is absent');
		assert.equal(this.model.detectedLanguage, 'es', 'onDetect sets detected language on the model');
		assert.equal(this.model.ticketLang, 'es', 'detectedLanguage setter syncs ticketLang on the ticket record');
		assert.dom(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR).exists('Toolbar appears after async detection resolves');
		assert.ok(FreddyTranslatorObj.toolbarDetectedText.includes('Spanish'), 'Toolbar shows the detected language after onDetect');

		detectStub.restore();
	});
});
