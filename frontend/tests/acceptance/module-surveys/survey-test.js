import { module, test } from 'qunit';
import window from 'ember-window-mock';
import { setupApplicationTest } from 'ember-qunit';
import { visit, currentURL, click, settled } from '@ember/test-helpers';

import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

import { SURVEY_SERV__TEST_ORGIN, SURVEY_SERV_MFE_EVENTS } from 'freshservice/constants/survey-serv';
import TriggerPage from 'freshservice/tests/pages/components/module-surveys/triggers';
const TEST_ACCOUNT = {
	features: ['surveys'],
	temp_features: ["csat_survey_serv"],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 1,
	csatSurvey: {
		iframe_origin: SURVEY_SERV__TEST_ORGIN
	},
	subscription: {
		subscription_plan: "Enterprise"
	}
};

const TEST_ACCOUNT_WITHOUT_SURVEYS_FEATURE = {
	features: [],
	temp_features: ["csat_survey_serv"],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 1,
	csatSurvey: {
		iframe_origin: SURVEY_SERV__TEST_ORGIN
	},
	subscription: {
		subscription_plan: "Sprout"
	}
};

const TEST_USER = {
	isAdmin: true,
	privileges: ['view_surveys', 'create_surveys', 'edit_surveys', 'view_triggers'],
};

const TEST_USER_WITHOUT_PRIVILEGE = {
	isAdmin: true,
	privileges: ['view_surveys'],
};

const TEST_USER_WITHOUT_VIEW_PRIVILEGE = {
	isAdmin: true,
	privileges: [],
};

const TEST_ACCOUNT_WITHOUT_TEMP_FEATURE = {
	temp_features: [],
	isMultiWorkspaceMode: true,
	csatSurvey: {
		iframe_origin: SURVEY_SERV__TEST_ORGIN
	}
};

module('Acceptance | Module Survey', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		this.store = this.owner.lookup('service:store');
	});

	test('visiting new survey list route should redirect to dashboard if csat_survey_serv feature is not enabled', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_WITHOUT_TEMP_FEATURE);
		await visit(`/admin/surveys`);

		assert.equal(
			currentURL(),
			'/dashboard/default',
			'Auto-redirected to the dashboard when landing in problem list page'
		);
	});

	test('visiting surveys route should redirect to dashboard when surveys plan feature is not enabled', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_WITHOUT_SURVEYS_FEATURE);
		await visit(`/admin/surveys`);

		assert.equal(
			currentURL(),
			'/dashboard/default',
			'Auto-redirected to the dashboard when surveys plan feature is disabled'
		);
	});

	test('Should be able to visit surveys list route  if csat_survey_serv feature is enabled', async function (assert) {
		await this.store.findAll('workspace');
		await visit(`/admin/surveys`);

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.surveyStateChange, detail: { component: 'list' } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.surveyDeleteStateUpdate, detail: { component: 'list' } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		assert.equal(currentURL(), `/admin/surveys?current_tab=surveys`, 'Survey list page rendered successfully');
	});

	test('Should be able to visit surveys new route  if csat_survey_serv feature is enabled', async function (assert) {
		await this.store.findAll('workspace');
		await visit(`/admin/surveys/new`);

		assert.equal(currentURL(), `/admin/surveys/new`, 'Survey new page rendered successfully');
	});

	test('Should be able to visit surveys edit route  if csat_survey_serv feature is enabled', async function (assert) {
		await this.store.findAll('workspace');
		await visit(`/admin/surveys/1/edit`);

		assert.equal(currentURL(), `/admin/surveys/1/edit`, 'Survey edit page rendered successfully');
	});

	test('Should not be able to visit surveys new route if create privilege is not enabled', async function (assert) {
		stubCurrentUser(TEST_USER_WITHOUT_PRIVILEGE);

		await this.store.findAll('workspace');
		await visit(`/admin/surveys/new`);

		assert.equal(currentURL(), `/admin/surveys?current_tab=surveys`, 'Redirected to survey list page');
	});

	test('Should not be able to visit surveys edit route if edit privilege is not enabled', async function (assert) {
		stubCurrentUser(TEST_USER_WITHOUT_VIEW_PRIVILEGE);

		await this.store.findAll('workspace');
		await visit(`/admin/surveys/1/edit`);

		assert.equal(currentURL(), `/dashboard/default`, 'Redirected to survey list page');
	});

	test('Should be able to visit surveys edit route, clicking on breadcrumbs will redirect to list page', async function (assert) {
		await this.store.findAll('workspace');
		await visit(`/admin/surveys/1/edit`);

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.breadcrumb, detail: { path: ['breadcrumb'] } }
		}));

		await click('[data-test-id="survey-index"]');

		assert.equal(currentURL(), `/admin/surveys?current_tab=surveys`, 'Survey edit page rendered successfully');
	});

	test('Should be able to visit triggers tab in builder page', async function (assert) {
		await this.store.findAll('workspace');
		await visit(`/admin/surveys/1/edit`);

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.builderTabChange, detail: { activeTab: 'builder', surveyId: 1, component: 'builder' } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		await settled();
		assert.notOk(TriggerPage.triggerListView)

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.builderTabChange, detail: { activeTab: 'collector', surveyId: 1,  component: 'builder' } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		await settled();
		assert.ok(TriggerPage.triggerListView, 'Trigger list view visible');
	});

	test('Should be able to visit triggers tab in builder page based on route event when publishing the survey', async function (assert) {
		await this.store.findAll('workspace');
		await visit(`/admin/surveys/1/edit`);

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.route, detail: { type: 'TOGGLE_COLLECTOR_VIEW', activeTab: 'builder', surveyId: 1, component: 'builder' } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		await settled();
		assert.notOk(TriggerPage.triggerListView)

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.builderTabChange, detail: { activeTab: 'collector', surveyId: 1,  component: 'builder' } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		await settled();
		assert.ok(TriggerPage.triggerListView, 'Trigger list view visible');
	});

	test('Should be able to redirect to list page if view_triggers priviliege are not present', async function (assert) {
		stubCurrentUser(TEST_USER_WITHOUT_PRIVILEGE);

		await this.store.findAll('workspace');
		await visit(`/admin/surveys/1/edit`);

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.builderTabChange, detail: { activeTab: 'collector', surveyId: 1,  component: 'builder' } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		await settled();
		assert.equal(currentURL(), `/admin/surveys?current_tab=surveys`, 'Survey edit page rendered successfully');
	});

	test('Should be able to publish surveys when user has create access', async function (assert) {
		const TEST_CREATE_USER = {
			isAdmin: true,
			privileges: ['view_surveys', 'create_surveys', 'view_triggers']
		};
		stubCurrentUser(TEST_CREATE_USER);
		let surveyServService = this.owner.lookup('service:survey-serv');

		await this.store.findAll('workspace');
		await visit(`/admin/surveys/new`);
		assert.equal(currentURL(), `/admin/surveys/new`, 'Survey new page rendered successfully');

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.route, detail: { type: 'SURVEY-EDIT', activeTab: 'builder', surveyId: 1, component: 'builder', path: '/survey/1/edit' } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		surveyServService.addWriteAccessWhileCreating = true;
		await visit(`/admin/surveys/1/edit`);

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.onload, detail: { component: 'builder' } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		await settled();

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.builderTabChange, detail: { activeTab: 'collector', surveyId: 1,  component: 'builder' } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		await settled();

		assert.ok(TriggerPage.triggerListView, 'Trigger list view visible');

	});
});
