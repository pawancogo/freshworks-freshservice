import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, fillIn, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { run } from '@ember/runloop';
import sinon from 'sinon';
import { Response } from 'miragejs';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import FEEDBACK_WIDGET from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/feedback-widget';

const TRANSLATIONS = {
	fs: {
		common: {
			send_feedback: 'Send Feedback',
			cancel: 'Cancel',
			submit: 'Submit',
		},
		oncall_schedule: {
			feedback_form: {
				title: 'Share your thoughts on OnCall Management',
				subject: 'Tell us about your experience...',
			},
		},
		errors: {
			something_went_wrong: 'Something went wrong. Please try again.',
		},
	},
};

async function renderComponent() {
	await render(hbs`
		<Admin::Itom::OncallSchedules::FeedbackWidget
			@right={{this.right}}
			@top={{this.top}}
			@msgMaxLength={{this.msgMaxLength}}
		/>
	`);
}

module(
	'Integration | Component | admin/itom/oncall-schedules/feedback-widget',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks, TRANSLATIONS);

		test('it should render the button and hide the widget panel by default', async function (assert) {
			await renderComponent();

			assert.true(FEEDBACK_WIDGET.feedbackButton.isVisible, 'Send Feedback button is visible');
			assert.false(FEEDBACK_WIDGET.widget.isVisible, 'Widget panel is hidden on initial render');
		});

		test('it should open the widget panel with correct content on button click and close it on cancel', async function (assert) {
			await renderComponent();

			await FEEDBACK_WIDGET.feedbackButton.click();

			assert.true(FEEDBACK_WIDGET.widget.isVisible, 'Widget panel is visible after clicking the button');
			assert.strictEqual(
				FEEDBACK_WIDGET.widget.header,
				TRANSLATIONS.fs.oncall_schedule.feedback_form.title,
				'Custom header description is passed to the inner widget'
			);

			await FEEDBACK_WIDGET.widget.cancel();

			assert.false(FEEDBACK_WIDGET.widget.isVisible, 'Widget panel is hidden after clicking cancel');
		});

		test('it should apply default positioning args (right=360, top=60) when not provided', async function (assert) {
			await render(hbs`<Admin::Itom::OncallSchedules::FeedbackWidget />`);

			await FEEDBACK_WIDGET.feedbackButton.click();

			const widgetStyle = document.querySelector('.feedback-widget-wrap').getAttribute('style');
			assert.ok(widgetStyle.includes('right: 360px'), 'Default right value of 360 is applied');
			assert.ok(widgetStyle.includes('top: 60px'), 'Default top value of 60 is applied');
		});

		test('custom right and top args override the defaults', async function (assert) {
			this.set('right', '500');
			this.set('top', '100');
			await renderComponent();

			await FEEDBACK_WIDGET.feedbackButton.click();

			const widgetStyle = document.querySelector('.feedback-widget-wrap').getAttribute('style');
			assert.ok(widgetStyle.includes('right: 500px'), 'Custom right value is applied');
			assert.ok(widgetStyle.includes('top: 100px'), 'Custom top value is applied');
		});

		test('msgMaxLength defaults to 2000 and shows character counter', async function (assert) {
			await render(hbs`<Admin::Itom::OncallSchedules::FeedbackWidget />`);

			await FEEDBACK_WIDGET.feedbackButton.click();

			assert.true(
				FEEDBACK_WIDGET.widget.isCharacterCounterVisible,
				'Character counter is visible with the default msgMaxLength'
			);
			assert.ok(
				FEEDBACK_WIDGET.widget.characterCounter.includes('2000'),
				'Default msgMaxLength of 2000 is reflected in character counter'
			);
		});

		test('custom msgMaxLength is passed to the inner widget', async function (assert) {
			this.set('msgMaxLength', '500');
			await renderComponent();

			await FEEDBACK_WIDGET.feedbackButton.click();

			assert.ok(
				FEEDBACK_WIDGET.widget.characterCounter.includes('500'),
				'Custom msgMaxLength of 500 is reflected in the character counter'
			);
		});

		test('after successful submission the widget auto-closes once the timer fires', async function (assert) {
			await renderComponent();
			await FEEDBACK_WIDGET.feedbackButton.click();
			await fillIn('textarea', 'Great product!');
			await FEEDBACK_WIDGET.widget.submit();
			await settled();

			assert.false(
				FEEDBACK_WIDGET.widget.isVisible,
				'Widget is hidden after the auto-close callback fires'
			);
		});

		test('a failed submission should show a flash danger message and keep the widget open', async function (assert) {
			this.server.post('/feedback', () => new Response(500, {}, {}));
			const dangerSpy = spyFlashMessage('danger');

			await renderComponent();
			await FEEDBACK_WIDGET.feedbackButton.click();
			await fillIn('textarea', 'Great product!');
			await FEEDBACK_WIDGET.widget.submit();
			await settled();

			assert.true(dangerSpy.calledOnce, 'A flash danger message is shown');
			assert.true(
				dangerSpy.calledWith(TRANSLATIONS.fs.errors.something_went_wrong),
				'The flash message contains the expected error text'
			);
			assert.true(FEEDBACK_WIDGET.widget.isVisible, 'Widget remains open after a failed submission');
			assert.false(FEEDBACK_WIDGET.widget.isSuccessStateVisible, 'Success state is not shown');
		});

		test('submitFeedback posts to /feedback with the correct payload', async function (assert) {
			sinon.stub(run, 'later').callsFake(() => {});
			let capturedBody;
			this.server.post('/feedback', (schema, request) => {
				capturedBody = JSON.parse(request.requestBody);
				return new Response(204, {}, {});
			});

			await renderComponent();
			await FEEDBACK_WIDGET.feedbackButton.click();
			await fillIn('textarea', 'Great product!');
			await FEEDBACK_WIDGET.widget.submit();
			await settled();

			assert.strictEqual(
				capturedBody.feedback_msg,
				'Great product!',
				'Feedback message is included in the request body'
			);
			assert.strictEqual(
				capturedBody.feedback_subject,
				'[OnCall Management]: ',
				'Feedback subject constant is included in the request body'
			);
			assert.strictEqual(
				capturedBody.feedback_mail_type,
				'OnCall Management Feedback',
				'Feedback mail type constant is included in the request body'
			);
		});
	}
);
