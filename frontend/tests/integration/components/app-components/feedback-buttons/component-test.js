import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { module, test } from 'qunit';
import page from 'freshservice/tests/pages/components/ui-components/feedback-buttons/feedback-buttons';
import downvotePopover from 'freshservice/tests/pages/components/app-components/downvote-reasons';

module(
	'Integration | Component | app-components | feedback-buttons',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);

		test('Should render the feedback buttons', async function (assert) {
			assert.expect(2);
			await render(hbs`<AppComponents::FeedbackButtons @feedbackType="similar-tickets-suggestions" @popperContainer=".fs-feedback-buttons" />`);

			assert.ok(page.upvoteButton.isVisible, 'Should render Upvote button');
			assert.ok(page.downvoteButton.isVisible, 'Should render Downvote button');
		});

		test('Should render up/downvote tooltips in default state', async function (assert) {
			assert.expect(4);

			const SIMILAR = t('fs.feedback_buttons.tooltips.similar');
			const NOT_SIMILAR = t('fs.feedback_buttons.tooltips.not_similar');

			await render(hbs`<AppComponents::FeedbackButtons @feedbackType="similar-tickets-suggestions" @popperContainer=".fs-feedback-buttons" />`);

			/** Upvote tooltip */
			await page.upvoteButton.hover();
			const upvoteTooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
			assert.ok(upvoteTooltipElement, 'Shows upvote tooltip');
			assert.equal(
				upvoteTooltipElement.textContent.trim(),
				SIMILAR,
				'Shows correct upvote tooltip text'
			);

			// Clear existing tooltips before checking downvote tooltip
			const existingTooltips = document.querySelectorAll('[data-tippy-root]');
			existingTooltips.forEach(tooltip => tooltip.remove());

			/** Downvote tooltip */
			await page.downvoteButton.hover();
			const downvoteTooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
			assert.ok(downvoteTooltipElement, 'Shows downvote tooltip');
			assert.strictEqual(
				downvoteTooltipElement.textContent.trim(),
				NOT_SIMILAR,
				'Shows correct downvote tooltip text in default state'
			);
		});

		test('Should render up/downvote tooltips in upvoted state', async function (assert) {
			assert.expect(3);

			const UPVOTED = t('fs.feedback_buttons.tooltips.similar_selected');

			/** Upvote tooltip */
			await render(hbs`<AppComponents::FeedbackButtons @feedbackType="similar-tickets-suggestions" @popperContainer=".fs-feedback-buttons" />`);
			await page.upvoteButton.click();
			await page.upvoteButton.hover();
			const upvoteTooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
			assert.ok(upvoteTooltipElement, 'Shows upvote tooltip');
			assert.equal(
				upvoteTooltipElement.textContent.trim(),
				UPVOTED,
				'Shows correct upvote tooltip text'
			);

			// Clear existing tooltips before checking if downvote tooltip is hidden
			const existingTooltips = document.querySelectorAll('[data-tippy-root]');
			existingTooltips.forEach(tooltip => tooltip.remove());

			/** Downvote tooltip */
			await render(hbs`<AppComponents::FeedbackButtons @feedbackType="similar-tickets-suggestions" @popperContainer=".fs-feedback-buttons" />`);
			await page.upvoteButton.click();
			await page.downvoteButton.hover();
			const downvoteTooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
			assert.notOk(downvoteTooltipElement, 'Hides downvote tooltip');
		});

		test('Should render up/downvote tooltips in downvoted state', async function (assert) {
			assert.expect(3);

			const DOWNVOTED = t(
				'fs.feedback_buttons.tooltips.feedback_thanks_message'
			);

			/** Upvote tooltip */
			await render(hbs`<AppComponents::FeedbackButtons @feedbackType="similar-tickets-suggestions" @popperContainer=".fs-feedback-buttons" />`);
			await page.downvoteButton.click();
			await page.upvoteButton.hover();
			const upvoteTooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
			assert.notOk(upvoteTooltipElement, 'Hides upvote tooltip');

			// Clear existing tooltips before checking downvote tooltip
			const existingTooltips = document.querySelectorAll('[data-tippy-root]');
			existingTooltips.forEach(tooltip => tooltip.remove());

			/** Downvote tooltip */
			await render(hbs`<AppComponents::FeedbackButtons @feedbackType="similar-tickets-suggestions" @popperContainer=".fs-feedback-buttons" />`);
			await page.downvoteButton.click();
			await page.downvoteButton.hover();
			const downvoteTooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
			assert.ok(downvoteTooltipElement, 'Shows downvote tooltip');
			assert.equal(
				downvoteTooltipElement.textContent.trim(),
				DOWNVOTED,
				'Shows correct downvote tooltip text'
			);
		});

		test('Should not change status through click, once upvoted', async function (assert) {
			assert.expect(1);

			await render(hbs`<AppComponents::FeedbackButtons @feedbackType="similar-tickets-suggestions" @popperContainer=".fs-feedback-buttons" />`);
			await page.upvoteButton.click();
			await page.downvoteButton.click();

			assert.ok(page.status.upvoted, 'Does not re-downote');
		});

		test('Should not change status through click, once downvoted', async function (assert) {
			assert.expect(1);

			await render(hbs`<AppComponents::FeedbackButtons @feedbackType="similar-tickets-suggestions" @popperContainer=".fs-feedback-buttons" />`);
			await page.downvoteButton.click();
			await page.upvoteButton.click();

			assert.ok(page.status.downvoted, 'Does not re-upvote');
		});

		test('Should be initially upvoted if service.feedbacks has a matching entry', async function (assert) {
			assert.expect(1);

			this.SIMILAR_TICKET_ID = '1';
			this.PARENT_TICKET_ID = '2';

			const service = this.owner.lookup('service:freddy/freddy-feedback');
			service.feedbacks = [
				{
					entityId: this.SIMILAR_TICKET_ID,
					parentEntityId: this.PARENT_TICKET_ID,
					sentiment: 'positive'
				}
			];

			await render(
				hbs`<AppComponents::FeedbackButtons @feedbackType="similar-tickets-suggestions" @popperContainer=".fs-feedback-buttons" @entityId={{SIMILAR_TICKET_ID}} @parentEntityId={{PARENT_TICKET_ID}} />`
			);

			assert.ok(page.status.upvoted, 'Button is upvoted initially');
		});

		test('Should be initially downvoted if service.feedbacks has a matching entry', async function (assert) {
			assert.expect(1);

			this.SIMILAR_TICKET_ID = '1';
			this.PARENT_TICKET_ID = '2';

			const service = this.owner.lookup('service:freddy/freddy-feedback');
			service.feedbacks = [
				{
					entityId: this.SIMILAR_TICKET_ID,
					parentEntityId: this.PARENT_TICKET_ID,
					sentiment: 'negative'
				}
			];

			await render(
				hbs`<AppComponents::FeedbackButtons @feedbackType="similar-tickets-suggestions" @popperContainer=".fs-feedback-buttons" @entityId={{SIMILAR_TICKET_ID}} @parentEntityId={{PARENT_TICKET_ID}} />`
			);

			assert.ok(page.status.downvoted, 'Button is downvoted initially');
		});

		test('Should show downvote popover if the feedback type is not STS', async function (assert) {
			assert.expect(2);

			await render(
				hbs`<AppComponents::FeedbackButtons @feedbackType="reply_generator" @popperContainer=".fs-feedback-buttons"/>`
			);
			await page.downvoteButton.click();
			await downvotePopover.popoverContainerWrapper.hover();
			assert.ok(downvotePopover.popoverContainer.isVisible, 'Should show the dowvote popover container');
			assert.equal(downvotePopover.title.text, t('fs.downvote_reasons.select_reason'), 'Should show the correct popover heading/title text');
		});

		test('Should show upvote tooltip if the feedback type is not STS', async function (assert) {
			assert.expect(2);
			const HELPFUL_RESPONSE = t('fs.feedback_buttons.tooltips.helpful_response');

			await render(
				hbs`<AppComponents::FeedbackButtons @feedbackType="reply_generator" @thumbsUpTooltipText = 'fs.feedback_buttons.tooltips.helpful_response' @popperContainer=".fs-feedback-buttons"/>`
			);
			await page.upvoteButton.hover();
			const upvoteTooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
			assert.ok(upvoteTooltipElement, 'Shows upvote tooltip');
			assert.equal(
				upvoteTooltipElement.textContent.trim(),
				HELPFUL_RESPONSE,
				'Shows correct upvote tooltip text'
			);
		});

		test('Should show downvote tooltip if the feedback type is not STS', async function (assert) {
			assert.expect(2);
			const UN_HELPFUL_RESPONSE = t('fs.feedback_buttons.tooltips.unhelpful_response');

			await render(
				hbs`<AppComponents::FeedbackButtons @feedbackType="reply_generator" @thumbsDownTooltipText = 'fs.feedback_buttons.tooltips.unhelpful_response' @popperContainer=".fs-feedback-buttons"/>`
			);
			await page.downvoteButton.hover();
			const downvoteTooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
			assert.ok(downvoteTooltipElement, 'Shows downvote tooltip');
			assert.strictEqual(
				downvoteTooltipElement.textContent.trim(),
				UN_HELPFUL_RESPONSE,
				'Shows correct downvote tooltip text'
			);
		});
	}
);
