import Component from '@glimmer/component';
import classic from 'ember-classic-decorator';
import EmberObject, { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { getOwner } from '@ember/application';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { validator, buildValidations } from 'ember-cp-validations';
import { A as emberArray } from '@ember/array';
import { SCRIPTS } from 'freshservice/constants/injected-scripts';
import { groupOptionsByWorkspace } from 'freshservice/utils/workspace';
import { WORKSPACE_STATES } from 'freshservice/constants/workspace/common';
import { storageFor } from 'ember-local-storage';
import { ARTICLE_STATUS_IDS } from 'freshservice/constants/solutions/article';
// utils
import injectScripts from 'freshservice/utils/inject-scripts';

// POJO validator for delete folder
@classic
class rejectArticleModel extends EmberObject.extend(buildValidations({
	remark: [
		validator('presence', true),
		validator('length', {
			min: 2,
			max: 2000
		})
	]
})) {
	@tracked remark = '';
	@tracked hasErrors = false;
}


// approval status
const REJECTED = 2;
const APPROVED = 1;
const APPROVAL_TYPE = '4'; //any one can approve
const APPROVAL_STATUS = [1, 2, 5]; // 1 - Approved, 2 - Rejected, 5 - Peer Responded

@classic
class folderModel extends EmberObject {
  @tracked folderId = '';
  hasDirtyAttributes = true;
}

export default class ArticleShowComponent extends Component {
	@service fetch;
	@service intl;
	@service router;
	@service currentUser;
	@service currentAccount;
	@service flashMessages;
	@service store;
	@service solutions;

	@tracked showParent = false;
	@tracked breadcrumbs = A([]);
	@tracked queryParams = { queryParams: { page: 1 } };
	@tracked showInActiveFolderWarning = false;
	@tracked showChangeFolderModal = false;
	@tracked disablePublishButton = false;
	@tracked editsRequiredModal = false;
	@tracked rejectArticleModel = rejectArticleModel;
	@tracked folderModel = folderModel;
	@tracked showCloneConfirmationModal = false;
	@tracked showCloneLocationModal = false;
	@storageFor('solutions/preferences') preferences;

	get model() {
		return this.args.model;
	}

	get isMspAccount() {
		return this.currentAccount.msp || this.currentAccount.hasFeature('msp_plugin');
	}

	get isItsmMultiplePortalsEnabled() {
		return this.currentAccount.hasTempFeature('esm_multiple_portals_itsm') && this.currentAccount.hasFeature('multiple_portals_itsm') && !this.isMspAccount;
	}

	get disablePreviewButton() {
		return this.isItsmMultiplePortalsEnabled && !this.model.accessibleInPortal;
	}

	get previewLinkTooltip() {
		return this.intl.t(`fs.solutions.view_on_portal${this.disablePreviewButton ? '_disabled' : ''}`);
	}

	get copyUrlTooltip() {
		return this.disablePreviewButton ? 'fs.solutions.view_on_portal_disabled' : 'fs.common.copy_url';
	}

	get parentArticle() {
		return this.args.parentArticle;
	}

	get folderAutocomplete() {
		return `${this.fetch.host}solutions/folders/autocomplete?associate_workspace=true`;
	}

	get disableFolderConfirmButton() {
		const folderId = this.folderModel.folderId;
		if (folderId && folderId !== this.model.folderId) {
			return false;
		}
		return true;
	}

	get articleLink() {
		return `/support/solutions/articles/${this.model.id}`;
	}

	get isDefaultFolder() {
		return this.model.folder.get('defaultFolder');
	}

	get hasParent() {
		return this.model.parentId;
	}

	get isParent() {
		return this.solutions.hasMultiLingual && !this.hasParent
	}

	get articleFullLink() {
		return `${window.location.origin}/support/solutions/articles/${this.model.id}`;
	}

	get isPublished() {
		return this.model.status === ARTICLE_STATUS_IDS.PUBLISHED;
	}

	get showArticleActionsSection() {
		return (
			(this.solutions.agentHasPermission &&
				((this.showArticleActions && this.solutions.hasEditPrivilege) ||
					this.solutions.hasDeletePrivilege)) ||
			(this.isDefaultFolder &&
				(this.currentUser.hasAbility('publish_solution') ||
					this.currentUser.hasAbility('delete_solution')))
		);
	}

	get showArticleEdit() {
		return (
			(this.showArticleActions && this.solutions.hasEditPrivilege) ||
			(this.isDefaultFolder && this.currentUser.hasAbility('publish_solution'))
		);
	}

	get showArticleDelete() {
		return (
			this.solutions.hasDeletePrivilege ||
			(this.isDefaultFolder && this.currentUser.hasAbility('delete_solution'))
		);
	}

	get showApproveAndPublish() {
		return this.args.folder.approvalSettings.approvalType === APPROVAL_TYPE;
	}

	get showApprovalActions() {
		// has member approvals in array
		let memberApproval = null,
			approvals = this.model?.approvals;
		// On "article" delete "approvals" is destroyed, which triggers this computed as it listens to "approvals.@each"
		if (!approvals.isDestroyed) {
			memberApproval = approvals.find(approval => {
				// check for delegatee id in approval
				let hasDelegateeId;
				if (approval.delegatee) {
					hasDelegateeId = approval.delegatee.id;
				}
				// should be a member of approval list or approval should be delegated
				return approval.memberId === this.currentUser?.userId || hasDelegateeId === this.currentUser?.userId;
			});
		}
		// current loggedin user approval status
		let memberApprovalStatus = memberApproval && memberApproval.approvalStatus.id;
		// article approval status
		let articleApprovalStatus = this.model.approvalStatus;
		// has no approval config
		let conditionOne = !this.hasApprovalConfig;
		// Article not in approval process
		let conditionTwo = articleApprovalStatus === null;
		// Article approved
		let conditionThree = articleApprovalStatus === APPROVED;
		// Member approval status is approved(1)/rejected(2)/peer responded(5)
		let conditionFour = APPROVAL_STATUS.includes(memberApprovalStatus);
		// Member not part of approval
		let conditionFive = memberApproval === undefined;
		// do not show approval action buttons for the following conditions
		if (conditionOne || conditionTwo || conditionThree || conditionFour || conditionFive) {
			return false;
		}
		return true;
	}

	get showExpiredReviewBanner() {
		return this.showArticleActionsSection && this.showArticleEdit;
	}

	get showPublish() {

		let hasApprovalFeature = this.currentAccount.hasFeature('solution_approvals');
		let draftArticle = this.model.status === ARTICLE_STATUS_IDS.DRAFT;
		// aritcle approvals approved but in draft status
		let draftArticleApproved = this.model.approvalStatus === APPROVED && draftArticle;
		// let currentUserIsApprover = get(this, 'model.approvals').find(approval => approval.memberId === get(this, 'currentUser.userId'));
		// has approval feature and draft article is approved
		let conditionOne = hasApprovalFeature && draftArticleApproved;
		// has no approval feature and its a draft article
		let conditionTwo = !hasApprovalFeature && draftArticle;
		// has approval feature but no approval config
		let conditionThree = hasApprovalFeature && !this.hasApprovalConfig && draftArticle;
		// has article feature and article is approved
		let conditionFour = hasApprovalFeature && this.model.status === ARTICLE_STATUS_IDS.APPROVED;
		// has approval feature, has approval config, draft article and current user is part of approval members
		// let conditionFour = hasApprovalFeature && get(this, 'hasApprovalConfig') && draftArticle && currentUserIsApprover;
		if (conditionOne || conditionTwo || conditionThree || conditionFour) {
			return true;
		}
		return false;
	}

	get showArticleActions() {
		let hasApprovalFeature = this.currentAccount.hasFeature('solution_approvals');
		let approvalStatus = this.model.approvalStatus;
		// article not in approval process or article approval is rejected
		let articleApprovalStatus = approvalStatus === null || approvalStatus === REJECTED;
		// article approved but not published
		let draftArticleApproved = approvalStatus === APPROVED && this.model.status != ARTICLE_STATUS_IDS.PUBLISHED;
		// article status is published
		let publishedArticle = this.model.status === ARTICLE_STATUS_IDS.PUBLISHED;
		// show article edit/delete actions based on condition
		let fulfillConditon = hasApprovalFeature && (articleApprovalStatus || draftArticleApproved || publishedArticle);
		if (fulfillConditon || !hasApprovalFeature || !this.hasApprovalConfig) {
			return true;
		}
		return false;
	}

	get showSendForApproval() {
		let isDraftArticle = this.model.status === ARTICLE_STATUS_IDS.DRAFT;
		// no approval config
		let noApprovalFlow = isDraftArticle && this.model.approvalStatus === null;
		// loggedin user is author
		let isAuthor = this.currentUser.userId === this.model.author.id;
		// article approval rejected
		let approvalRejected = this.model.approvalStatus === REJECTED;
		if (this.hasApprovalConfig && isAuthor && (noApprovalFlow || approvalRejected)) {
			return true;
		}
		return false;
	}

	get canCloneArticle() {
		return this.currentUser.hasAbility('publish_solution') && this.currentAccount.hasTempFeature('mee_article_clone');
	}

	get isPrimaryArticle() {
		return !this.model.parentId;
	}

	get isTranslatedArticle(){
		return !this.isPrimaryArticle;
	}

	get hasDataRecovery() {
		return this.currentAccount.hasTempFeature('er_solution_soft_delete');
	}

	constructor() {
		super(...arguments);
		// inject prism script for code highlighting
		injectScripts({ src: "/a/assets/external-js/prism.js", id: SCRIPTS.prismjs }).then(() => this.highlightCode());
		// rejectArticleModel destroy POJO model with validation
		this.rejectArticleModel = rejectArticleModel.create(getOwner(this).ownerInjection());
		this.folderModel = folderModel.create(getOwner(this).ownerInjection());
		this.hasApprovalConfig = (this.args.folder.approvalSettings && this.args.folder.approvalSettings.approverIds && this.args.folder.approvalSettings.approverIds.length);
		this.workspaces = this.currentUser.getPrivilegedWorkspaces('publish_solution', false, false).map(ws => +ws.id);
		this.folderFieldActions = {
			folderId: {
				overrideSearchResults: (property, folders) => {
					folders = folders.filter(folder => this.workspaces.includes(folder.workspace.id));
					return this.currentAccount.isMultiWorkspaceMode ? groupOptionsByWorkspace(folders) : emberArray(folders);
				}
			}
		};
		// eslint-disable-next-line ember/no-get
		this.disablePublishButton = false;
		this.solutions.model = this.args.model;
		this.updateProperties();
		this.loadBreadCrumbs();
	}

	async loadBreadCrumbs() {
		const breadcrumbs = await this.solutions.loadBreadCrumbs(this.model, this.queryParams);
		this.breadcrumbs = breadcrumbs;
	}

	updateProperties() {
		this.attachments = this.model.attachments.toArray();
		this.cloudFiles =this.model.cloudFiles.toArray();
		this.showParent = false;
	}

	highlightCode() {
		let elements = document.querySelectorAll('[rel="highlighter"]');
		for (let i = 0; i < elements.length; i++) {
			let element = elements[i];
			let attr = element.getAttribute('data-code-brush');
			let isHighlighted = element.getAttribute('highlighted');
			if (!isHighlighted) {
				let preHTML = element.innerHTML;
				element.classList.add('line-numbers');
				let updatedPreHtml = `<code class='language-${attr}'>${preHTML}</code>`;
				element.innerHTML = updatedPreHtml;
				element.setAttribute('highlighted', true);
			}
		}
		if (this.currentAccount.modernTextEditorEnabledPreviously) {
			this.highlightTinyMceCode();
		}

		if (window.Prism) {
			window.Prism.highlightAll();
		}
	}

	highlightTinyMceCode() {
		document.querySelectorAll('pre[class*="language-"]:not([highlighted])').forEach(preEl => {
			preEl.classList.add('line-numbers');
			let langClass = Array.from(preEl.classList).find(c => c.startsWith('language-'));
			let codeEl = preEl.querySelector('code');
			if (codeEl && langClass) {
				codeEl.classList.add(langClass);
			}
			preEl.setAttribute('highlighted', true);
		});
	}

	@action
	getUpdatedArticle() {
		// refresh to get the latest article
		if (this.router.currentRouteName) {
			getOwner(this).lookup("route:solutions.articles.show").refresh();
		}
	}

	handleError(e) {
		if (e.code && e.code === 'approval_already_responded') {
			this.flashMessages.warning(e.message);
			this.getUpdatedArticle();
		} else if (e.code && e.code === 'credentials_required') {
			window.location.href= "/support/login"
		} else {
			const error = e.errors[0].detail || e.errors[0];
			if (error && error.code === "invalid_value") {
				this.flashMessages.danger(error.message);
			} else {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		}
	}

	handleArticleApproval(article, content, articleStatus) {
		let userApproval = article && article.approvals.find(approval => {
			return approval.memberId === this.currentUser.userId || (approval.delegatee && (approval.delegatee.id === this.currentUser.userId));
		});
		if (userApproval) {
			this.fetch.request(`solutions/articles/${article.id}/approvals/${userApproval.id}`, {
				method: 'PUT',
				body: content
			}).then(() => {
				this.flashMessages.clearMessages();
				if (articleStatus === APPROVED) {
					this.flashMessages.success(this.intl.t('fs.common.approval.messages.approver_approved'));
				}
				if (articleStatus === REJECTED) {
					this.flashMessages.success(this.intl.t('fs.common.approval.messages.approver_rejected'));
				}
				this.getUpdatedArticle();
			}).catch(this.handleError.bind(this));
		}
	}

	clonePrimaryArticle() {
		// Navigate to new article route with clone_from query param
		this.router.transitionTo('solutions.articles.new', {
			queryParams: { cloneFrom: this.model.id }
		});
	}

	@(task(function* (model) {
		yield model.destroyRecord().then(() => {
			this.flashMessages.clearMessages();
			this.flashMessages.success(this.intl.t(
				this.hasDataRecovery ? 'fs.solutions.actions.moved_to_trash.article' : 'fs.solutions.actions.deleted.article'
			));
		}).catch(this.handleError.bind(this));
		this.moveArticleToTrashModal = false;
		if (this.solutions.selectedFolderId && this.solutions.selectedCategoryId) {
			this.router.transitionTo('solutions.index.categories.folders', this.solutions.selectedCategoryId, this.solutions.selectedFolderId);
		} else if (this.solutions.selectedCategoryId) {
			this.router.transitionTo('solutions.index.categories.index', this.solutions.selectedCategoryId);
		} else {
			this.router.transitionTo('solutions.index.all_articles', 'all_articles');
		}
	}).drop()) moveArticleToTrash;

	@(task(function* (article, rejectArticleModel) {
		let { validations } = yield rejectArticleModel.validate();
		if (validations.isValid) {
			// hasErrors to be set explicitly, if individual fields used from ember form addon
			rejectArticleModel.hasErrors = false;
			this.editsRequiredModal = false;
			let articleStatusObj = { approval_status: REJECTED, remark: rejectArticleModel.remark };
			this.handleArticleApproval.call(this, article, articleStatusObj, REJECTED);
		} else {
			rejectArticleModel.hasErrors = true;
		}
	}).drop()) rejectArticle;

	@(task(function* (article, folderModel) {
		const status = article.status;
		article.status = ARTICLE_STATUS_IDS.PUBLISHED;
		if (folderModel?.folderId) article.folderId = folderModel.folderId;
		yield article.save().then(() => {
			this.flashMessages.clearMessages();
			// current user is owner, publishing own article
			if (this.currentUser.userId === this.model.author.id) {
				this.flashMessages.success(this.intl.t('fs.common.approval.messages.owner_published'));
			} else {
				this.flashMessages.success(this.intl.t('fs.common.approval.messages.approver_published'));
			}
		}).catch(error => {
			article.status = status;
			this.handleError(error);
		}).finally(() => {
			this.showChangeFolderModal = false;
			this.showInActiveFolderWarning = false;
			this.folderModel.folderId = '';
		});
	}).drop()) publishArticle;

	@(task(function* (model) {
		yield model.sendForApproval().then((res) => {
			this.store.pushPayload(res);
			this.flashMessages.clearMessages();
			this.flashMessages.success(this.intl.t('fs.common.approval.messages.owner_triggered_approval'));
		}).catch(this.handleError.bind(this));
	}).drop()) sendForApproval;

	@(task(function* (folderId) {
		let folder = yield this.store.peekRecord('folder', folderId);
		if (!folder) {
			folder = yield this.store.findRecord('folder', folderId);
		}
		if (folder.workspace.get('state') !== WORKSPACE_STATES.ACTIVE) {
			this.warning = true;
		}
	}).drop()) setInactiveWarning;

	@action
	approveAndPublish(article) {
		let userApproval = article && article.approvals.filter(approval => {
			return approval.memberId === this.currentUser.userId || (approval.delegatee && (approval.delegatee.id === this.currentUser.userId));
		}).firstObject;
		this.fetch.request(`solutions/articles/${article.id}/approvals/${userApproval.id}/approve_and_publish`, {
			method: 'PATCH'
		}).then(() => {
			this.flashMessages.clearMessages();
			this.flashMessages.success(this.intl.t('fs.common.approval.messages.approver_approved_and_published'));
			this.getUpdatedArticle();
		}).catch(this.handleError.bind(this));
	}

	@action
	approveArticle(article) {
		this.handleArticleApproval.call(this, article, { approval_status: APPROVED }, APPROVED);
	}

	@action
	closeDropdown(dropdown) {
		dropdown.actions.close();
		this.rejectArticleModel.remark = '';
	}

	@action
	cancelAction(model) {
		// POJO has no rollback attributes
		model.remark = '';
		model.hasErrors = false;
	}

	@action
	toggleShowParent(value) {
		this.showParent = value ? value : !this.showParent;
	}

	@action
	folderChange(model, propertyName, value) {
		this.showInActiveFolderWarning = false;
		model[propertyName] = value;
		this.setInactiveWarning.perform(value, 'showInActiveFolderWarning');
	}

	@action
	hideChangeFolderModal() {
		this.showChangeFolderModal = false;
		this.showInActiveFolderWarning = false;
		this.folderModel.folderId = '';
	}

	@action
	onCloneArticleClick() {
		// Primary article without child translations - clone directly
		if (this.isPrimaryArticle && !this.model.childArticlesCount) {
			return this.clonePrimaryArticle();
		}

		// Check if user opted to skip confirmation for translated articles
		const shouldSkipConfirmation = this.isTranslatedArticle &&
		this.preferences.get(`skipCloneConfirmation.${this.currentUser.userId}`);

		this.showCloneLocationModal = shouldSkipConfirmation;
		this.showCloneConfirmationModal = !shouldSkipConfirmation;
	}

	@action
	onCloneConfirm(cloneTranslatedArticles) {
		//For translated articles location modal will be shown irrespective of cloneTranslatedArticles
		this.showCloneConfirmationModal = false;

		if(this.isTranslatedArticle || cloneTranslatedArticles){
			return this.showCloneLocationModal = true;
		}

		return this.clonePrimaryArticle()

	}

	@action
	toggleCloneLocationModal() {
		this.showCloneLocationModal = !this.showCloneLocationModal;
	}

	@action
	transitionToTrashAfterDelete() {
		this.router.transitionTo('solutions.index.trash');
	}

	willDestroy() {
		super.willDestroy();
		this.solutions.model = null;
	}
}

