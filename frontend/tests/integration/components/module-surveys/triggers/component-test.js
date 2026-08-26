import sinon from "sinon";
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled, click, triggerKeyEvent } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupWindowMock } from 'ember-window-mock';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { SURVEY_SERV__TEST_ORGIN, SURVEY_SERV_MFE_EVENTS } from 'freshservice/constants/survey-serv';
import MAJOR_INCIDENT_FORM_FIELDS from 'freshservice/mirage/fixtures/major-incident-form-fields';
import DEPARTMENTS_AUTO_COMPLETE from 'freshservice/mirage/fixtures/survey-auto-complete';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import TriggerPage from 'freshservice/tests/pages/components/module-surveys/triggers';
import keyStrokes from 'freshservice/constants/keyboard-code-enums';

import { selectChoose } from 'ember-power-select/test-support';
import { typeInSearch, clickTrigger } from 'ember-power-select/test-support/helpers';

module('Integration | Component | module-surveys - triggers', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupWindowMock(hooks);
	setupSinonSandbox(hooks);

	const TEST_ACCOUNT = {
		isSingleWsMode: false,
		isMultiWorkspaceMode: true,
		currentWorkspaceId: 8,
		csatSurvey: {
			iframe_origin: SURVEY_SERV__TEST_ORGIN
		},
		subscription: {
			subscription_plan: "Enterprise"
		}
	};

	const TEST_GROWTH_PLAN_ACCOUNT = {
		isSingleWsMode: false,
		isMultiWorkspaceMode: true,
		currentWorkspaceId: 8,
		installedApps: {
			'service_bot_slack': true,
			msteams: {}
		},
		csatSurvey: {
			iframe_origin: SURVEY_SERV__TEST_ORGIN
		},
		subscription: {
			subscription_plan: "Growth"
		}
	};

	const TEST_USER = {
		privileges: ['view_triggers', 'create_triggers', 'edit_triggers', 'delete_triggers'],
		userData: {
			privileged_workspaces: { view_triggers: [8], create_triggers: [8], edit_triggers: [8], delete_triggers: [8] }
		}
	};

	hooks.beforeEach(async function () {
		window.WorkspaceStrategiesUtils = {
			isSharedCatalog: () => {
				return false;
			},
			getsearchVisiblityStrategy: () => {
				return null; // Default visibility strategy
			}
		};
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('agentsGroups');
		await this.store.findAll('workspace');

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
	});

	async function renderComponent() {
		await render(hbs`<Admin::ModuleSurveys::AssociatedTriggers
			@surveyId={{this.surveyId}}
			@disableRemoveBtn={{true}}
			@setSurveyTriggersFetched={{this.setSurveyTriggersFetched}}
			@surveyTriggersFetched={{this.surveyTriggersFetched}} />`);
	}

	async function setupTriggerBasicsAndConfigData(isManualTrigger) {
		await TriggerPage.clickAddTriggerButton();
		await TriggerPage.fillNameInput('Trigger 1');
		await settled();
		await TriggerPage.clickBasicsNextButton();

		if(isManualTrigger) {
			await TriggerPage.clickManuallyAddInput();
		} else {
			await FormFields.selectBasicDropdown('key-dropdown', 't:fs.surveys.event_changed.custom_event_changed');
			await click(document.querySelector('.from--field-dropdown .ember-power-select-option'));
			await click(document.querySelector('.to--field-dropdown .ember-power-select-option'));
		}

		await FormFields.selectBasicDropdownByClassName('all-or-any-dropdown .ember-basic-dropdown-trigger', 't:fs.common.module_views.advanced_view_query.match_all:()');
		await TriggerPage.clickConfigNextButton();
	}

	async function handleChannelConfig(channelType, index, mockIframeElement) {
		await TriggerPage.channelListCardsCollection.objectAt(index).tabClick();
		sinon.stub(document, 'querySelector').returns(mockIframeElement);
		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.onload, detail: { query: { type: channelType } } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS[`${channelType}CollectorFormChange`],
				detail: { component: channelType }
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		document.querySelector.restore();
	}

	async function handleChannelConfigurations(mockIframeElement) {
		await handleChannelConfig('email', 0, mockIframeElement);
		await handleChannelConfig('teams', 1, mockIframeElement);
		await handleChannelConfig('slack', 2, mockIframeElement);
	}

	async function handleCollectorFormSaves(testChannels) {
		const channels = testChannels || ['email', 'teams', 'slack'];
		channels.forEach((channel, index) => {
			window.dispatchEvent(new MessageEvent('message', {
				data: {
					name: SURVEY_SERV_MFE_EVENTS[`${channel}CollectorAfterFormSave`],
					detail: {
						formValues: {
							id: `SC_0${index + 1}`,
							channel: channel.toUpperCase()
						},
						component: channel
					}
				},
				origin: SURVEY_SERV__TEST_ORGIN
			}));
		});
	}

	test('Should able to show the list of triggers and able to do quick actions', async function (assert) {
		this.surveyId = "1";
		this.server.createList('survey-trigger', 10, { workspace_id: "8" }, 'withQuickAssign');
		await renderComponent();

		assert.equal(TriggerPage.triggerItemCount, 11, 'Trigger items are visible');

		await TriggerPage.triggerItems.objectAt(1).toggleClick();

		await TriggerPage.triggerItems.objectAt(1).deleteBtn();
		assert.ok(TriggerPage.deleteModalVisible);
		await TriggerPage.clickDeleteCancelBtn();
		assert.notOk(TriggerPage.deleteModalVisible, 'Clicking on cancel should close the delete modal');

		await TriggerPage.triggerItems.objectAt(1).deleteBtn();
		await TriggerPage.clickDeleteSubmitBtn();
		assert.equal(TriggerPage.triggerItemCount, 10, 'Trigger items are visible');
	});

	test('Should able to show the list of triggers associated with particular survey and show associate survey in new form', async function (assert) {
		this.surveyId = "1";
		this.setSurveyTriggersFetched = sinon.stub();

		this.server.createList('survey', 10);
		await renderComponent();

		await TriggerPage.clickAddTriggerButton();
		await settled();

		assert.ok(TriggerPage.surveyCardVisible);
	});

	test('Should throw error message when the trigget list API call fails', async function (assert) {
		this.server.get('api/_/ws/:ws_id/survey-triggers', {}, 500);

		this.surveyId = "1";
		this.setSurveyTriggersFetched = sinon.stub();

		const dangerFlash = spyFlashMessage('danger');
		await renderComponent();

		assert.ok(dangerFlash.calledOnce, 'Danger flash message shown when list API fails');
	});

	test('Should throw error message when the trigget update & delete API call fails', async function (assert) {
		this.server.patch('api/_/ws/:ws_id/survey-triggers/:id/quick-assign', {}, 500);
		this.server.get('api/_/ws/:ws_id/satisfaction-surveys/:id', {}, 500);
		this.server.delete('api/_/ws/:ws_id/survey-triggers/:id', {}, 500);

		this.surveyId = "1";
		this.setSurveyTriggersFetched = sinon.stub();

		const dangerFlash = spyFlashMessage('danger');
		this.server.createList('survey-trigger', 10, 'withQuickAssign');
		await renderComponent();

		await TriggerPage.triggerItems.objectAt(1).toggleClick();
		await settled();
		assert.equal(dangerFlash.callCount, 1, 'Danger flash message shown when toggle API fails');

		await TriggerPage.triggerItems.objectAt(1).deleteBtn();
		await TriggerPage.clickDeleteSubmitBtn();
		await settled();
		assert.equal(dangerFlash.callCount, 2, 'Danger flash message shown when delete API fails');

		await TriggerPage.clickAddTriggerBtnAtTop();
		await settled();
		assert.equal(dangerFlash.callCount, 3, 'Danger flash message shown when survey show API fails');
	});

	test('Should throw error message when the user tries to enable the trigger when no channels are present', async function (assert) {
		const dangerFlash = spyFlashMessage('danger');
		this.server.patch('api/_/ws/:ws_id/survey-triggers/:id/quick-assign', {
			errors: [
				{
					code: 'active_channel_not_present'
				},
			],
		}, 400);

		this.surveyId = "1";
		this.server.createList('survey-trigger', 2, { workspace_id: "8" }, 'withQuickAssign');
		await renderComponent();

		await TriggerPage.triggerItems.objectAt(1).toggleClick();
		await settled();
		assert.equal(dangerFlash.callCount, 1, 'Danger flash message shown when toggle API fails');
	});

	test('Should able to edit the transactional trigger when user clicks on the trigger list', async function (assert) {
		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};

		this.surveyServService = this.owner.lookup('service:survey-serv');
		this.surveyServService.setupSurveyServIframeEventListeners();

		this.server.createList('survey-trigger', 2, 'withQuickAssign', 'withAdditionalData', { trigger_type: 1, workspace_id: "8" });
		this.server.create('survey');

		const successFlash = spyFlashMessage('success');
		this.surveyId = "1";
		this.setSurveyTriggersFetched = sinon.stub();
		await renderComponent();

		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();

		await TriggerPage.fillNameInput('Edited Trigger');
		await TriggerPage.clickBasicsNextButton();
		await settled();

		await TriggerPage.fillConditionText('Desc updated');
		await TriggerPage.clickConfigNextButton();

		sinon.stub(document, 'querySelector').returns(mockIframeElement);

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.onload, detail: { query: { type: 'email' } } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorFormChange, detail: {
					component: 'email',
					isValid: false
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		document.querySelector.restore();

		await TriggerPage.clickSaveButton();
		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorAfterFormSave, detail: {
					formValues: {
						id: 'SC_01',
						type: 'Email'
					},
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		await settled();

		assert.ok(successFlash.calledOnce, 'Trigger Updated Successfully');
	});

	test('Should able to edit the scheduled trigger when user clicks on the trigger list', async function (assert) {
		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};

		this.surveyServService = this.owner.lookup('service:survey-serv');
		this.surveyServService.setupSurveyServIframeEventListeners();

		this.server.createList('survey-trigger', 2, 'withQuickAssign', 'withScheduleAdditionalData', { trigger_type: 2, workspace_id: "8" });
		this.server.create('survey');

		const successFlash = spyFlashMessage('success');
		this.surveyId = "1";
		this.setSurveyTriggersFetched = sinon.stub();
		await renderComponent();

		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();

		await TriggerPage.fillNameInput('Edited Trigger');
		await TriggerPage.clickBasicsNextButton();
		await settled();

		await TriggerPage.clickConfigNextButton();

		sinon.stub(document, 'querySelector').returns(mockIframeElement);

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.onload, detail: { query: { type: 'email' } } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorFormChange, detail: {
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		document.querySelector.restore();

		await TriggerPage.clickSaveButton();
		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorAfterFormSave, detail: {
					formValues: {
						id: 'SC_01',
						type: 'Email'
					},
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		await settled();

		assert.ok(successFlash.calledOnce, 'Trigger Updated Successfully');
	});

	test('Should able to reset the trigger type from scheuduled to transactional', async function (assert) {
		this.surveyServService = this.owner.lookup('service:survey-serv');
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.server.createList('survey-trigger', 2, 'withQuickAssign', 'withScheduleAdditionalData', { trigger_type: 2, workspace_id: "8" });
		this.server.create('survey');

		this.surveyId = "1";
		this.setSurveyTriggersFetched = sinon.stub();
		await renderComponent();

		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();
		await TriggerPage.clickBasicsNextButton();
		await settled();

		await TriggerPage.clickConfigBackButton();
		await TriggerPage.clickTriggerTypeRadioBtn.objectAt(0).click();
		await TriggerPage.clickBasicsNextButton();
		await settled();

		assert.ok(TriggerPage.transactionalEventDDVisible, "Reset to transcational trigger type");
	});

	test('Should throw error message when we try to update scheduele trigger', async function (assert) {
		this.server.put('/api/_/ws/:ws_id/survey-triggers/:id', {}, 500);

		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};
		const dangerFlash = spyFlashMessage('danger');

		this.surveyServService = this.owner.lookup('service:survey-serv');
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.server.createList('survey-trigger', 2, 'withQuickAssign', 'withScheduleAdditionalData', { trigger_type: 2, workspace_id: "8" });
		this.server.create('survey');

		this.surveyId = "1";
		this.setSurveyTriggersFetched = sinon.stub();
		await renderComponent();

		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();

		await TriggerPage.fillNameInput('Edited Trigger');
		await TriggerPage.clickBasicsNextButton();
		await settled();

		await TriggerPage.clickConfigNextButton();

		sinon.stub(document, 'querySelector').returns(mockIframeElement);

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.onload, detail: { query: { type: 'email' } } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorFormChange, detail: {
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		document.querySelector.restore();

		await TriggerPage.clickSaveButton();
		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorAfterFormSave, detail: {
					formValues: {
						id: 'SC_01',
						type: 'Email'
					},
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		await settled();

		assert.ok(dangerFlash.called, 'Error message shown');
	});

	test('Should able to add & edit additional settings for transactional tirgger', async function (assert) {
		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};
		const successFlash = spyFlashMessage('success');

		this.surveyServService = this.owner.lookup('service:survey-serv');
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.server.create('survey');

		this.surveyId = "1";
		this.setSurveyTriggersFetched = sinon.stub();
		await renderComponent();

		await TriggerPage.clickAddTriggerButton();

		await TriggerPage.fillNameInput('Trigger 1');
		await settled();
		await TriggerPage.clickBasicsNextButton();

		await FormFields.selectBasicDropdown('key-dropdown', 't:fs.surveys.event_changed.custom_event_changed');
		await click(document.querySelector('.from--field-dropdown .ember-power-select-option'));
		await click(document.querySelector('.to--field-dropdown .ember-power-select-option'));

		await FormFields.selectBasicDropdownByClassName('all-or-any-dropdown .ember-basic-dropdown-trigger', 't:fs.common.module_views.advanced_view_query.match_all:()');
		await TriggerPage.clickAddCondition();
		await TriggerPage.selectOptionByText('Subject');
		await TriggerPage.clickConditionOperatorDD.objectAt(0).click();
		await TriggerPage.fillConditionText('condition');

		await TriggerPage.clickReminderCb();
		await TriggerPage.fillReminderInput(5);
		await TriggerPage.clickAddReminderBtn();

		assert.dom('.regulate-count-field').doesNotExist('Survey regulate Input is disabled');
		assert.dom('.regulate-expiry-field').doesNotExist('Survey Expiry link Input is disabled');

		await TriggerPage.clickRegulateCb();
		await TriggerPage.fillRegulateCountInput(32);

		await TriggerPage.clickDisableSurveyLink();
		await TriggerPage.fillDisableSurveyLinkInput(40);

		await TriggerPage.clickConfigNextButton();

		sinon.stub(document, 'querySelector').returns(mockIframeElement);

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.onload, detail: { query: { type: 'email' } } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorFormChange, detail: {
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		document.querySelector.restore();
		await TriggerPage.channelListCardsCollection.objectAt(0).tabClick();
		await TriggerPage.clickSaveButton();
		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorAfterFormSave, detail: {
					formValues: {
						id: 'SC_01',
						type: 'Email'
					},
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		await settled();
		assert.ok(successFlash.calledOnce, 'Scheduled Trigger Created Successfully');
		await settled();

		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();
		await settled();

		await TriggerPage.clickBasicsNextButton();

		assert.equal(TriggerPage.reminderInputVal.objectAt(0).value, 5);
		assert.equal(TriggerPage.regulateCountInputVal, 32);
		assert.equal(TriggerPage.disableSurveyLinkInputVal, 40);
	});

	test('Should throw validation error for additional settings attr', async function (assert) {
		this.server.createList('survey-trigger', 2, 'withAdditionalData', 'withAdditionalSettingsData', { trigger_type: 1, workspace_id: "8" });
		this.server.create('survey');

		this.surveyId = "1";
		this.setSurveyTriggersFetched = sinon.stub();
		await renderComponent();

		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();

		await TriggerPage.clickTriggerTypeRadioBtn.objectAt(0).click();
		await TriggerPage.clickBasicsNextButton();
		await settled();

		await TriggerPage.reminderInputVal.objectAt(0).fill(92);
		await TriggerPage.reminderInputVal.objectAt(1).fill(92);
		await TriggerPage.reminderInputVal.objectAt(2).fill(92);

		await TriggerPage.fillRegulateCountInput(150);
		await TriggerPage.fillDisableSurveyLinkInput(500);
		await TriggerPage.clickConfigNextButton();

		assert.ok(TriggerPage.reminderSectionError.objectAt(0).isVisible);
		assert.ok(TriggerPage.reminderSectionError.objectAt(1).isVisible);
		assert.ok(TriggerPage.reminderSectionError.objectAt(2).isVisible);
		assert.ok(TriggerPage.regulateSectionErrorVisible);

		await TriggerPage.clickReminderCb();
		assert.notOk(TriggerPage.addReminderSectionVisible);

		await TriggerPage.clickRegulateCb();
		assert.equal(TriggerPage.regulateCountInputVal, 5);

		await TriggerPage.clickDisableSurveyLink();
		assert.equal(TriggerPage.disableSurveyLinkInputVal, 30);

		await TriggerPage.clickRegulateCb();
		await TriggerPage.fillRegulateExpiryInput(400);
		assert.ok(TriggerPage.regulateSectionErrorVisible);
	});

	test('Should able to add & edit portal channel configuration', async function (assert) {
		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};

		const MOCK_CHANNEL_DATA = {
			pc1: 'Rate ur Experience',
			pc2: 'Take Survey'
		}
		const successFlash = spyFlashMessage('success');

		this.surveyServService = this.owner.lookup('service:survey-serv');
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.server.create('survey');

		this.surveyId = "1";
		this.setSurveyTriggersFetched = false;
		await renderComponent();

		await TriggerPage.clickAddTriggerButton();

		await TriggerPage.fillNameInput('Trigger 1');
		await settled();
		await TriggerPage.clickBasicsNextButton();

		await FormFields.selectBasicDropdown('key-dropdown', 't:fs.surveys.event_changed.custom_event_changed');
		await click(document.querySelector('.from--field-dropdown .ember-power-select-option'));
		await click(document.querySelector('.to--field-dropdown .ember-power-select-option'));

		await FormFields.selectBasicDropdownByClassName('all-or-any-dropdown .ember-basic-dropdown-trigger', 't:fs.common.module_views.advanced_view_query.match_all:()');
		await TriggerPage.clickConfigNextButton();

		sinon.stub(document, 'querySelector').returns(mockIframeElement);

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.onload, detail: { query: { type: 'email' } } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorFormChange, detail: {
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		document.querySelector.restore();
		await TriggerPage.channelListCardsCollection.objectAt(0).tabClick();
		await TriggerPage.channelListCardsCollection.objectAt(1).tabClick();


		await TriggerPage.fillContentPlaceholder('');
		await TriggerPage.fillButtonTextPlaceholder('');

		assert.equal(TriggerPage.saveBtnDisabled, 'disabled', 'Trigger Button disabled');
		assert.ok(TriggerPage.hasInCompleteFieldClassOnPlaceholder, 'Has Error boundary box');

		await TriggerPage.fillContentPlaceholder(MOCK_CHANNEL_DATA.pc1);
		await TriggerPage.fillButtonTextPlaceholder(MOCK_CHANNEL_DATA.pc2);

		assert.notEqual(TriggerPage.saveBtnDisabled, 'disabled', 'Trigger Button disabled');
		assert.notOk(TriggerPage.hasInCompleteFieldClassOnPlaceholder);

		await TriggerPage.clickSaveButton();
		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorAfterFormSave, detail: {
					formValues: {
						id: 'SC_01',
						channel: 'EMAIL'
					},
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		await settled();
		assert.ok(successFlash.calledOnce, 'Trigger Created Successfully');
		await settled();

		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();
		await settled();
		await TriggerPage.clickBasicsNextButton();

		await settled();
		await TriggerPage.clickConfigNextButton();

		sinon.stub(document, 'querySelector').returns(mockIframeElement);

		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.onload, detail: { query: { type: 'email' } } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorFormChange, detail: {
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		document.querySelector.restore();

		await TriggerPage.channelListCardsCollection.objectAt(1).tabClick();
		await TriggerPage.channelListCardsCollection.objectAt(1).tabClick();
		const tabBtns = document.querySelectorAll('.cust_tabs__item');

		await triggerKeyEvent(tabBtns[0], 'keydown', keyStrokes.RIGHT_ARROW);
		await triggerKeyEvent(tabBtns[0], 'keydown', keyStrokes.LEFT_ARROW);

		assert.equal(TriggerPage.contentPlaceholderValue, MOCK_CHANNEL_DATA.pc1);
		assert.equal(TriggerPage.buttonTextPlaceholderValue, MOCK_CHANNEL_DATA.pc2);

		await TriggerPage.clickSaveButton();
		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorAfterFormSave, detail: {
					formValues: {
						id: 'SC_01',
						channel: 'EMAIL'
					},
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		await settled();
		assert.ok(successFlash.called, 'Trigger updated Successfully');
	});

	test('Should able to add & edit slack & msteams channel configuration', async function (assert) {
		let iframeWindow = { postMessage: sinon.stub() };
		let mockIframeElement = { contentWindow: iframeWindow };

		stubCurrentAccount({
			isSingleWsMode: false,
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 8,
			installedApps: {
				service_bot_slack: true,
				msteams: {
					version: 'v6'
				}
			},
			csatSurvey: {
				iframe_origin: SURVEY_SERV__TEST_ORGIN
			},
			subscription: {
				subscription_plan: "Enterprise"
			}
		});

		const successFlash = spyFlashMessage('success');
		this.surveyServService = this.owner.lookup('service:survey-serv');
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.server.create('survey');

		this.surveyId = "1";
		await renderComponent();
		// Add trigger
		await setupTriggerBasicsAndConfigData();
		await handleChannelConfigurations(mockIframeElement);
		await TriggerPage.clickSaveButton();
		await handleCollectorFormSaves();

		await settled();
		assert.ok(successFlash.called, 'Trigger created Successfully');

		// Edit trigger
		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();
		await settled();
		await TriggerPage.clickBasicsNextButton();
		await settled();
		await TriggerPage.clickConfigNextButton();

		await handleChannelConfigurations(mockIframeElement);
		await TriggerPage.clickSaveButton();
		await handleCollectorFormSaves();

		await settled();
		assert.ok(successFlash.called, 'Trigger updated Successfully');
	});


	test('Should able to add & edit email embed channel', async function (assert) {
		this.server.get('api/_/ws/:ws_id/survey-triggers/reply-template', () => {
			return {
				"email_template": {
					"subject": "Survey Reply",
					"body": "Survey Reply Body"
				}
			};
		});

		const successFlash = spyFlashMessage('success');
		this.surveyServService = this.owner.lookup('service:survey-serv');
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.server.create('survey');

		this.surveyId = "1";
		await renderComponent();
		// Add trigger
		await setupTriggerBasicsAndConfigData(true);
		await TriggerPage.clickSaveButton();

		await settled();
		assert.ok(successFlash.called, 'Trigger created Successfully');

		// Edit trigger
		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();
		await settled();
		await TriggerPage.clickBasicsNextButton();
		await settled();
		await TriggerPage.clickConfigNextButton();

		//back from channel page
		await TriggerPage.clickChannelBackButton();

		//event update
		await TriggerPage.clickManuallyAddInput();
		await TriggerPage.clickConfigNextButton();
		await TriggerPage.clickSaveButton();
		await settled();
		assert.ok(successFlash.called, 'Trigger updated Successfully');
	});

	test('Should able to add to change email embed channel to email channel', async function (assert) {
		let iframeWindow = { postMessage: sinon.stub() };
		let mockIframeElement = { contentWindow: iframeWindow };

		const successFlash = spyFlashMessage('success');
		this.server.createList('survey-trigger', 1, 'withEmailEmbed', { trigger_type: 1, workspace_id: "8" });
		this.server.create('survey');
		this.surveyServService = this.owner.lookup('service:survey-serv');
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.surveyId = "1";

		await renderComponent();
		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();
		await settled();
		await TriggerPage.clickBasicsNextButton();
		await settled();

		await TriggerPage.clickAutoAddInput();
		await FormFields.selectBasicDropdown('key-dropdown', 't:fs.surveys.event_changed.custom_event_changed');
		await click(document.querySelector('.from--field-dropdown .ember-power-select-option'));
		await click(document.querySelector('.to--field-dropdown .ember-power-select-option'));
		await TriggerPage.clickConfigNextButton();

		await handleChannelConfig('email', 0, mockIframeElement);

		await TriggerPage.clickSaveButton();
		await handleCollectorFormSaves(['email']);
		await settled();
		assert.ok(successFlash.called, 'Trigger updated Successfully');
	});

	test('Should able to add new or remove existing channel', async function (assert) {
		let iframeWindow = { postMessage: sinon.stub() };
		let mockIframeElement = { contentWindow: iframeWindow };
		stubCurrentAccount({
			isSingleWsMode: false,
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 8,
			installedApps: {
				'service_bot_slack': true,
				'msteams': {
					version: 'v6'
				}
			},
			csatSurvey: {
				iframe_origin: SURVEY_SERV__TEST_ORGIN
			},
			subscription: {
				subscription_plan: "Enterprise"
			}
		});

		const successFlash = spyFlashMessage('success');
		this.server.createList('survey-trigger', 1, 'withMulitpleCollectors', { trigger_type: 1, workspace_id: "8" });
		this.server.create('survey');
		this.surveyServService = this.owner.lookup('service:survey-serv');
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.surveyId = "1";

		await renderComponent();
		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();
		await settled();
		await TriggerPage.clickBasicsNextButton();
		await settled();
		await TriggerPage.clickConfigNextButton();
		await settled();

		await handleChannelConfig('email', 0, mockIframeElement);
		//removing the channel
		await TriggerPage.channelListCardsCollection.objectAt(1).tabCbClick();

		//adding the channel
		await handleChannelConfig('slack', 2, mockIframeElement);

		await TriggerPage.clickSaveButton();
		await handleCollectorFormSaves(['email', '', 'slack']);
		await settled();
		assert.ok(successFlash.called, 'Trigger updated Successfully');
	});

	test('Should able to delete the loaded iframe - email', async function (assert) {
		let iframeWindow = { postMessage: sinon.stub() };
		let mockIframeElement = { contentWindow: iframeWindow };
		stubCurrentAccount({
			isSingleWsMode: false,
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 8,
			installedApps: { 'service_bot_slack': true, 'msteams': true },
			csatSurvey: {
				iframe_origin: SURVEY_SERV__TEST_ORGIN
			},
			subscription: {
				subscription_plan: "Enterprise"
			}
		});

		const successFlash = spyFlashMessage('success');
		this.server.createList('survey-trigger', 1, 'withMulitpleCollectors', { trigger_type: 1, workspace_id: "8" });
		this.server.create('survey');
		this.surveyServService = this.owner.lookup('service:survey-serv');
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.surveyId = "1";

		await renderComponent();
		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();
		await settled();
		await TriggerPage.clickBasicsNextButton();
		await settled();
		await TriggerPage.clickConfigNextButton();
		await settled();

		await handleChannelConfig('email', 0, mockIframeElement);
		//removing the email channel
		await TriggerPage.channelListCardsCollection.objectAt(0).tabCbClick();

		await TriggerPage.clickSaveButton();
		// await handleCollectorFormSaves(['email', '', 'slack']);
		await settled();
		assert.ok(successFlash.called, 'Trigger updated Successfully');
	});

	test('Should able to update survey & trigger type - corresponding collectors will update', async function (assert) {
		let iframeWindow = { postMessage: sinon.stub() };
		let mockIframeElement = { contentWindow: iframeWindow };

		const successFlash = spyFlashMessage('success');
		this.server.createList('survey-trigger', 1, 'withAdditionalData', { trigger_type: 1, workspace_id: "8" });
		this.server.createList('survey', 10);
		this.surveyServService = this.owner.lookup('service:survey-serv');
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.surveyId = "1";

		await render(hbs`<Admin::ModuleSurveys />`);
		await TriggerPage.clickTriggerTab();
		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();
		await settled();
		await TriggerPage.clickBasicsNextButton();
		await settled();
		await TriggerPage.clickConfigNextButton();
		await settled();

		await handleChannelConfig('email', 0, mockIframeElement);
		await settled();
		await TriggerPage.clickChannelBackButton();
		await settled();
		await TriggerPage.clickConfigBackButton();
		await settled();

		//update trigger type
		await TriggerPage.clickTriggerTypeRadioBtn.objectAt(1).click();
		await TriggerPage.clickTriggerTypeRadioBtn.objectAt(0).click();

		//update survey data
		await TriggerPage.clickDeleteSurveyBtn();
		await TriggerPage.clickAssociateSurveyLink();
		await TriggerPage.surveyListCard.objectAt(1).click();
		await TriggerPage.clickAddSurveyBtn();
		await TriggerPage.clickBasicsNextButton();

		await FormFields.selectBasicDropdown('key-dropdown', 't:fs.surveys.event_changed.custom_event_changed');
		await click(document.querySelector('.from--field-dropdown .ember-power-select-option'));
		await click(document.querySelector('.to--field-dropdown .ember-power-select-option'));
		await FormFields.selectSingle('audience', '1');
		await TriggerPage.clickConfigNextButton();

		await settled();
		await handleChannelConfig('email', 0, mockIframeElement);
		await settled();
		await TriggerPage.clickSaveButton();
		await handleCollectorFormSaves(['email']);
		await settled();
		assert.ok(successFlash.called, 'Trigger updated Successfully');
	});

	test('Should throw error message when email embed & template api fails', async function (assert) {
		this.server.get('api/_/ws/:ws_id/satisfaction-surveys/:id/email-embed', {}, 500);
		this.server.get('api/_/ws/:ws_id/survey-triggers/reply-template', {}, 500);

		const dangerFlash = spyFlashMessage('danger');
		this.server.createList('survey-trigger', 1, 'withEmailEmbed', { trigger_type: 1, workspace_id: "8" });
		this.server.create('survey');
		this.surveyId = "1";

		await renderComponent();
		await TriggerPage.triggerItems.objectAt(1).triggerNameLink() ;
		await settled();
		await TriggerPage.clickBasicsNextButton();
		await settled();
		await TriggerPage.clickConfigNextButton();

		await settled();
		assert.equal(dangerFlash.callCount, 2, 'Danger flash message shown when delete API fails');
	});

	test('Should show discard confirmation popup in edit trigger modal', async function (assert) {
		this.server.get('/api/_/ws/:id/ticket_form_fields', () => {
			return {
				ticket_fields: MAJOR_INCIDENT_FORM_FIELDS, // default + custom
				meta: {},
			};
		});

		this.server.createList('survey-trigger', 1, 'withEmailEmbed', { trigger_type: 1, workspace_id: "8" });
		this.server.create('survey');
		this.surveyId = "1";

		await renderComponent();
		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();

		await settled();
		await TriggerPage.fillNameInput('Trigger updated');
		await TriggerPage.clickBasicsNextButton();
		await settled();

		await TriggerPage.clickAutoAddInput();
		await click('.key--field-dropdown input');
		assert.ok(document.querySelector('.ember-basic-dropdown-content').textContent.includes('Major incident type'), 'Major incident type option visble');

		await TriggerPage.clickCloseSideModal();
		assert.ok(TriggerPage.isUnsavedDialogVisible, 'Unsaved Dialog shown')
		await TriggerPage.clickUnsavedDialogProceedBtn();
	});

	test('Should able to show upgrade banner in teams channel', async function (assert) {
		let iframeWindow = { postMessage: sinon.stub() };
		let mockIframeElement = { contentWindow: iframeWindow };
		stubCurrentAccount({
			isSingleWsMode: false,
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 8,
			installedApps: {
				'service_bot_slack': true,
				msteams: {}
			},
			csatSurvey: {
				iframe_origin: SURVEY_SERV__TEST_ORGIN
			},
			subscription: {
				subscription_plan: "Enterprise"
			}
		});

		this.surveyServService = this.owner.lookup('service:survey-serv');
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.server.create('survey');

		this.surveyId = "1";
		await renderComponent();
		await setupTriggerBasicsAndConfigData();
		await handleChannelConfig('email', 0, mockIframeElement);

		await TriggerPage.channelListCardsCollection.objectAt(1).tabClick();
		assert.ok(TriggerPage.upgradeBannerVisible, 'Teams upgrade banner viisble');
	});

	test('Should show only event based trigger type for starter and growth plans - create trigger modal', async function (assert) {
		stubCurrentAccount(TEST_GROWTH_PLAN_ACCOUNT);

		this.server.create('survey');
		this.surveyId = "1";
		await renderComponent();
		await TriggerPage.clickAddTriggerButton();
		assert.equal(TriggerPage.triggerTypeCount, 1, 'Only Event based trigger type visible')
	});

	test('Should show only event based trigger type for starter and growth plans - edit trigger modal', async function (assert) {
		stubCurrentAccount(TEST_GROWTH_PLAN_ACCOUNT);

		this.server.createList('survey-trigger', 1, 'withEmailEmbed', { trigger_type: 1, workspace_id: "8" });
		this.server.create('survey');
		this.surveyId = "1";

		await renderComponent();
		await TriggerPage.triggerItems.objectAt(1).triggerNameLink() ;
		await settled();
		assert.equal(TriggerPage.triggerTypeCount, 1, 'Only Event based trigger type visible')
	});

	test('Should allow a agent to edit the trigger type in downgrade scenario - from Enterprise to Growth', async function (assert) {
		stubCurrentAccount(TEST_GROWTH_PLAN_ACCOUNT);

		this.server.createList('survey-trigger', 1, { trigger_type: 2, workspace_id: "8" });
		this.server.create('survey');
		this.surveyId = "1";

		await renderComponent();
		await TriggerPage.triggerItems.objectAt(1).triggerNameLink() ;
		await settled();

		assert.equal(TriggerPage.triggerTypeCount, 2);
		assert.ok(document.querySelector('[name="survey-trigger[name]"]').hasAttribute('disabled'), 'All fields are disabled')
		await TriggerPage.clickTriggerTypeRadioBtn.objectAt(0).click();
		assert.notOk(document.querySelector('[name="survey-trigger[name]"]').hasAttribute('disabled'), 'All fields are enabled')
	});

	test('Should show error message if the event is not found', async function (assert) {
		this.server.createList('survey-trigger', 1, {
			trigger_type: 1,
			workspace_id: "8",
			event: {
				"name": "status1",
				"from": 2,
				"to": 3
			},
			audience: ["requester"]
		});
		this.server.create('survey');
		this.surveyId = "1";

		await renderComponent();
		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();

		await settled();
		await TriggerPage.clickBasicsNextButton();
		await settled();

		assert.dom('.trigger-event-change-field.incomplete-field').doesNotExist();
		await TriggerPage.clickConfigNextButton();
		assert.dom('.trigger-event-change-field.incomplete-field').exists();
	});

	test('Should add a trigger(EVENTS/DEPARTMENT) and verify autocomplete options in MSP mode', async function (assert) {
		this.server.get('/ws/:wid/search/autocomplete/search/autocomplete/departments', () => {
			return {
				results: DEPARTMENTS_AUTO_COMPLETE
			};
		});
		stubCurrentAccount({
			...TEST_ACCOUNT,
			msp: true,
			currentWorkspaceId: 1
		 });
		this.server.createList('survey', 10);

		await render(hbs`<Admin::ModuleSurveys />`);
		await TriggerPage.clickTriggerTab();

		// Click Add Trigger button
		await TriggerPage.clickAddTriggerButton();

		// Fill the name and select event-based trigger type
		await TriggerPage.fillNameInput('MSP Trigger');
		await TriggerPage.clickTriggerTypeRadioBtn.objectAt(0).click();

		// Associate a survey
		await TriggerPage.clickAssociateSurveyLink();
		await TriggerPage.surveyListCard.objectAt(0).click();
		await TriggerPage.clickAddSurveyBtn();

		// Click Next button to go to the configuration page
		await TriggerPage.clickBasicsNextButton();

		// Add a condition: Department -> includes operator -> search for "dev"
		await TriggerPage.clickAddCondition();
		await TriggerPage.selectOptionByText('Department');
		await TriggerPage.clickConditionOperatorDD.objectAt(0).click();

		let fieldSelector = '[data-test-field-name="fieldVal"]';
		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, 'Dev');

		// assert.dom('.ember-power-select-option.survey-trigger-option').exists('Autocomplete options have the correct class in MSP mode');
		assert.equal(TriggerPage.mspAutocompleteOption.objectAt(0).text, 'Development (Global)', 'Option matching - 0');
		assert.equal(TriggerPage.mspAutocompleteOption.objectAt(1).text, 'HR (Client 1)', 'Option matching - 1');
		assert.equal(TriggerPage.mspAutocompleteOption.objectAt(2).text, 'DUMMY_TEST (Client 2) <dummy@sample.com>', 'Option matching - 2');
		assert.equal(TriggerPage.mspAutocompleteOption.objectAt(3).text, 'DUMMY_TEST_2 (Client 3) <+092019302930>', 'Option matching - 3');
		assert.equal(TriggerPage.mspAutocompleteOption.objectAt(4).text, 'DUMMY_TEST_3 (Client 4)', 'Option matching - 4');

		await selectChoose(fieldSelector, 'li.survey-trigger-option:nth-child(1)', 'Development (Global)');
		assert.equal(TriggerPage.mspAutocompleteSelected.objectAt(0).text, 'Development (Global)', 'Value selected');
		assert.dom('.survey-autocomplete-deactivated').doesNotExist('Client is enabled')
		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, 'DUMMY_TEST_3');

		await selectChoose(fieldSelector, 'li.survey-trigger-option:nth-child(5)', 'DUMMY_TEST_3 (Client 4)');

		assert.equal(TriggerPage.mspAutocompleteSelected.objectAt(0).text, 'DUMMY_TEST_3 (Client 4)', 'Value selected');
		assert.dom('.survey-autocomplete-deactivated').exists('Client is disabled');
		await TriggerPage.clickConfigNextButton();
	});

	test('Should add a local trigger(EVENTS/DEPARTMENT) and verify autocomplete options in MSP mode', async function (assert) {
		this.server.get('/ws/:wid/search/autocomplete/search/autocomplete/departments', () => {
			return {
				results: DEPARTMENTS_AUTO_COMPLETE
			};
		});
		stubCurrentAccount({
			...TEST_ACCOUNT,
			msp: true,
		 });
		this.server.createList('survey', 10);

		await render(hbs`<Admin::ModuleSurveys />`);
		await TriggerPage.clickTriggerTab();

		// Click Add Trigger button
		await TriggerPage.clickAddTriggerButton();

		// Fill the name and select event-based trigger type
		await TriggerPage.fillNameInput('MSP Trigger');
		await TriggerPage.clickTriggerTypeRadioBtn.objectAt(0).click();

		// Associate a survey
		await TriggerPage.clickAssociateSurveyLink();
		await TriggerPage.surveyListCard.objectAt(0).click();
		await TriggerPage.clickAddSurveyBtn();

		// Click Next button to go to the configuration page
		await TriggerPage.clickBasicsNextButton();

		// Add a condition: Department -> includes operator -> search for "dev"
		await TriggerPage.clickAddCondition();
		await TriggerPage.selectOptionByText('Department');
		await TriggerPage.clickConditionOperatorDD.objectAt(0).click();

		let fieldSelector = '[data-test-field-name="fieldVal"]';
		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, 'Dev');

		// assert.dom('.ember-power-select-option.survey-trigger-option').exists('Autocomplete options have the correct class in MSP mode');
		assert.equal(TriggerPage.mspAutocompleteOption.objectAt(0).text, 'Development', 'Option matching - 0');
		assert.equal(TriggerPage.mspAutocompleteOption.objectAt(1).text, 'HR', 'Option matching - 1');
		assert.equal(TriggerPage.mspAutocompleteOption.objectAt(2).text, 'DUMMY_TEST <dummy@sample.com>', 'Option matching - 2');
		assert.equal(TriggerPage.mspAutocompleteOption.objectAt(3).text, 'DUMMY_TEST_2 <+092019302930>', 'Option matching - 3');
		assert.equal(TriggerPage.mspAutocompleteOption.objectAt(4).text, 'DUMMY_TEST_3', 'Option matching - 4');

		await selectChoose(fieldSelector, 'li.survey-trigger-option:nth-child(1)', 'Development');
		assert.equal(TriggerPage.mspAutocompleteSelected.objectAt(0).text, 'Development', 'Value selected');
		assert.dom('.survey-autocomplete-deactivated').doesNotExist('Client is enabled')

		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, 'DUMMY_TEST');
		await selectChoose(fieldSelector, 'li.survey-trigger-option:nth-child(3)', 'DUMMY_TEST <dummy@sample.com>');
		assert.equal(TriggerPage.mspAutocompleteSelected.objectAt(0).text, 'DUMMY_TEST <dummy@sample.com>', 'Value selected with email');


		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, 'DUMMY_TEST_2');
		await selectChoose(fieldSelector, 'li.survey-trigger-option:nth-child(4)', 'DUMMY_TEST_2 <+092019302930>');
		assert.equal(TriggerPage.mspAutocompleteSelected.objectAt(0).text, 'DUMMY_TEST_2 <+092019302930>', 'Value selected with phone number');


		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, 'DUMMY_TEST_3');
		await selectChoose(fieldSelector, 'li.survey-trigger-option:nth-child(5)', 'DUMMY_TEST_3');
		assert.equal(TriggerPage.mspAutocompleteSelected.objectAt(0).text, 'DUMMY_TEST_3', 'Value selected with disabled client');
		assert.dom('.survey-autocomplete-deactivated').exists('Client is disabled');



		await TriggerPage.clickConfigNextButton();
	});

	test('Should add a trigger(EVENTS/WORKSPACE) and verify autocomplete options in MSP mode', async function (assert) {
		const autocompleteResponse = [
			{ "id": 11, "name": "Client A", state: 'active' },
			{ "id": 12, "name": "Client B", state: 'inactive' }
		];
		this.server.get('/search/autocomplete/workspaces', () => {
				return { results: autocompleteResponse }
		});

		stubCurrentAccount({
			...TEST_ACCOUNT,
			msp: true,
			currentWorkspaceId: 1
		 });
		this.server.createList('survey', 10);

		await render(hbs`<Admin::ModuleSurveys />`);
		await TriggerPage.clickTriggerTab();

		// Click Add Trigger button
		await TriggerPage.clickAddTriggerButton();

		// Fill the name and select event-based trigger type
		await TriggerPage.fillNameInput('MSP Trigger');
		await TriggerPage.clickTriggerTypeRadioBtn.objectAt(0).click();

		// Associate a survey
		await TriggerPage.clickAssociateSurveyLink();
		await TriggerPage.surveyListCard.objectAt(0).click();
		await TriggerPage.clickAddSurveyBtn();

		// Click Next button to go to the configuration page
		await TriggerPage.clickBasicsNextButton();

		// Add a condition: Department -> includes operator -> search for "dev"
		await TriggerPage.clickAddCondition();
		await TriggerPage.selectOptionByText(this.intl.t('fs.common.workspace'));
		await TriggerPage.clickConditionOperatorDD.objectAt(0).click();

		let fieldSelector = '[data-test-field-name="fieldVal"]';
		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, 'Client');
		await settled();

		// assert.dom('.ember-power-select-option.survey-trigger-option').exists('Autocomplete options have the correct class in MSP mode');
		assert.equal(TriggerPage.mspAutocompleteOption.objectAt(0).text, 'Client A', 'Option matching - 0');
		assert.equal(TriggerPage.mspAutocompleteOption.objectAt(1).text, 'Client B', 'Option matching - 1');


		await selectChoose(fieldSelector, 'li.survey-trigger-option:nth-child(1)', 'Client A');
		assert.equal(TriggerPage.mspAutocompleteSelected.objectAt(0).text, 'Client A', 'Value selected');
		assert.dom('.survey-autocomplete-deactivated').doesNotExist('Client is enabled')
		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, 'Cli');

		await selectChoose(fieldSelector, 'li.survey-trigger-option:nth-child(2)', 'Client B');

		assert.equal(TriggerPage.mspAutocompleteSelected.objectAt(0).text, 'Client B', 'Value selected');
		assert.dom('.survey-autocomplete-deactivated').exists('Client is disabled');
		await TriggerPage.clickConfigNextButton();
	});

	test('MSP_ENV: Should not show slack channel for MSP', async function (assert) {
		window.WorkspaceStrategiesUtils = {
			isSharedCatalog: () => {
				return true;
			}
		};
		assert.expect(4);
		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};
		stubCurrentAccount({
			...TEST_ACCOUNT,
			currentWorkspaceId: 1,
			subscription: {
				subscription_plan: "Core"
			}
		});	

		this.server.createList('survey', 10);
		this.server.createList('survey-trigger', 1, { trigger_type: 2, workspace_id: "8" });

		await render(hbs`<Admin::ModuleSurveys />`);
		await TriggerPage.clickTriggerTab();

		await TriggerPage.clickAddTriggerButton();
		await TriggerPage.fillNameInput('MSP Trigger');
		await TriggerPage.clickAssociateSurveyLink();
		await TriggerPage.surveyListCard.objectAt(0).click();
		await TriggerPage.clickAddSurveyBtn();

		await TriggerPage.clickBasicsNextButton();

		await FormFields.selectBasicDropdown('key-dropdown', 't:fs.surveys.event_changed.custom_event_changed');
		await click(document.querySelector('.from--field-dropdown .ember-power-select-option'));
		await click(document.querySelector('.to--field-dropdown .ember-power-select-option'));

		await FormFields.selectBasicDropdownByClassName('all-or-any-dropdown .ember-basic-dropdown-trigger', 't:fs.common.module_views.advanced_view_query.match_all:()');
		await TriggerPage.clickAddCondition();
		await TriggerPage.selectOptionByText('Subject');
		await TriggerPage.clickConditionOperatorDD.objectAt(0).click();
		await TriggerPage.fillConditionText('condition');

		await TriggerPage.clickConfigNextButton();
		sinon.stub(document, 'querySelector').returns(mockIframeElement);
		window.dispatchEvent(new MessageEvent('message', {
			data: { name: SURVEY_SERV_MFE_EVENTS.onload, detail: { query: { type: 'email' } } },
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorFormChange, detail: {
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		document.querySelector.restore();

		// slack is not present data-test-id="slack-tab"
		assert.equal(TriggerPage.channelListCardsCollection.length, 2, 'Only email and portal channel should be available in MSP mode');
		assert.dom('[data-test-id="slack-tab"]').doesNotExist('Slack channel is not present');
		assert.equal(TriggerPage.channelListCardsCollection.objectAt(0).text, this.intl.t('fs.surveys.channels.tabs.email'), 'Email channel should be available');
		assert.equal(TriggerPage.channelListCardsCollection.objectAt(1).text, this.intl.t('fs.surveys.channels.tabs.portal'), 'Portal channel should be available');
	});
});

