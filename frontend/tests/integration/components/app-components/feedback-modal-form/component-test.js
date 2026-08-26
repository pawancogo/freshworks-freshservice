import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { render } from '@ember/test-helpers';
import { t } from 'ember-intl/test-support';
import { create } from 'ember-cli-page-object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { FEEDBACK_FIELDS } from 'freshservice/constants/froala-editor/post-incident-report';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import FeedbackModalForm from 'freshservice/tests/pages/components/app-components/feedback-modal-form/feedback';

const feedback = create(FeedbackModalForm);
module(
	'Integration | Component | app-components | feedback-modal-form',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		let sinon;

		hooks.beforeEach(async function () {
			sinon = getSinonContext();
			this.expectedPayload = {
				feedbackMsg: 'Test message',
				feedbackSubject: 'Major Incident Management',
				feedbackMailType: 'Test type'
			};
	
			setProperties(this, {
				getFeedbackFormPayload: sinon.stub().returns(this.expectedPayload),
				toggleFeedbackModal: sinon.spy(),
				onSuccessFeedback: sinon.spy(),
				onCancelFeedback: sinon.spy(),
				feedbackFormFields: FEEDBACK_FIELDS,
				fetch: this.owner.lookup('service:fetch'),
			});
		});

		async function renderComponent() {
			await render(hbs`
<AppComponents::FeedbackModalForm
		@toggleFeedbackModal={{this.toggleFeedbackModal}}
		@formTitle={{t "fs.tickets.post_incident_report.freddy.feedback.form_title"}}
		@bannerText={{t "fs.tickets.post_incident_report.freddy.feedback.banner_title"}}
		@getFeedbackFormPayload={{this.getFeedbackFormPayload}}
		@fields={{this.feedbackFormFields}}
		@onSuccess={{this.onSuccessFeedback}}
		@onCancel={{this.onCancelFeedback}}
	/>
`);
		}

		test('it renders feedback', async function (assert) {
			await renderComponent();
			assert.ok(feedback.modal.isVisible, 'Feedback modal is visible');
		});

		test('it renders the modal with the banner, title and fields', async function (assert) {
			await renderComponent();
			assert.ok(feedback.modal.banner.isVisible, 'Feedback modal is visible');
			assert.equal(
				feedback.modal.banner.text,
				t('fs.tickets.post_incident_report.freddy.feedback.banner_title'),
				'Feedback modal banner text is correct'
			);
			assert.equal(
				feedback.modal.title.text,
				t('fs.tickets.post_incident_report.freddy.feedback.form_title'),
				'Feedback modal title is correct'
			);
			assert.ok(
				feedback.modal.form.properties.options.isVisible,
				'Checkbox group field is visible'
			);
			assert.ok(
				feedback.modal.form.comments.inputField.isVisible,
				'Textarea field is visible'
			);
		});

		test('it handles feedback form cancel action', async function (assert) {
			await renderComponent();
			await feedback.modal.footer.cancelBtn.click();
			assert.ok(this.toggleFeedbackModal.calledOnce, 'toggleFeedbackModal should be called once on cancel');
			assert.ok(this.onCancelFeedback.calledOnce, 'onCancelFeedback should be called once on cancel');
		});
		
		test('it handles feedback form submit action', async function (assert) {
			await renderComponent();
			await feedback.modal.form.properties.options.list.objectAt(2).checkbox.click();
			this.fetch.request = sinon.stub().resolves({});
			await feedback.modal.footer.submitBtn.click();
			// Assert
			assert.ok(this.getFeedbackFormPayload.calledOnce, 'getFeedbackFormPayload should be called once on submit');
			assert.ok(this.toggleFeedbackModal.calledOnce, 'toggleFeedbackModal should be called once on submit');
			assert.deepEqual(this.getFeedbackFormPayload.returnValues[0], this.expectedPayload, 'getFeedbackFormPayload should return the correct payload');
			assert.ok(this.onSuccessFeedback.calledOnce, 'onSuccessFeedback should be called once on submit');
		});

		test('should throw internal server error', async function (assert) {
			let dangerFlashSpy = spyFlashMessage('danger');
			await renderComponent();
			await feedback.modal.form.properties.options.list.objectAt(2).checkbox.click();
			this.fetch.request = sinon.stub().rejects();
			await feedback.modal.footer.submitBtn.click();
			// Assert
			assert.ok(
				await dangerFlashSpy.calledWithExactly(
					this.intl.t('fs.errors.something_went_wrong')
				),
				'Throw internal server error'
			);
		});
	}
);
