import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';

export default class FeedbackWidget extends Component {
    @tracked feedbackMsg = null;
    @tracked disabledSubmitBtn = true;
    @tracked messageLength = 0;

    @service intl;

    constructor() {
        super(...arguments);
        this.msgMinLength = this.args.msgMinLength || 1;
        this.msgMaxLength = this.args.msgMaxLength || null;
        this.feedbackMsg = {
            message: ''
        };
    }

    get feedbackCustomStyle() {
        let {top, left, right, bottom} = this.args;
        let style = '';
        if(top) style+= `top: ${top}px;`;
        if(left) style+= `left: ${left}px;`;
        if(bottom) style+= `bottom: ${bottom}px;`;
        if(right) style+= `right: ${right}px;`;
        return style;
    }

    get textPlaceholder() {
        return this.args.textareaPlaceholder || this.intl.t('fs.applications.feedback_form.placeholder');
    }

    get shouldShowCharacterCounter() {
        return this.args.showCharacterCounter && this.msgMaxLength;
    }

    @action
    updateFeedback(object, property, value) {
        set(object, property, value);
        this.messageLength = this.feedbackMsg.message?.length || 0;
        this.disabledSubmitBtn = this.feedbackMsg.message?.length < this.msgMinLength;
    }

}