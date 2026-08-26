import { render, settled, triggerKeyEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { REPLY_USING_AI_OPTIONS } from 'freshservice/constants/app-components/freddy/editor-copilot/more-responses';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ReplyUsingAi from 'freshservice/tests/pages/components/module-tickets/reply-using-ai';
import { module, test } from 'qunit';

const TRANSLATION_PREFIX = 'fs.freddy_editor_copilot.reply_using_ai';

module('Integration | Component | module-tickets/details/conversation-actions/reply-using-ai', function (hooks) {
	/** Setup test hooks */
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	/** Setup sinon before each */
	hooks.beforeEach(async function () {
		this.sinon = getSinonContext();
		stubCurrentAccount({
			isResponseSuggesterEnabled: true,
			temp_features: ['mee_reply_using_ai']
		});
		this.userHasCopilotForWorkspace = true;
	});

	/** Render component helper */
	function renderComponent() {
		return render(
			hbs`
        <ModuleTickets::Details::ConversationActions::ReplyUsingAi
					@triggerDesign='bar'
          @userHasCopilotForWorkspace={{this.userHasCopilotForWorkspace}}
					@userHasTRSScopedAbilities={{this.userHasTRSScopedAbilities}}
          @onOtherOptionSelect={{this.onOtherOptionSelect}}
					@onSuggestResolutionSelect={{this.onSuggestResolutionSelect}}
					@isTicketResolved={{this.isTicketResolved}}
          @isResolutionGiven={{this.isResolutionGiven}}
					@isResolutionFetching={{this.isResolutionFetching}}
					@isResolutionUnavailable={{this.isResolutionUnavailable}}
          @isFollowUpAllowed={{this.isFollowUpAllowed}}
        />
      `
		);
	}

	test('it renders "Reply using AI" button with correct content', async function (assert) {
		const BUTTON_TITLE = this.intl.t(`${TRANSLATION_PREFIX}.title`);

		/** Button flavors */
		this.triggerDesign = 'button';
		await renderComponent();

		/** Assert that the "Reply using AI" button renders with correct content and icon */
		assert.equal(ReplyUsingAi.button.text, BUTTON_TITLE, 'Title rendered');

		/** Bar flavors */
		this.triggerDesign = 'bar';
		await renderComponent();

		/** Assert that the "Reply using AI" button renders with correct content and icon */
		assert.equal(ReplyUsingAi.button.text, BUTTON_TITLE, 'Title rendered');
		assert.ok(ReplyUsingAi.responseIcon.visible, 'Freddy icon visible');
	});

	test('it renders correct list of options', async function (assert) {
		/** Render the component and open the dropdown */
		await renderComponent();
		await ReplyUsingAi.button.click();

		/** Assert all options are visible */
		assert.ok(ReplyUsingAi.dropdown.options.suggestSteps.visible, 'Suggest resolution steps visible');
		assert.ok(ReplyUsingAi.dropdown.options.acknowledge.visible, 'Acknowledge option visible');
		assert.ok(ReplyUsingAi.dropdown.options.requestInfo.visible, 'Request info option visible');
		assert.ok(ReplyUsingAi.dropdown.options.requestConfirmation.visible, 'Request confirmation option visible');
		assert.ok(ReplyUsingAi.dropdown.options.followUp.visible, 'Follow up option not visible initially');
	});

	test('it shows proper disable tooltips, when suggest resolution is disabled', async function (assert) {
		/** Already suggest resolution made in previous comment */
		this.isResolutionGiven = true;

		/** Spy on the onSuggestResolutionSelect callback */
		this.onSuggestResolutionSelect = this.sinon.spy();

		await renderComponent();
		await ReplyUsingAi.button.click();

		assert.ok(
			ReplyUsingAi.dropdown.options.suggestSteps.isDisabled,
			'Suggest resolution steps is disabled while already given'
		);
		assert.notOk(
			this.onSuggestResolutionSelect.called, 
			'onSuggestResolutionSelect is not called when option is disabled'
		);
		await ReplyUsingAi.dropdown.options.suggestSteps.tooltipContainer.hover();
		assert.equal(
			ReplyUsingAi.dropdown.options.suggestSteps.tooltip.text,
			this.intl.t(`${TRANSLATION_PREFIX}.options.disabled.suggest_steps_resolution_given`),
			'Suggest resolution steps disabled tooltip text is correct'
		);

		/** Ticket is resolved */
		this.isTicketResolved = true;
		await renderComponent();
		await ReplyUsingAi.button.click();

		assert.ok(
			ReplyUsingAi.dropdown.options.suggestSteps.isDisabled,
			'Suggest resolution steps is disabled when ticket is resolved'
		);

		await ReplyUsingAi.dropdown.options.suggestSteps.tooltipContainer.hover();
		assert.equal(
			ReplyUsingAi.dropdown.options.suggestSteps.tooltip.text,
			this.intl.t(`${TRANSLATION_PREFIX}.options.disabled.disabled_as_ticket_resolved`),
			'Suggest resolution steps disabled tooltip text is correct when ticket is resolved'
		);

		/** Suggest steps is loading */
		this.isTicketResolved = false;
		this.isResolutionGiven = false;
		this.isResolutionFetching = true;
		await renderComponent();
		await ReplyUsingAi.button.click();

		assert.ok(
			ReplyUsingAi.dropdown.options.suggestSteps.isDisabled,
			'Suggest resolution steps is disabled while loading'
		);
		await ReplyUsingAi.dropdown.options.suggestSteps.tooltipContainer.hover();
		assert.equal(
			ReplyUsingAi.dropdown.options.suggestSteps.tooltip.text,
			this.intl.t(`${TRANSLATION_PREFIX}.options.disabled.suggest_steps_loading`),
			'Suggest resolution steps loading tooltip text is correct'
		);

		/** Resolution unavailable */
		this.isResolutionFetching = false;
		this.isResolutionGiven = false;
		this.isResolutionUnavailable = true;
		await renderComponent();
		await ReplyUsingAi.button.click();

		assert.ok(
			ReplyUsingAi.dropdown.options.suggestSteps.isDisabled,
			'Suggest resolution steps is disabled when resolution is unavailable'
		);
		await ReplyUsingAi.dropdown.options.suggestSteps.tooltipContainer.hover();
		assert.equal(
			ReplyUsingAi.dropdown.options.suggestSteps.tooltip.text,
			this.intl.t(`${TRANSLATION_PREFIX}.options.disabled.suggest_steps_no_resolution`),
			'Suggest resolution steps unavailable tooltip text is correct'
		);
	});

	test('it shows proper disable tooltips, when follow up is not available', async function (assert) {
		/** Set up spy for the onOtherOptionSelect callback */
		this.onOtherOptionSelect = this.sinon.spy();

		/** Render the component and open the dropdown */
		await renderComponent();
		await ReplyUsingAi.button.click();

		/** Assert that "Follow up" is disabled by default and shows the correct tooltip */
		assert.ok(ReplyUsingAi.dropdown.options.followUp.isDisabled, 'Follow up option is disabled by default');
		await ReplyUsingAi.dropdown.options.followUp.tooltipContainer.hover();
		assert.equal(
			ReplyUsingAi.dropdown.options.followUp.tooltip.text,
			this.intl.t(`${TRANSLATION_PREFIX}.options.disabled.follow_up_disallowed`),
			'Follow up disabled tooltip text is correct'
		);
		assert.notOk(
			this.onOtherOptionSelect.called, 
			'onOtherOptionSelect is not called when follow up is disabled'
		);

		this.isFollowUpAllowed = true;

		/** Render the component and open the dropdown */
		await renderComponent();
		await ReplyUsingAi.button.click();

		/** Assert that "Follow up" is enabled and does not show a tooltip */
		assert.notOk(ReplyUsingAi.dropdown.options.followUp.isDisabled, 'Follow up option is enabled when allowed');
		await ReplyUsingAi.dropdown.options.followUp.tooltipContainer.hover();
		assert.notOk(
			ReplyUsingAi.dropdown.options.followUp.tooltip.visible,
			'No tooltip is shown when follow up is enabled'
		);
	});

	test('it shows proper disable tooltips, when other reasons are disabled due to ticket status', async function (assert) {
		this.isTicketResolved = true;

		/** Render the component and open the dropdown */
		await renderComponent();
		await ReplyUsingAi.button.click();

		/** Assert that "Acknowledge" option is disabled and shows the correct tooltip when ticket is resolved */
		assert.ok(
			ReplyUsingAi.dropdown.options.acknowledge.isDisabled,
			'Acknowledge option is disabled when ticket is resolved'
		);
		await ReplyUsingAi.dropdown.options.acknowledge.tooltipContainer.hover();
		assert.equal(
			ReplyUsingAi.dropdown.options.acknowledge.tooltip.text,
			this.intl.t(`${TRANSLATION_PREFIX}.options.disabled.disabled_as_ticket_resolved`),
			'Acknowledge disabled tooltip text is correct when ticket is resolved'
		);

		/** Assert that "Request info" option is disabled and shows the correct tooltip when ticket is resolved */
		assert.ok(
			ReplyUsingAi.dropdown.options.requestInfo.isDisabled,
			'Request info option is disabled when ticket is resolved'
		);
		await ReplyUsingAi.dropdown.options.requestInfo.tooltipContainer.hover();
		assert.equal(
			ReplyUsingAi.dropdown.options.requestInfo.tooltip.text,
			this.intl.t(`${TRANSLATION_PREFIX}.options.disabled.disabled_as_ticket_resolved`),
			'Request info disabled tooltip text is correct when ticket is resolved'
		);

		/** Assert that "Request confirmation" option is not disabled as that's allowed even when ticket is resolved */
		assert.notOk(
			ReplyUsingAi.dropdown.options.requestConfirmation.isDisabled,
			'Request confirmation option is not disabled when ticket is resolved'
		);
	});

	test('it triggers resolution steps callback on click of suggest option, and keeps dropdown open while fetching async', async function (assert) {
		/** Spy on the onSuggestResolutionSelect callback */
		this.onSuggestResolutionSelect = this.sinon.spy();

		/** Render the component and open the dropdown */
		await renderComponent();
		await ReplyUsingAi.button.click();
		await ReplyUsingAi.dropdown.options.suggestSteps.click();

		/** Assert dropdown remains open and callback is called */
		assert.ok(this.onSuggestResolutionSelect.called, 'Callback to trigger freddy called');
	});

	test('it triggers otherOptions callback on click of any option except suggest steps and closes dropdown normally', async function (assert) {
		/** Set up spy for the onOtherOptionSelect callback */
		this.onOtherOptionSelect = this.sinon.spy();

		/** Click acknowledge option and assert callback */
		await renderComponent();
		await ReplyUsingAi.button.click();
		await ReplyUsingAi.dropdown.options.acknowledge.click();
		assert.ok(this.onOtherOptionSelect.calledWith(REPLY_USING_AI_OPTIONS.ACKNOWLEDGE), 'Acknowledge called');

		/** Click request info option and assert callback */
		await renderComponent();
		await ReplyUsingAi.button.click();
		await ReplyUsingAi.dropdown.options.requestInfo.click();
		assert.ok(this.onOtherOptionSelect.calledWith(REPLY_USING_AI_OPTIONS.REQUEST_INFO), 'Request info called');

		/** Click request confirmation option and assert callback */
		await renderComponent();
		await ReplyUsingAi.button.click();
		await ReplyUsingAi.dropdown.options.requestConfirmation.click();
		assert.ok(
			this.onOtherOptionSelect.calledWith(REPLY_USING_AI_OPTIONS.REQUEST_CONFIRMATION),
			'Request confirmation called'
		);

		/** Click follow up option and assert callback */
		this.isFollowUpAllowed = true;
		await renderComponent();
		await ReplyUsingAi.button.click();
		await ReplyUsingAi.dropdown.options.followUp.click();
		assert.ok(this.onOtherOptionSelect.calledWith(REPLY_USING_AI_OPTIONS.FOLLOW_UP), 'Follow up called');

		/** Assert dropdown is closed after selecting any above option */
		assert.notOk(ReplyUsingAi.dropdown.isOpen, 'Dropdown is closed');
	});

	test('it shows the reply dropdown in blue bar, on event dispatched from outside ghost text (click/tab press)', async function (assert) {
		await renderComponent();

		const openEvent = new CustomEvent('setReplyUsingAiDropdownState', {
			detail: { state: 'open' }
		});
		document.dispatchEvent(openEvent);

		await settled();
		assert.ok(ReplyUsingAi.dropdown.isOpen, 'Dropdown is open');
		await triggerKeyEvent('.acknowledge', 'keydown', 'Enter');
		const closeEvent = new CustomEvent('setReplyUsingAiDropdownState', {
			detail: { state: 'close' }
		});
		document.dispatchEvent(closeEvent);

		await settled();
		assert.ok(ReplyUsingAi.button.visible, 'Dropdown is closed');
	});
});
