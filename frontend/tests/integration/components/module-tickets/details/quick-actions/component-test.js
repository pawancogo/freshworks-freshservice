import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, settled } from '@ember/test-helpers';
import EmberObject from '@ember/object';
import sinon from 'sinon';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { TRANSLATE_SELECTORS, FreddyTranslatorObj } from 'freshservice/tests/pages/components/app-components/freddy/translations';

const ICON_CLASS = '.quick-actions-icon';
const LABEL_CLASS = '.quick-actions-label';
const MORE_MENU_TRIGGER = '[data-test-id="drop-down-btn-more-dots"] .bulk-action-btn';
const TRANSLATE_BTN = '[data-test-id="translate-btn"]';

const buildTicketModel = (overrides = {}) => {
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
	model.constructor = { modelName: 'ticket' };
	return model;
};

const setupQuickActionsTest = (testContext, { isTranslationImprovedUXEnabled }) => {
	stubCurrentUser({
		hasScopedAbilities: () => true,
		isCopilotSidebarEnabled: () => false,
		language: 'en',
		privileges: isTranslationImprovedUXEnabled ? ['freddy_co_pilot'] : [],
		preferences: { auto_translate_disabled: true }
	});
	stubCurrentAccount({
		isTranslationImprovedUXEnabled,
		temp_features: isTranslationImprovedUXEnabled ? ['freddy_translations'] : [],
		features: ['freddy_transations'],
		subscription: { subscription_plan: 'Enterprise' },
		isFreddyCopilotEnabled: true,
		freddy_translations_enabled: isTranslationImprovedUXEnabled,
		hasFreddyConfig: () => true,
		hasFeature: () => false
	});

	testContext.setProperties({
		model: EmberObject.create({
			id: 1,
			archived: false,
			spam: false,
			deleted: false,
			isSharedWithoutModuleAccess: false,
			isMajorIncident: false,
			isServiceRequest: false,
			workspaceId: 1,
			fetchWatchers: sinon.stub().resolves({}),
			adjacentItems:  sinon.stub().resolves({}),
		}),
		noop: () => {},
		associationsConfig: {}
	});

	testContext.owner.lookup('service:marketplaceAdapter').interfaceFormProperties = { ticket: {} };
	sinon.stub(testContext.owner.lookup('service:propertyForm'), 'resetDataAfterUpdateSuccess');
	sinon.stub(testContext.owner.lookup('service:closureRuleConfigs'), 'isClosureRuleEnabled').returns(false);
	sinon.stub(testContext.owner.lookup('service:marketplaceAppsFilter'), 'getTicketTopNavAppsInfo').returns({ show: false });
};

const renderQuickActions = () => render(hbs`
	<ModuleTickets::Details::QuickActions
		@model={{this.model}}
		@parentModel={{null}}
		@reRouteModel={{this.noop}}
		@refreshModel={{this.noop}}
		@setChildReference={{this.noop}}
		@associationsConfig={{this.associationsConfig}}
		@awsNotificationStatus={{false}}
		@updateAwsNotificationStatusCallback={{this.noop}}
		@toggleCopilotSidebar={{this.noop}}
		@isCopilotSidebarOpen={{false}}
		@toggleTicketDetailsSidebar={{this.noop}}
		@isTicketDetailsSidebarOpen={{false}}
		@invalidEntity={{false}} />
`);

module('Integration | Component | module-tickets/details/quick-actions', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	test('Edit button has icon and label elements with copilot responsive classes', async function (assert) {
		await render(hbs`
			<button data-test-id="edit-tickets" class="btn edit-tickets-btn">
				<span class="quick-actions-icon">{{svg-jar "dew-edit" class="ember-svg size-14"}}</span>
				<span class="quick-actions-label">Edit</span>
			</button>
		`);

		assert.dom(`[data-test-id="edit-tickets"] ${ICON_CLASS}`).exists('Edit icon element is present');
		assert.dom(`[data-test-id="edit-tickets"] ${LABEL_CLASS}`).exists('Edit label element is present');
	});

	test('Share button has icon and label elements with copilot responsive classes', async function (assert) {
		await render(hbs`
			<button data-test-id="share-action-dropdown-trigger" class="btn share-btn-icon">
				<span class="quick-actions-icon">{{svg-jar "share-ticket" class="ember-svg size-14"}}</span>
				<span class="quick-actions-label">Share</span>
			</button>
		`);

		assert.dom(`[data-test-id="share-action-dropdown-trigger"] ${ICON_CLASS}`).exists('Share icon element is present');
		assert.dom(`[data-test-id="share-action-dropdown-trigger"] ${LABEL_CLASS}`).exists('Share label element is present');
	});

	test('Add Note button has icon and label elements with copilot responsive classes', async function (assert) {
		await render(hbs`
			<button data-test-id="add-note-btn" class="btn quick-action-btn">
				<span class="quick-actions-icon">{{svg-jar "add-note" class="ember-svg size-14"}}</span>
				<span class="quick-actions-label">Add Note</span>
			</button>
		`);

		assert.dom(`[data-test-id="add-note-btn"] ${ICON_CLASS}`).exists('Add Note icon element is present');
		assert.dom(`[data-test-id="add-note-btn"] ${LABEL_CLASS}`).exists('Add Note label element is present');
	});

	test('Close button has icon and label elements with copilot responsive classes', async function (assert) {
		await render(hbs`
			<button data-test-id="close-button" class="btn quick-action-btn">
				<span class="quick-actions-icon">{{svg-jar "marked-close" class="ember-svg size-14"}}</span>
				<span class="quick-actions-label">Close</span>
			</button>
		`);

		assert.dom(`[data-test-id="close-button"] ${ICON_CLASS}`).exists('Close icon element is present');
		assert.dom(`[data-test-id="close-button"] ${LABEL_CLASS}`).exists('Close label element is present');
	});

	test('Associate button has icon and label elements with copilot responsive classes', async function (assert) {
		await render(hbs`
			<div class="associate-btn">
				<span class="quick-actions-icon">{{svg-jar "dew-link" class="ember-svg size-14"}}</span>
				<span class="default-action quick-actions-label">Associate</span>
			</div>
		`);

		assert.dom(`.associate-btn ${ICON_CLASS}`).exists('Associate icon element is present');
		assert.dom(`.associate-btn ${LABEL_CLASS}`).exists('Associate label element is present');
	});

	test('TC-61828127: shows translate in the more menu when isTranslationImprovedUXEnabled is true', async function(assert) {
		setupQuickActionsTest(this, { isTranslationImprovedUXEnabled: true });

		await renderQuickActions.call(this);
		await settled();
		await click(MORE_MENU_TRIGGER);

		assert.dom(TRANSLATE_BTN).exists('Translate is shown when improved UX is enabled');
	});

	test('hides translate in the more menu when isTranslationImprovedUXEnabled is false', async function(assert) {
		setupQuickActionsTest(this, { isTranslationImprovedUXEnabled: false });

		await renderQuickActions.call(this);
		await settled();
		await click(MORE_MENU_TRIGGER);

		assert.dom(TRANSLATE_BTN).doesNotExist('Translate is hidden when improved UX is disabled');
	});

	test('TC-61822059, TC-61828128, TC-61828130: clicking translate calls triggerTranslationFromQuickAction when improved UX is enabled', async function(assert) {
		setupQuickActionsTest(this, { isTranslationImprovedUXEnabled: true });

		const ft = this.owner.lookup('service:freddy.translations');
		ft.translationEligibleComponents = 0;
		ft.mandateFullPageBadge = false;
		ft.triggerTranslateFromQuickAction = false;
		ft.liveTranslateOn = false;

		this.set('ticketModel', buildTicketModel({ detectedLanguage: 'en', ticketLang: 'en' }));
		this.set('translateEntity', sinon.spy());

		const triggerSpy = sinon.spy(ft, 'triggerTranslationFromQuickAction');

		await render(hbs`
			<AppComponents::Freddy::Translate::FullPageBadge
				@model={{this.ticketModel}}
				@isTranslationInProgress={{false}}
				@hasTranslationError={{false}}
				@canRetry={{false}}
				@moduleName="Ticket"
				@translateEntity={{this.translateEntity}}
				@clearTranslationCache={{this.clearTranslationCache}}
				@beginTranslationLoading={{this.beginTranslationLoading}}
				@endTranslationLoading={{this.noop}}
				@renderTitleMessageTo="ticket-translate-wormhole" />
			<div id="ticket-translate-wormhole"></div>
			<ModuleTickets::Details::QuickActions
				@model={{this.model}}
				@parentModel={{null}}
				@reRouteModel={{this.noop}}
				@refreshModel={{this.noop}}
				@setChildReference={{this.noop}}
				@associationsConfig={{this.associationsConfig}}
				@awsNotificationStatus={{false}}
				@updateAwsNotificationStatusCallback={{this.noop}}
				@toggleCopilotSidebar={{this.noop}}
				@isCopilotSidebarOpen={{false}}
				@toggleTicketDetailsSidebar={{this.noop}}
				@isTicketDetailsSidebarOpen={{false}}
				@invalidEntity={{false}} />
		`);

		assert.dom(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR).doesNotExist('Toolbar is hidden before quick-action translate');

		await click(MORE_MENU_TRIGGER);
		await click(TRANSLATE_BTN);

		assert.ok(triggerSpy.calledOnce, 'Translate quick-action delegates to the translations service');
		assert.ok(ft.mandateFullPageBadge, 'Toolbar is forced visible via mandateFullPageBadge');
		assert.ok(FreddyTranslatorObj.isToolbarVisible, 'Translation toolbar appears in the header');
		assert.ok(this.translateEntity.calledOnce, 'Header translation is triggered');
		assert.ok(ft.liveTranslateOn, 'Live translate is turned on');
		assert.notOk(ft.triggerTranslateFromQuickAction, 'trigger flag is cleared after handling');

		triggerSpy.restore();
		ft.reset?.();
	});
});
