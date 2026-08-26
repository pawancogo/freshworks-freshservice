import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { later } from '@ember/runloop';
import { reads } from 'macro-decorators';
import {
	STATUS_PAGE_CONFIG_CARDS
} from 'freshservice/constants/admin/status-page/common';
import { buildStatusPageBreadcrumbs } from 'freshservice/utils/modules/status-page/common';


const FEEDBACK_SUBJECT = '[Status Page]: ';
const FEEDBACK_MAIL_TYPE = 'Status Page Feedback';
export default class AdminStatusPageComponent extends Component {
	cardDetails;

	@reads('args.model') model;

	@tracked showFeedbackWidget = false;
	@tracked feedbackSubmitted = false;

	@service fetch;
	@service flashMessages;
	@service intl;
	@service currentAccount;
	@service router;
	@reads('router.currentRoute.name') currentRouteName;

	get breadcrumbs() {
		// Use INDEX breadcrumb config for the main status page view
		return buildStatusPageBreadcrumbs('INDEX', this.currentRouteName, this.intl, {
			workspaceId: this.currentAccount.currentWorkspaceId,
			statusPageId: this.model?.id
		});
	}

	get headerInfo() {
		return {
			title: this.intl.t('fs.status_page.details_page.manage_status_page'),
			description: this.intl.t('fs.status_page.details_page.manage_status_page_description')
		};
	}

	@task(function* (feedbackMsg) {
		const options = {
				method: 'POST',
				body: {
					feedback_msg: feedbackMsg,
					feedback_subject: FEEDBACK_SUBJECT,
					feedback_mail_type: FEEDBACK_MAIL_TYPE
				}
		};
		const url = '/feedback', isPublicUrl = true;

		try {
			yield this.fetch.request(url, options, isPublicUrl);
			this.feedbackSubmitted  = true;
			later(() => {
				this.feedbackSubmitted  = false;
				this.showFeedbackWidget = false
			}, 2000);
		}
		catch {
			const errorMsg = this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(errorMsg);
		}
	}).drop()
	submitFeedback;

	constructor() {
		super(...arguments);
		this.cardDetails = STATUS_PAGE_CONFIG_CARDS
			.reduce((cards, card) => {
				let pageurl = card.pageurl.replace(':workspaceId', this.currentAccount.currentWorkspaceId);
				pageurl = pageurl.replace(':statusPageId', this.model?.id);
				// TODO: ITOM: Remove this once the itom_sp_asm feature flag is removed.
				if (pageurl.includes('subscribers') && !this.currentAccount.hasTempFeature('itom_sp_asm')) {
					pageurl = 'admin.status-pages.show.subscribers';
					card.isReactPage = false;
				}

				if (!card.ermFlag || this.currentAccount.hasTempFeature(card.ermFlag)) {
					cards.push({ ...card, pageurl });
				}
				return cards;
			}, []);
	}

	@action
	toggleFeedback(isOpen) {
		this.showFeedbackWidget = isOpen;
	}
}
