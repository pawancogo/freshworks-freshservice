import Component from '@glimmer/component';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import {
  DOWNVOTE_REASONS, MIN_CHAR_COUNT, OTHER_REASON
} from 'freshservice/constants/freddy-feedback/downvote-reasons';
export default class AppComponentsDownvoteReasonsComponent extends Component {
  @service intl;
  @service currentUser;

  @tracked selectedFeedbackReasons = []
  @tracked isSubmitDisabled = true;
  @tracked isReasonNotListed = false;
  @tracked reasonNotListed = { id: OTHER_REASON, reasonTitle: ''};
  @tracked downvoteReasons;
  @tracked downvoteOptions;

  constructor() {
    super(...arguments);
    this.downvoteOptions = [...DOWNVOTE_REASONS];
    const feedback = this.downvoteOptions.find(feedback => feedback.feedback_type === this.args.feedbackType);
    let reasons = feedback ? feedback.reasons : [];
    this.downvoteReasons = reasons.map(option => ({
      ...option,
      [option.id]: false
    }));
  }

  get isReasonTitleEmpty() {
    return this.isSubmitDisabled && this.isReasonNotListed;
  }

  get shouldDisableSubmit() {
    if (this.args.allowSubmitAlways) {
      // Check existing validation only when "reason not listed" is selected, otherwise never disable the submit button
      return this.isReasonNotListed ? this.isSubmitDisabled : false;
    }

    return this.isSubmitDisabled;
  }

  @action
  onReasonSelect(obj, prop, value) {
    this.downvoteReasons = this.downvoteReasons.map((reason) => {
      if(reason.id === prop) {
        set(reason, reason.id, value);
      }
      return reason;
    });
    if(prop !== 'reason_not_listed') {
      if(value) {
        const { id, reasonTitle } = obj;
        this.selectedFeedbackReasons = [...this.selectedFeedbackReasons, {id: id, reasonTitle: this.intl.t(reasonTitle)}];
      } else {
        this.selectedFeedbackReasons = this.selectedFeedbackReasons.filter((reason)=> reason.id !== obj.id);
      }
    } else {
      this.isReasonNotListed = !this.isReasonNotListed;
    }
    this.isSubmitDisabled = this.isReasonNotListed ? !this.reasonNotListed.reasonTitle.trim().length : !this.selectedFeedbackReasons.length;
  }

  @action
  onUpdateReason(fieldObject, fieldName, safeString) {
    this.reasonNotListed.reasonTitle = safeString;
    this.isSubmitDisabled = this.reasonNotListed.reasonTitle.trim().length < MIN_CHAR_COUNT;
  }

  @action
  onSubmitReason() {
    if(this.isReasonNotListed) {
      this.selectedFeedbackReasons = [...this.selectedFeedbackReasons, this.reasonNotListed];
    }
    this.args.submittedReason(this.selectedFeedbackReasons);
    this.isReasonNotListed = false;
    this.downvoteReasons = this.downvoteReasons.map((reason) => {
      set(reason, reason.id, false);
      return reason;
    });
  }

	@action
	closePopover() {
		this.args.onPopoverClose?.();
	}

}
