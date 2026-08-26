import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import page from 'freshservice/tests/pages/components/app-components/feedback-popover';

module('Integration | Component | app-components | feedback-popover', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	let sinon;
	let freddyFeedbackService;

	hooks.beforeEach(function () {
		sinon = getSinonContext();
		freddyFeedbackService = this.owner.lookup('service:freddy/freddy-feedback');

		// Mock fetchFeedback to return no existing feedback
		freddyFeedbackService.fetchFeedback = sinon.stub().resolves([]);

		// Mock submitFeedback to simulate success by calling the onSuccess callback
		freddyFeedbackService.submitFeedback = sinon.stub().callsFake(async ({ onSuccess }) => {
			// Simulate successful API response by calling onSuccess callback
			if (onSuccess) {
				onSuccess();
			}
		});

		// Mock processDownvoteReasons method
		freddyFeedbackService.processDownvoteReasons = sinon.stub().returns({
			reasons: [],
			comment: null
		});
	});

	async function renderComponent() {
		await render(hbs`
			<div class="feedback-popover-test-container">
				<AppComponents::FeedbackPopover 
					@featureType={{1}}
					@contextId='123'
					@parentContextId='456'
					@description='Test feedback description'
				/>
			</div>
		`);

		// Trigger hover to show the popover
		await page.popoverContainer.hover();

		// Wait for popover to render
		await new Promise((resolve) => setTimeout(resolve, 100));
		await settled();
	}

	test('should submit upvote feedback and show thank you banner', async function (assert) {
		assert.expect(2);

		await renderComponent();

		// Assert the upvote button is present
		assert.ok(page.upvoteButton.isVisible, 'Upvote button is rendered');

		// Click the upvote button
		await page.upvoteButton.click();

		// Wait for async submitFeedback task to complete
		await settled();

		// Assert thank you banner is shown after successful submission
		assert.ok(page.thankYouBanner.isVisible, 'Thank you banner is shown after upvote');
	});

	test('should submit downvote feedback with reasons and show thank you banner', async function (assert) {
		assert.expect(3);

		await renderComponent();

		// Assert the downvote button is present
		assert.ok(page.downvoteButton.isVisible, 'Downvote button is rendered');

		// Click the downvote button
		await page.downvoteButton.click();
		await settled();

		// Assert downvote reasons container is shown
		assert.ok(page.downvoteReasonsContainer.isVisible, 'Downvote reasons container is shown');

		// Simulate submitting downvote reasons by clicking a reason and submit button
		await page.downvoteReasons.partlyAccurate.checkBox.click();
		await page.submitButton.click();

		// Wait for async submitFeedback task to complete
		await settled();

		// Assert thank you banner is shown after successful submission
		assert.ok(page.thankYouBanner.isVisible, 'Thank you banner is shown after downvote');
	});

	test('should not show feedback buttons when feedback already submitted', async function (assert) {
		assert.expect(2);

		// Mock fetchFeedback to return existing feedback (simulating already submitted)
		freddyFeedbackService.fetchFeedback.resolves([{ sentiment: 'positive' }]);

		await renderComponent();

		// Assert feedback buttons are not shown when feedback already exists
		assert.notOk(page.upvoteButton.isVisible, 'Upvote button is not rendered when feedback already submitted');
		assert.notOk(page.downvoteButton.isVisible, 'Downvote button is not rendered when feedback already submitted');
	});

	test('should submit downvote feedback without selecting reasons', async function (assert) {
		assert.expect(3);

		await renderComponent();

		// Click the downvote button to show reasons
		await page.downvoteButton.click();
		await settled();

		// Assert downvote reasons container is shown
		assert.ok(page.downvoteReasonsContainer.isVisible, 'Downvote reasons container is shown');

		assert.notOk(page.submitButton.isDisabled, 'Submit button is enabled without selecting reasons');

		// Click submit without selecting any reasons
		await page.submitButton.click();
		await settled();

		// Assert submitFeedback was called with empty reasons
		assert.ok(freddyFeedbackService.submitFeedback.calledOnce, 'submitFeedback was called without selecting reasons');
	});

	test('should reset vote state when clicking outside during downvote reason selection', async function (assert) {
		assert.expect(4);

		await renderComponent();

		// Click the downvote button to show reasons
		await page.downvoteButton.click();
		await settled();

		assert.ok(page.downvoteReasonsContainer.isVisible, 'Downvote reasons container is shown after clicking downvote');

		// Click outside the popover to trigger handleOutsideClick
		await page.popoverContainer.click();
		await settled();

		assert.equal(page.popover.hidden, 'true', 'Popover is hidden after clicking outside');

		// Hover again to reopen popover
		await page.popoverContainer.hover();
		await new Promise((resolve) => setTimeout(resolve, 100));
		await settled();

		// Assert popover is back to initial state (popover visible, no downvote reasons)
		assert.equal(page.popover.hidden, 'false', 'Popover is visible when reopened');
		assert.notOk(page.downvoteReasonsContainer.isVisible, 'Downvote reasons are not shown - state has been reset');
	});

	test('should close popover on mouse leave', async function (assert) {
		assert.expect(2);

		await renderComponent();

		// Assert popover is initially open
		assert.equal(page.popover.hidden, 'false', 'Popover is visible initially');

		// Trigger mouse leave
		await page.popoverContent.mouseLeave();
		await settled();

		// Assert popover is closed
		assert.equal(page.popover.hidden, 'true', 'Popover is hidden after mouse leave');
	});
});
