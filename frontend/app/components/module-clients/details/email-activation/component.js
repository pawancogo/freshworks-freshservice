import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { handleFormFailure } from 'freshservice/utils/clients/common';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';

export default class EmailActivationComponent extends Component {
    @service intl;
    @service flashMessages;
    @service currentAccount;
    @service store;
    @service router;
    @service('clients') clientsService;
    @service fetch;
    @reads('router.currentRoute.params.client_id') clientId;
    @tracked emailCurrentStatus = this.emailActivationStages.notsent;
    
    get contact() {
        return this.args.row || this.args.contact;
    }

    get canShowSendActivation() {
        const client = this.store.peekRecord('workspace', this.clientId);
        return !this.contact.hasLoggedIn && this.contact.primaryEmail && this.contact.active && !this.contact.blocked && this.clientsService.canManageContacts && CLIENT_STATES[client?.state] === 'active';
    }

    emailActivationStages = {
        sent: {
            icon: 'dew-tick',
            message: this.intl.t('fs.clients.email.activation_email_sent'),
            disabled: true,
        },
        pending: {
            icon: 'dew-mail-box',
            message: this.intl.t('fs.clients.email.please_wait'),
            disabled: true,
        },
        notsent: {
            icon: 'dew-mail-box',
            message: this.args.sendEmailLabel || this.intl.t('fs.clients.email.send_activation_email'),
            disabled: false
        }
    };

    @task(function* () {
        try {
            this.emailCurrentStatus = this.emailActivationStages.pending;
            yield fetch(`/activations/${this.contact.id}/send_invite`, {
                method: 'PUT',
                headers: {
                    'Accept': 'text/javascript',
                    'Content-Type': 'application/json',
                    'X-CSRF-Token': this.currentAccount.getCsrfToken()
                },
                body: null
            }).then(response => {
                if (!response.ok) {
                    throw new Error(`HTTP error! Status: ${response.status}`);
                }
                this.emailCurrentStatus = this.emailActivationStages.sent;
                return response.text(); // Since Rails will return JS, handle it as text
            });
        } catch (err) {
            this.emailCurrentStatus = this.emailActivationStages.notsent;
            handleFormFailure(this.flashMessages, this.intl, err);
        }
    })
    sendActivationEmail;

    @task(function* () {
        try {
            this.emailCurrentStatus = this.emailActivationStages.pending;
            yield this.fetch.request(`requesters/${this.contact.id}/verify_email?email=${this.args.emailId}`, {
                method: 'PUT'
            });
            this.emailCurrentStatus = this.emailActivationStages.sent;
        } catch (err) {
            this.emailCurrentStatus = this.emailActivationStages.notsent;
            if (err.code === 'email_cant_be_primary') {
                this.flashMessages.danger(err.message);
                return;
            }
            handleFormFailure(this.flashMessages, this.intl, err);
        }
    }) sendActivationEmailToEmailId;

    @action
    sendEmail() {
        this.args.emailId ? this.sendActivationEmailToEmailId.perform() : this.sendActivationEmail.perform();
    }
}
