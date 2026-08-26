import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { isEmpty } from '@ember/utils';
import { A } from '@ember/array';
export default class SecondaryEmailsComponent extends Component {
    @tracked emails = isEmpty(this.args.model[this.args.propertyName]) ? [{ mailId: '', isNew: true }] : this.args.model[this.args.propertyName].map(email => { return { mailId: email, isNew: false }});

    @action
    addEmail() {
        const {update, model, propertyName} = this.args;
        this.emails = [...this.emails, { mailId: '', isNew: true }];
        update(model, propertyName, A(this.emails).map(email => email.mailId));
    }

    @action
    removeEmail(index) {
        if (this.emails.length > 1) {
            this.emails = this.emails.filter((_, i) => i !== index);
        } else {
            this.emails = [{ mailId: '', isNew: true }];
        }
        const { update, model, propertyName } = this.args;
        update(model, propertyName, A(this.emails).map(email => email.mailId));
    }

    @action
    updateEmail(index, event) {
        const {update, model, propertyName} = this.args;
        this.emails[index].mailId = event.target.value;
        update(model, propertyName, A(this.emails).map(email => email.mailId));
    }
}