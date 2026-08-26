import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { SUBSCRIBERS_MODULE_CONFIG } from 'freshservice/constants/admin/status-page/subscriber';
import { reads } from 'macro-decorators';
import { run } from '@ember/runloop';
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import { getCurrentStatusPage } from 'freshservice/utils/modules/status-page/common';
export default class StatusPageSubscribersListTableChannelsCell extends Component {
	@service intl;
	@service flashMessages;
	@service store;
	@service fetch;
	@service router;
	
	@reads('router.currentRoute.name') currentRouteName;

	@tracked showDeleteConfirmModal = false;
    @tracked mailSent = false;

	@reads('args.model') model;

    statusPage = null

    constructor() {
        super(...arguments);
         this.statusPage = getCurrentStatusPage(this.store, this.router);
    }

	get statusObj() {
		if (this.args.value) {
			return {
				showSendVerificationMailBtn: false,
				statusKey: this.intl.t('fs.status_page.subscribers.active'),
				statusBadge: "ember-badge-success"
			}
		}
		else {
			return {
				showSendVerificationMailBtn: true,
				statusKey: this.intl.t('fs.status_page.subscribers.unverified'),
				statusBadge: "ember-badge-error"
			}
		}
	}
	get editSubscriberRoute() {
		return STATUS_PAGES_ROUTES.SUBSCRIBERS_EDIT;
	}

	@action
	onSendMail(subscriber) {
        this.fetch.request(
            `status/pages/${this.statusPage.id}/subscribers/${subscriber.id}/resend-verification`,
            {
                method: 'PUT',
            }
        )
        .then(() => {
            this.flashMessages.success(
                this.intl.t(
                    'fs.status_page.subscribers.verification_email.mail_sent'
                )
            );
            this.mailSent = true;
            run.later(() => {
                this.mailSent = false;
            }, 60000);
        }).catch(()=>{
            this.flashMessages.danger(
                this.intl.t(
                    'fs.status_page.subscribers.verification_email.failed_to_send_mail'
                )
            );
        })
	}
	@action
	async onDeleteForever(subscriber) {
		this.showDeleteConfirmModal = false;
		const statusPage = getCurrentStatusPage(this.store, this.router);
		const statusPageId = statusPage?.id;
		if (statusPageId) {
			subscriber.destroyRecord({
				adapterOptions: {
					statusPageId: statusPageId
				}
			}).then(() => {
				SUBSCRIBERS_MODULE_CONFIG.refreshList();
				this.flashMessages.success(this.intl.t('fs.status_page.subscribers.delete.subscribers_deleted_successfully', { count: 1 }));
				subscriber.unloadRecord();
			})
				.catch(() => {
					this.flashMessages.danger(this.intl.t('fs.status_page.subscribers.delete.couldnot_delete_subscriber'));
				});
		}
	}
}