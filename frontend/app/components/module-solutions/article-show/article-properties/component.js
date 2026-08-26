import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { ARTICLE_TYPES, STATUS_TYPES, STATUS_BADGE_CLASSES, ARTICLE_STATUS_IDS } from 'freshservice/constants/solutions/article';

const APPROVAL_PROCESS = {
	0: 'awaiting_approval',
	2: 'edits_required',
	1: 'approved'
};

export default class ArticleProperties extends Component {
	@service solutions;
	@service currentAccount;
	@service store;

	@tracked showRenewReviewModal = false;

	get model() {
		return this.args.model;
	}

	get parentArticle() {
		return this.args.parentArticle;
	}

	get hasSecondaryLanguages() {
		return Boolean(this.solutions.supportedLanguages?.length);
	}

	get articleType() {
		return ARTICLE_TYPES[this.model.articleType];
	}

	get hasArticleLifecycleFeature() {
		return this.currentAccount.hasTempFeature('mee_article_lifecycle');
	}

	get showBadge() {
		return this.approvalStatus && this.args.hasApprovalConfig && !this.hasArticleLifecycleFeature;
	}

	get showArticleApproversSection() {
		return this.currentAccount.hasFeature('solution_approvals') && this.args.hasApprovalConfig && this.showApprovals;
	}

	get showVersionDetails() {
		return this.solutions.hasEditPrivilege;
	}

	get isVersionHistoryAvailable() {
		return this.model.version && this.model.version.id;
	}

	get showArticleLanguagesSection() {
		return this.hasSecondaryLanguages && this.solutions.hasMultiLingual;
	}

	get versionQueryParams() {
		return { version_id: this.model.version.id};
	}

	get articleStatus() {
		return STATUS_TYPES[this.model.status];
	}

	get approvalStatus() {
		if (this.model.approvalStatus === null || this.model.status === ARTICLE_STATUS_IDS.PUBLISHED) {
			return false;
		}

		return APPROVAL_PROCESS[this.model.approvalStatus];
	}

	get showApprovals() {
		// article is in approval process
		const inApproval = this.model.approvalStatus !== null;
		// article has approvals
		const hasApprovals = this.model.approvals.length;
		// article is in draft status
		const notPublishedArticle = this.model.status != ARTICLE_STATUS_IDS.PUBLISHED;
		// show approvals properties when
		return inApproval && hasApprovals && notPublishedArticle;
	}

	get statusBadgeClass() {
		return STATUS_BADGE_CLASSES[this.model.status] ?? 'ember-badge-light';
	}

	get isPublished() {
		return this.model.status === ARTICLE_STATUS_IDS.PUBLISHED;
	}

	get canShowArticleWorkspace() {
		return this.currentAccount.isMultiWorkspaceMode && this.model.folder.get('defaultFolder');
	}

	get showArticleReviewExpiredBanner() {
		return this.args.showExpiredReviewBanner && Boolean(this.model.expired);
	}
}

