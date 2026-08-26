import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setProperties } from '@ember/object';
import { module, test } from 'qunit';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import page from 'freshservice/tests/pages/components/app-components/downvote-reasons';
import feedbackButtonsPage from 'freshservice/tests/pages/components/ui-components/feedback-buttons/feedback-buttons';

module(
	'Integration | Component | app-components | downvote-reasons',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
    setupSinonSandbox(hooks);

		let sinon;

		hooks.beforeEach(async function () {
			sinon = getSinonContext();
			setProperties(this, {
				submittedReason: sinon.spy(),
			});
		});

		async function renderComponent(context, feedbackType) {
			context.set('feedbackType', feedbackType);
			await render(hbs`<div class="ticket-details-page-wrapper"><AppComponents::FeedbackButtons @feedbackType={{this.feedbackType}} @popperContainer=".ticket-details-page-wrapper" /></div>`);
			// Click downvote button to trigger the popover with DownvoteReasons
			await feedbackButtonsPage.downvoteButton.click();
		}

		test('Should render the downvote popover component', async function (assert) {
			await renderComponent(this, "reply_generator_feedback");
			await page.popoverContainerWrapper.hover();
			assert.ok(page.popoverContainer.isVisible, 'Should show the dowvote popover container');
			assert.equal(page.title.text, t('fs.downvote_reasons.select_reason'), 'Should show the correct popover heading/title text');
		});

		test('Should render list of downvote reasons for reply generator feature', async function (assert) {
			await renderComponent(this, "reply_generator_feedback");
			await page.popoverContainerWrapper.hover();
			assert.equal(page.reasons.poorlyFormatted.text, t('fs.downvote_reasons.poorly_formatted'), 'Should show poorly format reason text');
			assert.equal(page.reasons.notRelevant.text, t('fs.downvote_reasons.not_relevant'), 'Should show not relevant reason text');
			assert.equal(page.reasons.notFactuallyCorrect.text, t('fs.downvote_reasons.not_factually_correct'), 'Should show not factually correct reason text');
			assert.equal(page.reasons.lacksEmpathy.text, t('fs.downvote_reasons.lacks_empathy'), 'Should show lacks empathy reason text');
			assert.equal(page.reasons.reasonNotListed.text, t('fs.downvote_reasons.others'), 'Should show others reason text');
		});

		test('Should render list of downvote reasons for ticket summary generator feature', async function (assert) {
			await renderComponent(this, "ticket_summary_generator_feedback");
			await page.popoverContainerWrapper.hover();
			assert.equal(page.reasons.tooLong.text, t('fs.downvote_reasons.too_long'), 'Should show too long reason text');
			assert.equal(page.reasons.tooShort.text, t('fs.downvote_reasons.too_short'), 'Should show too short reason text');
			assert.equal(page.reasons.notFactuallyCorrect.text, t('fs.downvote_reasons.not_factually_correct'), 'Should show not factually correct reason text');
			assert.equal(page.reasons.poorlyFormatted.text, t('fs.downvote_reasons.poorly_formatted'), 'Should show poorly format reason text');
			assert.equal(page.reasons.reasonNotListed.text, t('fs.downvote_reasons.others'), 'Should show others reason text');
		});

		test('Should render list of downvote reasons for resolution notes generator feature', async function (assert) {
			await renderComponent(this, "resolution_notes_generator_feedback");
			await page.popoverContainerWrapper.hover();
			assert.equal(page.reasons.tooLong.text, t('fs.downvote_reasons.too_long'), 'Should show too long reason text');
			assert.equal(page.reasons.tooShort.text, t('fs.downvote_reasons.too_short'), 'Should show too short reason text');
			assert.equal(page.reasons.notFactuallyCorrect.text, t('fs.downvote_reasons.not_factually_correct'), 'Should show not factually correct reason text');
			assert.equal(page.reasons.poorlyFormatted.text, t('fs.downvote_reasons.poorly_formatted'), 'Should show poorly format reason text');
			assert.equal(page.reasons.reasonNotListed.text, t('fs.downvote_reasons.others'), 'Should show others reason text');
		});

		test('Should render list of downvote reasons for writing assistant feature', async function (assert) {
			await renderComponent(this, "writing_assistant_feedback");
			await page.popoverContainerWrapper.hover();
			assert.equal(page.reasons.poorlyFormatted.text, t('fs.downvote_reasons.poorly_formatted'), 'Should show poorly format reason text');
			assert.equal(page.reasons.notRelevant.text, t('fs.downvote_reasons.not_relevant'), 'Should show not relevant reason text');
			assert.equal(page.reasons.lacksEmpathy.text, t('fs.downvote_reasons.lacks_empathy'), 'Should show lacks empathy reason text');
			assert.equal(page.reasons.reasonNotListed.text, t('fs.downvote_reasons.others'), 'Should show others reason text');
		});

		test('Submit button should be in disable state if no reason is selected', async function (assert) {
			await renderComponent(this, "reply_generator_feedback");
			await page.popoverContainerWrapper.hover();
			assert.ok(page.submitButton.isDisabled, 'Submit button should be disabled');
		});

		test('Should enable submit button on select of any reason', async function (assert) {
			await renderComponent(this, "writing_assistant_feedback");
			await page.popoverContainerWrapper.hover();
			await page.reasons.poorlyFormatted.checkBox.click();
			assert.ok(page.submitButton.isVisible, 'Should show submit button');
		});

		test('Should call the onSubmitReason callback with arguments', async function (assert) {
			const REPLY_GENERATOR = [
				{ id: 'poorly_formatted', reasonTitle: t('fs.downvote_reasons.poorly_formatted')},
				{ id: 'not_relevant', reasonTitle: t('fs.downvote_reasons.not_relevant')},
			];
			await render(hbs`<div class="ticket-details-page-wrapper"><div class="downvote-reasons-popover"><AppComponents::DownvoteReasons @feedbackType="reply_generator_feedback" @submittedReason={{this.submittedReason}} @showCloseButton={{true}} /></div></div>`);
			await page.reasons.poorlyFormatted.checkBox.click();
			await page.reasons.notRelevant.checkBox.click();
			await page.reasons.notFactuallyCorrect.checkBox.click();
			await page.reasons.notFactuallyCorrect.checkBox.click();
			await page.submitButton.click();
			assert.ok(this.submittedReason.calledOnce);
			assert.ok(this.submittedReason.calledWith(REPLY_GENERATOR), 'Should call submittedReason callback with correct arguments');
		});

		test('Should show the text-area on select of my reason is not listed', async function (assert) {
			const DUMMY_TEXT = [
				{ id: 'others', reasonTitle: 'John Doe'}
			];
			await render(hbs`<div class="ticket-details-page-wrapper"><div class="downvote-reasons-popover"><AppComponents::DownvoteReasons @feedbackType="reply_generator_feedback" @submittedReason={{this.submittedReason}} @showCloseButton={{true}} /></div></div>`);
			await page.reasons.reasonNotListed.checkBox.click();
			assert.ok(page.textAreaField.isVisible);
			await page.textAreaField.fillIn('John Doe');
			await page.submitButton.click();
			assert.ok(this.submittedReason.calledOnce);
			assert.ok(this.submittedReason.calledWith(DUMMY_TEXT), 'Should call submittedReason callback with correct arguments');
		});

		test('Should not enable submit button if the entered characters in the text area filed is less than 1', async function (assert) {
			await renderComponent(this, "reply_generator_feedback");
			await page.popoverContainerWrapper.hover();
			await page.reasons.reasonNotListed.checkBox.click();
			await page.textAreaField.fillIn('');
			assert.ok(page.submitButton.isDisabled, 'Submit button should be disabled');
			await page.textAreaField.fillIn('something');
			assert.notOk(page.submitButton.isDisabled, 'Submit button should not be disabled');
		});

    test('Should close the popover on click of cross button', async function (assert) {
      await renderComponent(this, "reply_generator_feedback");
      await page.popoverContainerWrapper.hover();
      assert.ok(page.popoverContainer.isVisible, 'Should show the dowvote popover container');
      await page.popoverCrossBtn.click();
      assert.notOk(page.popoverContainer.isVisible, 'Should hide the dowvote popover container');
    });

  }
);
