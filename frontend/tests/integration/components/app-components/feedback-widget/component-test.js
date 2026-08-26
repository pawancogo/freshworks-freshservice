import { module, test } from 'qunit';
import { setupRenderingTest } from "ember-qunit";
import { hbs } from 'ember-cli-htmlbars';
import { setProperties, set } from '@ember/object';
import { render } from "@ember/test-helpers";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import feedbackWidget from 'freshservice/tests/pages/components/app-components/feedback-widget/feedback';

const unTranslatedKeys = {
    headerDescription: 'fs.status_page.feedback_form.header',
    title: 'fs.applications.feedback_form.title',
    successMsg: 'fs.applications.feedback_form.reply_note_two'
}

module('Integration | Component | app-components | feedback-widget', function(hooks) {
    setupRenderingTest(hooks);
    setupTranslations(hooks);
    setupSinonSandbox(hooks);

    let sinon;

    hooks.beforeEach(async function() {
      sinon = getSinonContext();
      setProperties(this, {
          submitFeedback: sinon.spy(),
          toggleFeedback: sinon.spy()
      });
    });

    test("it should render the feedback widget before feedback submission in top right position", async function(assert) {
      set(this, 'feedbackSubmitted', false);
      await render(hbs`
        <AppComponents::FeedbackWidget
          @right = "360"
          @top = "60"
          @headerDescription = {{t "fs.status_page.feedback_form.header"}}
          @textareaPlaceholder = {{t "fs.status_page.feedback_form.subject"}}
          @feedbackSubmitted = {{this.feedbackSubmitted}}
          @submitFeedbackAction = {{this.submitFeedback}}
          @feedbackWidgetCloseAction= {{fn  this.toggleFeedback false}} />
      `);

        assert.equal(feedbackWidget.titleContent, this.intl.t(unTranslatedKeys.title), "Feedback component title rendered properly");
        assert.equal(feedbackWidget.headerContent, this.intl.t(unTranslatedKeys.headerDescription), 'Feedback component header rendered properly');
        assert.equal(feedbackWidget.topPositionFeedbackWidget, 'top: 60px;right: 360px;', 'Feedback widget got placed in the given position');
    });

    test("it should render the feedback widget before feedback submission in bottom left and send feedback", async function(assert) {
      set(this, 'feedbackSubmitted', false);
      await render(hbs`
        <AppComponents::FeedbackWidget
          @bottom = "360"
          @left = "60"
          @headerDescription = {{t "fs.status_page.feedback_form.header"}}
          @textareaPlaceholder = {{t "fs.status_page.feedback_form.subject"}}
          @feedbackSubmitted = {{this.feedbackSubmitted}}
          @submitFeedbackAction = {{this.submitFeedback}}
          @feedbackWidgetCloseAction= {{fn  this.toggleFeedback false}} />
      `)

        assert.equal(feedbackWidget.disabledSubmitBtn, 'disabled', 'Submit button is disabled there there is no content in message box');

        await feedbackWidget.fillMessage('Feedback given');
        await feedbackWidget.clickSubmitBtn();

        assert.ok(this.submitFeedback.calledOnce, 'Success callback has been called once we click on save');
        assert.ok(this.submitFeedback.calledWith('Feedback given'), 'Success callback has been called with the entered text');
    });

    test("it should render the feedback widget and clicking cancel should call the close callback", async function(assert) {
      set(this, 'feedbackSubmitted', false);
      await render(hbs`
        <AppComponents::FeedbackWidget
          @bottom = "360"
          @left = "60"
          @headerDescription = {{t "fs.status_page.feedback_form.header"}}
          @textareaPlaceholder = {{t "fs.status_page.feedback_form.subject"}}
          @feedbackSubmitted = {{this.feedbackSubmitted}}
          @submitFeedbackAction = {{this.submitFeedback}}
          @feedbackWidgetCloseAction= {{fn  this.toggleFeedback false}} />
      `)

        await feedbackWidget.fillMessage('Feedback given');
        await feedbackWidget.clickCancelBtn();

        assert.ok(this.toggleFeedback.calledWith(false), 'Close callback has been called once we click on cancel');
    });

    test("it should render the feedback widget after feedback submission and clicking close should call the close callback", async function(assert) {
      set(this, 'feedbackSubmitted', true);
      await render(hbs`
        <AppComponents::FeedbackWidget
          @bottom = "360"
          @left = "60"
          @headerDescription = {{t "fs.status_page.feedback_form.header"}}
          @textareaPlaceholder = {{t "fs.status_page.feedback_form.subject"}}
          @feedbackSubmitted = {{this.feedbackSubmitted}}
          @submitFeedbackAction = {{this.submitFeedback}}
          @feedbackWidgetCloseAction= {{fn  this.toggleFeedback false}} />
      `)

        assert.equal(feedbackWidget.successMessage, this.intl.t(unTranslatedKeys.successMsg), "Success message got successfully rendered");

        await feedbackWidget.clickCloseBtn();

        assert.ok(this.toggleFeedback.calledWith(false), 'Close callback has been called once we click on cancel');
    });
});
