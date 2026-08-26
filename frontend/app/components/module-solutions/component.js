import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { storageFor } from 'ember-local-storage';
import { A } from '@ember/array';
import { getStickyTopOffset } from 'freshservice/utils/common';
import ENV from 'freshservice/config/environment';
import { task } from 'ember-concurrency';
import { shouldOpenArticleTemplatesModal, isArticleTemplateEnabled } from 'freshservice/utils/article-templates';

const defaultPrimaryFilter = 'all_articles';
const defaultSecondaryFilter = 'untranslated';
const stickyTopOffset = 64;

export default class ModuleSolutions extends Component {
	@service router;
	@service solutions;
	@service currentAccount;
	@service currentUser;
	@service store;
	@service fetch;
	@service flashMessages;
	@service intl;
	@service('empty-state') emptyStateService;
	@tracked workspaceListItems = A([]);
	@tracked showSidebar = false;
	@tracked showHeaderTab;
	@tracked breadcrumbs = A([]);
	@tracked newCategoryModal = false;
	@tracked newFolderModal = false;
	@tracked newArticleFromExternalURLModal = false;
	@tracked showNewArticleTemplatesModal = false;

	@storageFor('solutions/article-generation') articleGenerationLocalStorage;

	constructor() {
		super(...arguments);
		this.loadBreadCrumbs();
		this.router.on('routeDidChange', this.loadBreadCrumbs);

		if (this.currentAccount.hasFeature('multiple_portals_itsm') && this.currentAccount.hasTempFeature('esm_multiple_portals_itsm') && !this.isMspAccount) {
			this.fetchWorkspaceListItems.perform();
		}

		this.topicComplete = localStorage.getItem('topic_complete')
			? JSON.parse(localStorage.getItem('topic_complete'))
			: {};

		if (isArticleTemplateEnabled(this.currentAccount, this.currentUser)) {
			this.solutions.loadArticleTemplatesCheck();
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.router.off('routeDidChange', this.loadBreadCrumbs);
	}

	get hasSecondaryLanguages() {
		return Boolean(this.solutions.supportedLanguages?.length)
	}

	get isMspAccount() {
		return this.currentAccount.msp || this.currentAccount.hasFeature('msp_plugin');
	}

	get model() {
		return this.args.model;
	}

	get showFeatureNudge() {
		return (
			!(this.currentAccount.id % 2 == 0) &&
			this.currentUser.isPlayGod &&
			this.currentAccount.showRecommendedFeatures &&
			this.currentAccount.subscription.account_in_trail &&
			!(
				Object.prototype.hasOwnProperty.call(
					this.topicComplete,
					'discover_solution_articles'
				) ||
				Object.prototype.hasOwnProperty.call(
					this.topicComplete,
					'solution_articles'
				)
			) &&
			!this.emptyStateService.shouldShowEmptyState
		);
	}

	get dropdownWrapperClassName() {

		const hasContent =
			(this.canPublishOrManageSolutions &&
				this.solutions.isDefaultLanguage &&
				this.showHeaderTab) ||
			(this.solutions.hasMultiLingual && this.hasSecondaryLanguages);
		return hasContent ? 'has-content' : '';
	}

	get selectedLanguage() {
		return this.solutions.accountLanguages.find(
			({ code }) => code === this.solutions.currentLang
		);
	}

	get currentRoute() {
		this.updateShowHeaderTab();
		const currentFilter = this.router.currentRoute.params;
		const defaultFilter = this.solutions.isDefaultLanguage
			? defaultPrimaryFilter
			: defaultSecondaryFilter;
		return this.router.currentRouteName === 'solutions.index.all_articles'
			? currentFilter.filter_type
			: defaultFilter;
	}

	get hasKnowledgeCuesFeature() {
		return (
			this.currentAccount.hasFeature('kbase_insights') &&
			this.currentAccount.hasFeature('kbase_insights_onboard') &&
			this.currentUser.hasAbility('view_manage_knowledge_cues')
		);
	}

	get showRefreshCues() {
		return this.currentAccount.hasTempFeature('knowledge_cue_refresh');
	}

	get isSAGenerationAllowed() {
		const {
			isSAGeneratorEnabled,
			skipFreddyAddonCheck,
			isFreddyCopilotEnabled,
		} = this.currentAccount;
		let privilege = 'solution_article_generator';

		if (isFreddyCopilotEnabled && !skipFreddyAddonCheck) {
			privilege = 'ai_solution_article_generator';
		}

		return isSAGeneratorEnabled && this.currentUser.hasAbility(privilege);
	}

	get canPublishSolution() {
		return (
			this.solutions.agentHasPermission &&
			this.currentUser.hasAbility('publish_solution')
		);
	}

	get showKbaseInsightsRevamp() {
		return this.currentAccount.kbaseInsightsPageVisible || this.currentAccount.hasFeature('kbase_insights_onboard');
	}

	get showIndicator() {
		return !this.showKbaseInsightsRevamp && this.hasKnowledgeCuesFeature;
	}

	get showGroupedButton() {
		return this.isSAGenerationAllowed && this.canPublishSolution;
	}

	get listArticleInDropdown() {
		return !this.isSAGenerationAllowed && this.canPublishSolution;
	}

	get canPublishOrManageSolutions() {
		return this.canPublishSolution || this.canManageSolutions;
	}

	get canManageSolutions() {
		return this.currentUser.hasAbility('manage_solutions');
	}

	get dropdownButtonClass() {
		const defaultClass = 'btn btn-primary';
		return this.showGroupedButton
			? `${defaultClass} btn-grouped`
			: defaultClass;
	}

	get canShowFreddyBanner() {
		return (
			!this.isFreddyBannerClosed &&
			this.canPublishSolution &&
			this.isSAGenerationAllowed &&
			!this.emptyStateService.shouldShowEmptyState
		);
	}

	get isFreddyBannerClosed() {
		return this.articleGenerationLocalStorage.get(
			`hideFreddyBanner.${this.currentUser.userId}`
		);
	}

	get showHeader() {
		return (
			!this.isEmptyStatesActive &&
			this.canPublishOrManageSolutions &&
			this.solutions.isDefaultLanguage &&
			this.showHeaderTab
		);
	}

	get isEmptyStatesActive() {
		return this.solutions.showEmptyStateOnLoad && !this.model?.articles?.length;
	}

	get stickyTop() {
		return getStickyTopOffset(stickyTopOffset);
	}

	get hasBreadcrumbs() {
		return this.breadcrumbs.length > 0;
	}

	get isArticleTemplateRoute() {
		return this.router.currentRoute.localName === 'article-templates';
	}

	get hasDataRecoveryFeature() {
		return this.currentAccount.hasTempFeature('er_solution_soft_delete');
	}

	updateShowHeaderTab() {
		const currentRoute = this.router.currentRoute.localName;
		this.showHeaderTab = !(
			currentRoute === 'approvals' || currentRoute === 'insights' || currentRoute === 'trash'
		);
	}

	@(task(function* () {
		try {
			yield this.fetch.request('workspaces?include_support_portals=true', { method: 'GET' }).then((response) => {
				this.store.pushPayload({'workspaces': response.workspaces});
				this.workspaceListItems = this.store.peekAll('workspace').map(workspace => ({
					id: Number(workspace.id),
					supportPortals: workspace.supportPortals
				}));
			});

		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchWorkspaceListItems;

	@action
	async loadBreadCrumbs() {
		if (
			this.router.currentRoute.name === 'solutions.index.categories.folders'
		) {
			const model = this.store.peekRecord(
				'folder',
				this.router.currentRoute.params.folder_id
			);
			const breadcrumbs = await this.solutions.loadBreadCrumbs(model);
			this.breadcrumbs = A(breadcrumbs);
		} else {
			this.breadcrumbs = A([]);
		}
	}

	@action
	closeDropdown(dropdown) {
		dropdown.actions.close();
	}

	@action
	updateModal(modalName, value) {
		this[modalName] = value;
	}

	@action
	handleLanguage(language) {
		const queryParams = { language: language.code };
		return this.router.transitionTo({ queryParams });
	}

	@action
	toggleToTrue(keyToToggle) {
		this[keyToToggle] = true;
	}

	@action
	onBannerClose() {
		this.articleGenerationLocalStorage.set(
			`hideFreddyBanner.${this.currentUser.userId}`,
			true
		);
	}

	@action
	triggerSolutionArticleTour() {
		this.topicComplete['discover_solution_articles'] = true;
		localStorage.setItem('topic_complete', JSON.stringify(this.topicComplete));
		if (ENV.environment === 'development') {
			window.location.href =
				'/a/solutions/articles/filters/all_articles?topic=solution_articles';
		}
	}

	@action
	toggleNewArticleTemplatesModal() {
		this.showNewArticleTemplatesModal = !this.showNewArticleTemplatesModal;
	}

	@action
	onCreateArticleClick() {
		if (shouldOpenArticleTemplatesModal(this.currentAccount, this.currentUser, this.solutions)) {
			this.showNewArticleTemplatesModal = true;
			return;
		}

		this.router.transitionTo('solutions.articles.new');
	}
}
