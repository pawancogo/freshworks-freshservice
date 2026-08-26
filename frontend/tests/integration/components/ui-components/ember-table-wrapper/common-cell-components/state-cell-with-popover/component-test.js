import { module, test } from 'qunit';
import { triggerEvent, render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { htmlSafe } from '@ember/template';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

async function renderComponent(entity, params) {
  const req = this.server.create(entity, params);
  const storeMap = {}; storeMap[entity] = req;
  this.store.pushPayload(storeMap);

  this.model = this.store.peekRecord(entity, req.id);
  this.value = this.model.statusName;
  this.options = {}; this.options.module = entity;

  await render(hbs`<UiComponents::EmberTableWrapper::CommonCellComponents::StateCellWithPopover
      @row	= {{this.model}}
      @value 	= {{this.value}}
      @options 	= {{this.options}}
    />`);
}

async function renderComponentWithRtl(isRtl) {
	let onbReq = this.server.create('onboarding-request', { status: 3 });
	this.store.pushPayload({ onboardingRequest: onbReq });
	this.model = this.store.peekRecord('onboarding-request', onbReq.id);
	this.value = this.model.statusName;
	this.options = {}; this.options.module = 'onboarding-request';
	stubCurrentAccount(TEST_ACCOUNT);
	stubCurrentUser({isRtl}); // NON RTL

	await render(hbs`
	<div class="page-sidebar"></div>
	<div id="ember-table-component"></div>
	<div class="ember-modal-body"></div>
	<UiComponents::EmberTableWrapper::CommonCellComponents::StateCellWithPopover
		@row     = {{this.model}}
		@value   = {{this.value}}
		@options = {{this.options}}
	/>`);
}

const SELECTORS = {
	tooltipTarget: '[data-test-id="state-badge-wrapper"] .ember-tooltip-target'
}

const TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

const stakeholdersDelegateeInfo = [
	{
		"id": 2,
		"actor_name": "Reporting Manager",
		"created_at": "2024-04-25T19:27:04+05:30",
		"user_details": {
			"id": 29001377428,
			"name": "Fresh Stark (Me)",
			"email": "freshstark@yopmail.com",
			"is_deleted": true
		},
		"delegatee_details": {
			"id": 1243237397,
			"name": "Req",
			"email": "req@yopmail.com",
			"is_deleted": false
		}
	},
	{
		"id": 3,
		"actor_name": "Employee",
		"created_at": "2024-04-25T19:27:04+05:30",
		"user_details": {
			"id": 29001377432,
			"name": "",
			"email": "andrea@freshservice.com",
			"is_deleted": false
		},
		"delegatee_details": {
			"id": 1243237397,
			"name": "",
			"email": "req@yopmail.com",
			"is_deleted": true
		}
	}
];

module('Integration | Component | ui-components/ember-table-wrapper/common-cell-components/state-cell-with-popover', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

  hooks.beforeEach(function() {
    this.store = this.owner.lookup('service:store');
  })

  test('Request in Being processed state does not have due tooltips', async function(assert) {
    const threeDaysBefore = new Date(new Date() - 3 * 24 * 60 * 60 * 1000).toISOString();
    await renderComponent.call(this, 'onboarding-request', { created_at: threeDaysBefore });
    assert.dom('[data-test-id="status-dropdown"] .status-list-trigger').doesNotHaveClass('hint--top', 'Being processed requests do not have due tooltips.');
  })

  test('Request in Awaiting information state has due tooltips if they are raised more than 2 days back', async function(assert) {
    const threeDaysBefore = new Date(new Date() - 3 * 24 * 60 * 60 * 1000).toISOString();
    await renderComponent.call(this, 'onboarding-request', { status: 1, created_at: threeDaysBefore });
    assert.dom('[data-test-id="status-dropdown"] .status-list-trigger').hasAttribute('aria-label', `${this.intl.t("fs.employee_journeys.awaiting_since", { status: 'Awaiting information', count: 3 })}`, 'The request has been due for 3 days');

  })

  test('Request in Awaiting information state shows stakeholder info while clicking send remminder button in offboarding requests module', async function(assert) {
    const stakeholdersInfo = [
      {
        "id": 2,
        "actor_name": "Reporting Manager",
        "created_at": "2024-04-25T19:27:04+05:30",
        "user_details": {
          "id": 29001377428,
          "name": "Fresh Stark (Me)",
          "email": "freshstark@yopmail.com",
          "is_deleted": false
        },
        "delegatee_details": null
      },
      {
        "id": 3,
        "actor_name": "Employee",
        "created_at": "2024-04-25T19:27:04+05:30",
        "user_details": {
          "id": 29001377432,
          "name": "",
          "email": "andrea@freshservice.com",
          "is_deleted": false
        },
        "delegatee_details": null
      }
    ];
		const successFlash = spyFlashMessage('success');

    await renderComponent.call(this, 'offboarding-request', { status: 1, stakeholders_info: stakeholdersInfo });

    assert.dom('[data-test-id="state-cell"]').hasClass('ember-badge-warning', 'Request is in awaiting information state.');

    await click('[data-test-id="send-reminder-icon"]');
    assert.dom('.stakeholder-card-content').isVisible('On clicking the send reminder button, stakeholder popover is visible.');

    assert.dom('[data-test-id="stakeholder-container-0"] [data-test-role="stakeholder-details"] .stakeholder-title').hasText(stakeholdersInfo[0].actor_name, 'Stakeholder actor name is shown.');
    assert.dom('[data-test-id="stakeholder-container-0"] [data-test-role="stakeholder-details"] .stakeholder-user').hasText(stakeholdersInfo[0].user_details.name, 'Stakeholder user name is shown.');
    assert.dom('[data-test-id="stakeholder-container-1"] [data-test-role="stakeholder-details"] .stakeholder-title').hasText(stakeholdersInfo[1].actor_name, 'Stakeholder actor name is shown.');
    assert.dom('[data-test-id="stakeholder-container-1"] [data-test-role="stakeholder-details"] .stakeholder-user').hasText(stakeholdersInfo[1].user_details.email, 'Stakeholder user email is shown when name is not available.');

    assert.dom('[data-test-id="stakeholder-container-0"] [data-test-id="send-reminder-btn"]').exists('Send reminder button is shown');

    await click('[data-test-id="stakeholder-container-0"] [data-test-id="send-reminder-btn"]');

    assert.ok(successFlash.calledOnce, 'Reminder sent successfully toaster called.');
    assert.dom('[data-test-id="stakeholder-container-0"] [data-test-id="send-reminder-btn"]').doesNotExist('When send reminder is clicked, the button is gone.');
    assert.dom('[data-test-id="stakeholder-container-0"] [data-test-id="reminder-sent-txt"]').exists('The button is replaced with reminder sent text.');

    assert.dom('[data-test-id="stakeholder-container-0"] [data-test-role="delegatee-details"]').doesNotExist('Delegatee details does not exist.');
    assert.dom('[data-test-id="stakeholder-container-1"] [data-test-role="delegatee-details"]').doesNotExist('Delegatee details does not exist.');

    await triggerEvent(`${SELECTORS.tooltipTarget}`, 'mouseleave');
    assert.dom('.stakeholder-card-content').hasStyle({visibility: 'hidden'}, 'On leaving the state-cell, stakeholder popover is hidden.');

  })

  test('Send reminder is disabled for deactivated/forgotten stakholders in offboarding requests module', async function(assert) {
    const deletedStakeholdersInfo = [
      {
        "id": 2,
        "actor_name": "Reporting Manager",
        "created_at": "2024-04-25T19:27:04+05:30",
        "user_details": {
          "id": 29001377428,
          "name": "Fresh Stark (Me)",
          "email": "freshstark@yopmail.com",
          "is_deleted": true  // deactivated user or forgotten within 30 days
        },
        "delegatee_details": null
      },
      {
        "id": 3,
        "actor_name": "Employee",
        "created_at": "2024-04-25T19:27:04+05:30",
        "user_details": null, // forgotten user
        "delegatee_details": null
      }
    ];

    await renderComponent.call(this, 'offboarding-request', { status: 1, stakeholders_info: deletedStakeholdersInfo });

    await click('[data-test-id="send-reminder-icon"]');
    assert.dom('[data-test-id="stakeholder-container-0"] [data-test-id="send-reminder-btn"]').isDisabled('For deactivated user, send reminder button is disabled.');
    assert.dom('[data-test-id="stakeholder-container-1"] [data-test-id="send-reminder-btn"]').isDisabled('For forgotten user, send reminder button is disabled.');
  })

  test('Stake holders with delegatees are shown properly in onboarding requests module', async function(assert) {
    await renderComponent.call(this, 'onboarding-request', { status: 1, stakeholders_info: stakeholdersDelegateeInfo });

    await click('[data-test-id="send-reminder-icon"]');

    assert.dom('[data-test-id="stakeholder-container-0"] [data-test-role="stakeholder-details"] .stakeholder-title').hasText(stakeholdersDelegateeInfo[0].actor_name, 'Stakeholder actor name is shown.');
    assert.dom('[data-test-id="stakeholder-container-0"] [data-test-role="stakeholder-details"] .stakeholder-user').hasText(stakeholdersDelegateeInfo[0].user_details.name, 'Stakeholder user name is shown.');
    assert.dom('[data-test-id="stakeholder-container-1"] [data-test-role="stakeholder-details"] .stakeholder-title').hasText(stakeholdersDelegateeInfo[1].actor_name, 'Stakeholder actor name is shown.');
    assert.dom('[data-test-id="stakeholder-container-1"] [data-test-role="stakeholder-details"] .stakeholder-user').hasText(stakeholdersDelegateeInfo[1].user_details.email, 'Stakeholder user email is shown when name is not available.');

    assert.dom('[data-test-id="stakeholder-container-0"] [data-test-role="delegatee-details"] .stakeholder-title').containsText(this.intl.t('fs.common.delegated_to'), 'Delegatee title is shown.');
    assert.dom('[data-test-id="stakeholder-container-0"] [data-test-role="delegatee-details"] .stakeholder-user').hasText(stakeholdersDelegateeInfo[0].delegatee_details.name, 'Delegatee user name is shown.');
    assert.dom('[data-test-id="stakeholder-container-1"] [data-test-role="delegatee-details"] .stakeholder-title').containsText(this.intl.t('fs.common.delegated_to'), 'Delegatee title is shown.');
    assert.dom('[data-test-id="stakeholder-container-1"] [data-test-role="delegatee-details"] .stakeholder-user').hasText(stakeholdersDelegateeInfo[1].delegatee_details.email, 'Delegatee user email is shown when name is not available.');

    assert.dom('[data-test-id="stakeholder-container-0"] [data-test-id="send-reminder-btn"]').isNotDisabled('Send reminder button is clickable when delegate is not deleted.');
    assert.dom('[data-test-id="stakeholder-container-1"] [data-test-id="send-reminder-btn"]').isDisabled('Send reminder button is disabled when delegate is deleted.');
  })

  test('Send reminder throws error if error thrown by BE', async function(assert) {
    const errorStakeholderInfo = [
      {
        "id": -1, // for error identification
        "actor_name": "Reporting Manager",
        "created_at": "2024-04-25T19:27:04+05:30",
        "user_details": {
          "id": 29001377428,
          "name": "Fresh Stark (Me)",
          "email": "freshstark@yopmail.com",
          "is_deleted": false
        },
        "delegatee_details": null
      }
    ]
		const errorFlashSpy = spyFlashMessage('danger');

    await renderComponent.call(this, 'onboarding-request', { status: 1, stakeholders_info: errorStakeholderInfo });

    await click('[data-test-id="send-reminder-icon"]');
    await click('[data-test-id="stakeholder-container-0"] [data-test-id="send-reminder-btn"]');

    assert.ok(errorFlashSpy.calledOnce, 'Error toaster called.');
    assert.dom('[data-test-id="stakeholder-container-0"] [data-test-id="send-reminder-btn"]').exists('When send reminder is clicked error is thrown and the button is still there.');
    assert.dom('[data-test-id="stakeholder-container-0"] [data-test-id="reminder-sent-txt"]').doesNotExist('As error is thrown, reminder sent text is not shown.');
  });

	test('Send reminder button is shown as icon for better visibility and In-line status change assertions', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);

		await renderComponent.call(this, 'onboarding-request', { status: 1, stakeholders_info: stakeholdersDelegateeInfo });

		assert.dom('[data-test-id="send-reminder-icon"]').isVisible('Send reminder button is shown as icon.');
		await click('[data-test-id="send-reminder-icon"]');
		assert.dom('.stakeholder-card-content').isVisible('The send reminder popover is shown.');

		await click('[data-test-id="status-dropdown"] .status-list-trigger');
		assert.dom('.status-list').exists('Status dropdown is shown.');
		assert.dom('.status-option').exists({ count: 1 }, 'For awaiting information status only one option is shown.');
		assert.dom('.status-option').hasText(this.intl.t('fs.employee_journeys.cancel_request'), 'Only cancel option is shown');

		assert.dom('[data-test-id="state-badge-wrapper"] .ember-tooltip-target').hasAttribute('aria-label', this.intl.t('fs.common.send_reminder'), 'Send reminder icon has proper aria-label');
	});

	test('Inline status change assertions - Cancel', async function(assert) {
		let errorToastrSpy = spyFlashMessage("danger");
		stubCurrentAccount(TEST_ACCOUNT);

		await renderComponent.call(this, 'onboarding-request', { status: 3 });

		// Error scenario handling
		this.server.isError = true;
		await click('[data-test-id="status-dropdown"] .status-list-trigger');
		await click('.status-option:first-child');
		assert.ok(
			errorToastrSpy.calledOnceWithExactly(htmlSafe(this.intl.t('fs.errors.something_went_wrong')))
		);
		this.server.isError = false;
		// Success scenario
		await click('[data-test-id="status-dropdown"] .status-list-trigger');
		await click('.status-option:first-child');
		assert.dom('[data-test-id="status-dropdown"]').doesNotExist('Dropdown is changed to non editable field');
	});

	test('Inline status change assertions - Close', async function(assert) {
		let errorToastrSpy = spyFlashMessage("danger");
		stubCurrentAccount(TEST_ACCOUNT);

		await renderComponent.call(this, 'onboarding-request', { status: 3 });

		// Error scenario handling
		this.server.isError = true;
		await click('[data-test-id="status-dropdown"] .status-list-trigger');
		await click('.status-option:last-child');
		assert.ok(
			errorToastrSpy.calledOnceWithExactly(htmlSafe(this.intl.t('fs.errors.something_went_wrong')))
		);
		this.server.isError = false;
		// Success scenario
		await click('[data-test-id="status-dropdown"] .status-list-trigger');
		await click('.status-option:last-child');
		assert.dom('[data-test-id="status-dropdown"]').doesNotExist('Dropdown is changed to non editable field');
	});

	test('Inline Status change dropdown - NON RTL scenario assertions', async function(assert) {
		await renderComponentWithRtl.call(this, false);

		await click('[data-test-id="status-dropdown"] .status-list-trigger');
		assert.dom('.status-dropdown-content').isVisible('Status dropdown is rendered properly in non RTL mode');
		await click('[data-test-id="status-dropdown"] .status-list-trigger');
	});

	test('Inline Status change dropdown - RTL scenario assertions', async function(assert) {
		await renderComponentWithRtl.call(this, true);

		await render(hbs`
		<div class="page-sidebar"></div>
		<div id="ember-table-component"></div>
		<div class="ember-modal-body"></div>
		<UiComponents::EmberTableWrapper::CommonCellComponents::StateCellWithPopover
			@row     = {{this.model}}
			@value   = {{this.value}}
			@options = {{this.options}}
		/>`);
		await click('[data-test-id="status-dropdown"] .status-list-trigger');
		assert.dom('.status-dropdown-content').isVisible('Status dropdown is rendered properly in RTL mode');
		await click('[data-test-id="status-dropdown"] .status-list-trigger');
	});

})
