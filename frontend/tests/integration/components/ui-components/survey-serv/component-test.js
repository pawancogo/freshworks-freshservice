import sinon from "sinon";
import { module, test } from 'qunit';
import window from 'ember-window-mock';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupRenderingTest } from 'ember-qunit';
import { setupWindowMock } from 'ember-window-mock';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { SURVEY_SERV__TEST_ORGIN, SURVEY_SERV_MFE_EVENTS, ITIL_SURVEY_ROUTES, SURVEY_ROUTE_CHANGE } from 'freshservice/constants/survey-serv';

module('Integration | Component | survey-serv', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupWindowMock(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	const TEST_USER = {
		isAdmin: true,
		privileges: ['view_surveys', 'create_surveys', 'edit_surveys', 'view_triggers'],
	};

	hooks.beforeEach(async function () {
		this.server.create('workspace', 'asGlobalWs', 'asNonDeletable', { agents: [] });
		this.server.create('workspace', 'asPrimaryWs', 'asNonDeletable', { agents: [] });

		this.server.get('/api/_/workspaces', (schema) => {
			return { workspaces: schema.db.workspaces }
		});

		this.server.get('/api/_/workspaces/:workspaceId/portal-template-preference', {
				name: 'portal',
				survey_layout: 'card',
				header_alignment: 'center',
				template_preferences: {
					textColor: '#000000',
					nav_background:	'#ffffff',
					bg_color: '#ffffff',
					secondaryColor: '#000000',
				}
		});

		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
			csatSurvey: {
				iframe_origin: SURVEY_SERV__TEST_ORGIN
			}
		});

		this.store = this.owner.lookup('service:store');
		this.surveyServService = this.owner.lookup('service:survey-serv');
		await this.store.findAll('workspace');
	});

	hooks.afterEach(function () {
		this.owner?.destroy?.("service:survey-serv");
	});

	test('it listens for iframe events and handles them correctly', async function (assert) {
		// Create a mock iframe element with a stubbed contentWindow
		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};

		// stub
		stubCurrentAccount({
			currentWorkspaceId: 2,
			isMultiWorkspaceMode: true,
			isSurveyAssistEnabled: true,
			csatSurvey: {
				iframe_origin: SURVEY_SERV__TEST_ORGIN
			}
		});		
		stubCurrentUser(TEST_USER);
		sinon.stub(document, 'querySelector').returns(mockIframeElement);
		let router = this.owner.lookup('service:router');
		const dangerFlash = spyFlashMessage("danger");
		sinon.stub(router, 'transitionTo');

		this.setBreadCrumbSurveyName = sinon.stub();
		this.surveyServService.setupSurveyServIframeEventListeners();

		this.set('page', 'list');
		await render(hbs`<UiComponents::SurveyServ @surveyPage={{this.page}} @setBreadCrumbSurveyName={{this.setBreadCrumbSurveyName}} />`);

		let messageEvent = new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.onload, detail: { query: { type: 'list' } } },
			origin: SURVEY_SERV__TEST_ORGIN
		});

		window.dispatchEvent(messageEvent);
		await settled();
		assert.ok(iframeWindow.postMessage.calledOnce, 'postMessage was triggered once we receive onload success event');

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.route, detail: { type: SURVEY_ROUTE_CHANGE.edit, path: '/edit/1', component: 'list', data: { currentWorkspaceId: 2 }  } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		assert.ok(router.transitionTo.calledWith(ITIL_SURVEY_ROUTES.edit), 'transitionTo was called with edit route');

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.route, detail: { type: SURVEY_ROUTE_CHANGE.list, component: 'list', data: { currentWorkspaceId: 2 } } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		assert.ok(router.transitionTo.calledWith(ITIL_SURVEY_ROUTES.list), 'transitionTo was called with list route');

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.route, detail: { type: SURVEY_ROUTE_CHANGE.new, component: 'list', data: { currentWorkspaceId: 2 } } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		assert.ok(router.transitionTo.calledWith(ITIL_SURVEY_ROUTES.new), 'transitionTo was called with new route');

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.route, detail: { type: SURVEY_ROUTE_CHANGE.edit, component: 'list', data: { currentWorkspaceId: 1 }} },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.breadcrumb, detail: { path: 'breadcrumb', component: 'list' } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		assert.ok(this.setBreadCrumbSurveyName.calledOnce, 'Breadcrumb function is called');

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.route, detail: { type: '/404' } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.refresh,  detail: { component: 'list' } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		await settled();
		assert.ok(iframeWindow.postMessage.calledTwice, 'postMessage was triggered after we received refresh event');

		window.dispatchEvent(new CustomEvent('fservice:themeUpdated', { theme: 'system' }));
		assert.ok(iframeWindow.postMessage.calledThrice, 'postMessage was triggered after we received theme change event');

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.route, detail: { type: '/404', data: { subType: 'SURVEY_LIMIT_EXHAUSTED' }, component: 'list' } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		assert.ok(dangerFlash.calledOnce, 'SURVEY_LIMIT_EXHAUSTED Toaster msg shown');

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.route,  detail: { component: 'list' } },
		}));

		assert.ok(iframeWindow.postMessage.calledThrice, 'postMessage was not called because it doesnt have same origin');
		document.querySelector.restore();
	});

	test('Should throw error message when fetch token api fails', async function (assert) {
		let currentAccount = this.owner.lookup('service:current-account');
		currentAccount.secondaryLanguages = ['fr', 'zh-CN', 'nl'];

		this.server.get('/api/_/ws/:ws_id/csat/token', {}, 500);

		const dangerFlash = spyFlashMessage("danger");
		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};

		// stub
		sinon.stub(document, 'querySelector').returns(mockIframeElement);
		this.setBreadCrumbSurveyName = sinon.stub();
		this.surveyServService.setupSurveyServIframeEventListeners();

		this.set('page', 'builder');
		await render(hbs`<UiComponents::SurveyServ @surveyPage={{this.page}} @setBreadCrumbSurveyName={{this.setBreadCrumbSurveyName}} />`);

		let messageEvent = new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.onload, detail: { query: { type: 'builder' } } },
			origin: SURVEY_SERV__TEST_ORGIN
		});

		window.dispatchEvent(messageEvent);
		await settled();
		assert.ok(dangerFlash.calledOnce, 'Error flash is shown when the token api throws 5xx');

		document.querySelector.restore();
	});

	test('Should render accordian list - single workspace mode', async function (assert) {
		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};

		// stub
		sinon.stub(document, 'querySelector').returns(mockIframeElement);
		this.setBreadCrumbSurveyName = sinon.stub();
		this.surveyServService.setupSurveyServIframeEventListeners();

		this.set('page', 'list');
		await render(hbs`<UiComponents::SurveyServ @surveyPage={{this.page}} @setBreadCrumbSurveyName={{this.setBreadCrumbSurveyName}} />`);

		let messageEvent = new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.onload, detail: { query: { type: 'list' } } },
			origin: SURVEY_SERV__TEST_ORGIN
		});

		window.dispatchEvent(messageEvent);
		await settled();

		assert.ok(iframeWindow.postMessage.calledOnce, 'postMessage was triggered once we receive onload success event');
		document.querySelector.restore();
	});

		test('Should fetch survey preferences and use it to load iframe', async function (assert) {
		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};

		// stub
		stubCurrentAccount({
			msp: true,
			currentWorkspaceId: 2,
			isMultiWorkspaceMode: true,
			isSurveyAssistEnabled: true,
			csatSurvey: {
				iframe_origin: SURVEY_SERV__TEST_ORGIN
			}
		});
		stubCurrentUser(TEST_USER);

		sinon.stub(document, 'querySelector').returns(mockIframeElement);
		let router = this.owner.lookup('service:router');
		sinon.stub(router, 'transitionTo');

		this.setBreadCrumbSurveyName = sinon.stub();
		this.surveyServService.setupSurveyServIframeEventListeners();

		this.set('page', 'builder');
		await render(hbs`<UiComponents::SurveyServ @surveyPage={{this.page}} @setBreadCrumbSurveyName={{this.setBreadCrumbSurveyName}} />`);

		let messageEvent = new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.onload, detail: { query: { type: 'builder' } } },
			origin: SURVEY_SERV__TEST_ORGIN
		});

		window.dispatchEvent(messageEvent);
		await settled();
		assert.ok(iframeWindow.postMessage.calledOnce, 'postMessage was triggered once we receive onload success event');
		let postMessageArg = iframeWindow.postMessage.firstCall.args[0];
		assert.deepEqual(postMessageArg.data.survey, {
			"meta": {
				"header_alignment": "center",
				"survey_layout": "card"
			},
			"theme": {
				"palette": {
					"button_focus": "#000000",
					"button_text": "#ffffff",
					"message": "#000000",
					"question_background": "#ffffff",
					"question_text": "#000000",
					"survey_background": "#ffffff",
					"title": "#000000"
				}
			},
			"ui_branding": {
				"name": "portal"
			}
		}, 'postMessage was called with correct preferences');

		document.querySelector.restore();
	})

	test('Should throw error on fetch survey preferences', async function (assert) {
		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};

		this.server.get('/api/_/workspaces/:workspaceId/portal-template-preference', {}, 500);

		stubCurrentAccount({
			msp: true,
			currentWorkspaceId: 2,
			isMultiWorkspaceMode: true,
			isSurveyAssistEnabled: true,
			csatSurvey: {
				iframe_origin: SURVEY_SERV__TEST_ORGIN
			}
		});
		stubCurrentUser(TEST_USER);

		const dangerFlash = spyFlashMessage("danger");
		sinon.stub(document, 'querySelector').returns(mockIframeElement);
		let router = this.owner.lookup('service:router');
		sinon.stub(router, 'transitionTo');

		this.setBreadCrumbSurveyName = sinon.stub();
		this.surveyServService.setupSurveyServIframeEventListeners();

		this.set('page', 'builder');
		await render(hbs`<UiComponents::SurveyServ @surveyPage={{this.page}} @setBreadCrumbSurveyName={{this.setBreadCrumbSurveyName}} />`);

		let messageEvent = new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.onload, detail: { query: { type: 'builder' } } },
			origin: SURVEY_SERV__TEST_ORGIN
		});

		window.dispatchEvent(messageEvent);
		await settled();
		assert.ok(dangerFlash.calledOnce, 'Error flash is shown when the token api throws 5xx');
		document.querySelector.restore();
	})
});
