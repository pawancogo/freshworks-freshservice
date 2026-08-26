import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import errorResponses from 'freshservice/tests/lib/error-responses';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import InsightsNotification from 'freshservice/tests/pages/components/module-solutions/insights-notifications';

const TEST_ACCOUNT = { 
	features: ['kbase_insights', 'kbase_insights_onboard'],
	kbaseInsightsPageVisible: true,
};

const TEST_USER = { 
	privileges: ['publish_solution'] 
};

function MockLocalStorage() {
	const storage = {};

	return {
		get(key) {
			return storage[key];
		},

		set(key, value) {
			storage[key] = value;
		},
	};
}

const clearStorages = () => {
	window.localStorage?.clear();
	window.sessionStorage?.clear();
	resetStorages();
};

module('Integration | Component | notification', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
		this.mockStorage = new MockLocalStorage();
		this.owner.register(
			'storage:solutions/insights-notifications',
			MockLocalStorage
		);
		// eslint-disable-next-line ember/no-private-routing-service
		let router = this.owner.lookup("router:main");
		router.currentRouteName = 'solutions.index.all_articles';
		router.setupRouter();
	});

	hooks.afterEach(function () {
		clearStorages();
	});

	test('it renders correctly when visible', async function (assert) {
		this.server.createList('suggested-cue', 10);
		await render(hbs`<ModuleSolutions::InsightsBanner />`);
		
		assert.ok(
			InsightsNotification.notificationBanner.isVisible,
			'Notication Banner is rendered'
		);

		assert.strictEqual(
			InsightsNotification.notificationBanner.notificationText.text,
			this.intl.t('fs.solutions.insights_notification.text', { count: 5 }) +
				' ' +
				this.intl.t('fs.solutions.insights_notification.view_insights'),
			'Notification text is correct'
		);
	});

	test('it does not renders the component when clicked on close and rerendering', async function (assert) {
		this.server.createList('suggested-cue', 10);
		await render(hbs`<ModuleSolutions::InsightsBanner />`);
		
		assert.ok(
			InsightsNotification.notificationBanner.isVisible,
			'Notication Banner is rendered'
		);

		await InsightsNotification.notificationBanner.close.click();

		assert.notOk(
			InsightsNotification.notificationBanner.isVisible,
			'Notication Banner is not rendered'
		);
	});

	test('it displays error banner when api fails', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		let EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
		const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
		this.server.get(
			'/api/_/solutions/kbase_insights/cues/suggested',
			errorResponses[ERROR_TYPE],
			+ERROR_TYPE
		);

		await render(hbs`<ModuleSolutions::InsightsBanner />`);
		
		assert.ok(
			failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
			'Expected failure toastr is shown'
		);
		assert.notOk(
			InsightsNotification.notificationBanner.isVisible,
			'Notication Banner is not rendered'
		);
	});
});
