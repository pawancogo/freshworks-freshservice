import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { A } from '@ember/array';
import moment from 'moment';
import translatePaths from 'freshservice/utils/translate-path-value';
import { getOwner } from '@ember/application';
// constants
import { FROALA_TOOLBAR_OPTIONS_ARTICLE_FORM } from 'freshservice/constants/froala-editor/article';
import { TINYMCE_EDITOR_CONFIG_ARTICLE } from 'freshservice/constants/tinymce-editor/article';
import {
	NEW_ARTICLE_FORM_SCHEMA,
	CHILD_ARTICLE_FORM_SCHEMA,
	PER_PAGE,
	PUBLISHED_STATE,
	ARTICLE_STATUS_IDS
} from 'freshservice/constants/solutions/article';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import { getAutocompleteSearchUrl, groupOptionsByWorkspace } from 'freshservice/utils/workspace';
import { removeDefaultFroalaCopyBehaviour } from 'freshservice/utils/froala-util';
import { stampContentOrigin } from 'freshservice/utils/tiny-to-froala-compat-parsers';


export default class ArticleFormComponent extends Component {
	@service intl;
	@service store;
	@service router;
	@service fetch;
	@service currentUser;
	@service solutions;
	@service currentAccount;
	@service moment;
	@service flashMessages;

	@tracked showParent = false;
	@tracked froalaEditor = null;
	@tracked disableEditor = false;
	@tracked formSchema = null;
	@tracked breadcrumbs = A([]);
	@tracked attachments = A([]);
	@tracked cloudAttachments = A([]);
	@tracked versionMismatchError = false;
	@tracked skipVersionValidation = false;
	@tracked tinyMceEditorActions = null;
	@tracked isEditorReady = false;

	childFormSchema = CHILD_ARTICLE_FORM_SCHEMA;

	copyEventHandler = null;
	editorElement = null;

	constructor() {
		super(...arguments);
		this.initializeComponent();
	}

	initializeComponent() {
		const formSchema = translatePaths(
			NEW_ARTICLE_FORM_SCHEMA(this.currentAccount.isSolutionFolderHierarchyAllowed),
			this.intl
		);
		this.formSchema = formSchema;
		translatePaths(CHILD_ARTICLE_FORM_SCHEMA, this.intl);

		if (this.currentAccount.isSolutionFolderHierarchyAllowed) {
			this.setEsmSchemaConfig();
		}

		this.handleReviewDate();
		this.prefillModelValues();

		const categoryId = this.args.model?.article?.categoryId || this.solutions.selectedCategoryId;

		if (categoryId) {
			this.loadFoldersForCategory.perform(categoryId);
			this.setTagsSearchAutocompleteUrl.perform(categoryId, 'initiate');
		}

		this.attachments = A(this.args.model?.article?.attachments?.toArray() || []);
		this.cloudAttachments = A(this.args.model?.article?.cloudFiles?.toArray() || []);
		this.prefillCloudAttachments();

		if (this.args.model?.keywords) {
			this.args.model.article.keywords = this.args.model.keywords;
		}

		if (this.args.model?.article?.folderId) {
			this.loadBreadCrumbs();
		} else {
			this.initializeBreadcrumbs();
		}

		// Setup copy event handler after render
		this.setupCopyEventHandler();
	}

	setupCopyEventHandler() {
		// Use a microtask to ensure DOM is ready
		Promise.resolve().then(() => {
			this.editorElement = document.querySelector('.textarea-field.form-field.ember-view');
			if (this.editorElement) {
				this.copyEventHandler = removeDefaultFroalaCopyBehaviour.bind(this);
				this.editorElement.addEventListener('copy', this.copyEventHandler);
			}

			// Focus title if SA Generation is not allowed or in edit mode
			if (!this.isSAGenerationAllowed || this.args.editAction) {
				const titleInput = document.querySelector('[name="article[title]"]');
				titleInput?.focus();
			}
		});
	}

	willDestroy() {
		super.willDestroy(...arguments);

		// Cleanup copy event listener
		if (this.editorElement && this.copyEventHandler) {
			this.editorElement.removeEventListener('copy', this.copyEventHandler);
		}

		// Reset Route Query Params
		this.args.resetQueryParams?.();
	}

	// Computed properties as getters
	get hasParent() {
		return Boolean(this.args.model?.article?.parentId);
	}

	get isPublished() {
		return this.args.model?.article?.status === PUBLISHED_STATE;
	}

	get isSAGenerationAllowed() {
		const { isSAGeneratorEnabled, skipFreddyAddonCheck, isFreddyCopilotEnabled } = this.currentAccount;
		let privilege = 'solution_article_generator';

		if (isFreddyCopilotEnabled && !skipFreddyAddonCheck) {
			privilege = 'ai_solution_article_generator';
		}

		return isSAGeneratorEnabled && this.currentUser.hasAbility(privilege);
	}

	get isEditorDisabled() {
		return this.disableEditor;
	}

	get isEmptyArticle() {
		const articleModel = this.args.model?.article;
		const description = articleModel?.description;
		// Match tinyMceContent / Froala: description may be a string (TinyMCE onContentChange) or { string } (SafeString).
		const descriptionValue = description?.string ?? description ?? '';
		const hasArticleDescription = Boolean(String(descriptionValue).trim());
		return this.isSAGenerationAllowed && !articleModel?.title && !hasArticleDescription;
	}

	get froalaFieldOptions() {
		translatePaths(FROALA_TOOLBAR_OPTIONS_ARTICLE_FORM, this.intl);
		const options = FROALA_TOOLBAR_OPTIONS_ARTICLE_FORM;
		options.fieldOptions['language'] = { code: this.solutions.currentLang };
		options.fieldOptions['addWritingAssistant'] = true;

		if (this.isSAGenerationAllowed) {
			options.fieldOptions['onFroalaEditorIniated'] = this.onFroalaInit;
		}

		return options;
	}

	get populatedFormSchema() {
		return this.solutions.hasMultiLingual && this.hasParent
			? this.loadChildArticleForm()
			: this.formSchema;
	}

	get loadForm() {
		return !this.args.editAction;
	}

	get normalBreadcrumbs() {
		const items = [];

		items.push({
			title: this.intl.t('fs.solutions.alias_name'),
			testId: 'module-solutions-alias-name',
			linkToPjax: {
				transitionTo: {
					name: 'solutions.index.all_articles',
					models: 'all_articles'
				}
			}
		});

		if (this.args.editAction) {
			items.push({
				title: this.args.model?.article?.translatedFolderName,
				testId: 'module-solutions-folder-name',
				linkToPjax: {
					transitionTo: {
						name: 'solutions.index.categories.folders',
						models: [
							this.args.model?.article?.categoryId,
							this.args.model?.article?.folderId
						]
					}
				}
			});
		}

		items.push({
			title: this.args.editAction
				? this.args.model?.article?.title
				: this.intl.t('fs.solutions.actions.create.article'),
			testId: this.args.editAction ? 'module-solutions-details-title' : 'module-solutions-new-title'
		});

		return items;
	}

	get isCloneEnabled() {
		return this.currentAccount.hasTempFeature('mee_article_clone');
	}

	get isModernEditorEnabled() {
		return this.currentAccount.hasTempFeature('emb_modern_text_editor');
	}

	get isEditOrClone() {
		return this.args.editAction || this.args.isClone;
	}

	get cancelLinkModelId() {
		return this.args.editAction ? this.args.model.article.id : this.args.originalArticleId;
	}

	get versionHistoryUrl() {
		return `/a/solutions/articles/${this.args.model.article.id}/versions`;
	}

	get versionMismatchMessage() {
		return this.intl.t('fs.solutions.article.form.version_mismatch_message', { versionHistoryUrl: this.versionHistoryUrl });
	}

	// Add only styles specific to solution article form
	get tinyMceContentStyle() {
		return `.mce-content-body { margin: 0px 5px; padding: 20px 0px; }`;
	}

	get tinyMceEditorConfig() {
		return {
			...TINYMCE_EDITOR_CONFIG_ARTICLE,
			contentStyle: this.tinyMceContentStyle,
			placeholder: this.intl.t('fs.form.froala.textarea_placeholder'),
			events: {
				onFocus: () => this.toggleBorder(),
				onBlur: () => this.toggleBorder(),
			}
		};
	}

	get tinyMceContent() {
		const description = this.args.model?.article?.description;
		// Handle SafeString if present, otherwise return as-is
		return description?.string ?? description ?? '';
	}

	// Helper methods
	initializeBreadcrumbs() {
		const breadcrumbs = [
			{
				title: this.intl.t('fs.solutions.alias_name'),
				linkToPjax: {
					transitionTo: {
						name: 'solutions.index.all_articles',
						models: 'all_articles',
						options: this.args.queryParams
					}
				}
			},
			{
				title: this.intl.t('fs.solutions.actions.create.article')
			}
		];

		if (this.args.model?.article?.categoryId) {
			const category = this.store.peekRecord('category', this.args.model.article.categoryId);
			if (category) {
				const categoryObj = {
					title: category.displayName,
					linkToPjax: {
						transitionTo: {
							name: 'solutions.index.categories',
							models: [category.id]
						}
					}
				};
				breadcrumbs.push(categoryObj);
			}
		}

		this.breadcrumbs = A(breadcrumbs);
	}

	async loadBreadCrumbs() {
		const breadcrumbs = await this.solutions.loadBreadCrumbs(
			this.args.model.article,
			this.args.queryParams
		);

		if (this.args.model?.article?.isNew) {
			breadcrumbs.push({ title: this.intl.t('fs.solutions.actions.create.article') });
		}

		this.breadcrumbs = A(breadcrumbs);
	}

	setTagsFieldUrl(fields, url) {
		const tagField = fields.find((field) => field.name === 'tags');
		if (tagField) {
			set(tagField, 'link', url);
		}
	}

	setEsmSchemaConfig() {
		if (this.currentAccount.isMultiWorkspaceMode) {
			const categoryField = this.formSchema.fields.find((field) => field.name === 'categoryId');
			if (categoryField) {
				set(categoryField, 'fieldOptions', {
					hasGroupOptions: true,
					overrideChoices: groupOptionsByWorkspace,
					optionsComponent: 'ui-components/dropdown/workspace/group-option',
					selectedItemComponent: 'ui-components/dropdown/with-workspace/selected-option'
				});
				set(categoryField, 'link', `${categoryField.link}&associate_workspace=true`);
			}
		}
	}

	skipAttachmentDeletionFromDB = (attachmentId) => {
		return this.attachments && A(this.attachments).findBy('id', attachmentId);
	};

	skipCloudAttachmentDeletionFromDB = (cloudAttachmentId) => {
		return this.cloudAttachments && A(this.cloudAttachments).findBy('id', cloudAttachmentId);
	};

	loadChildArticleForm() {
		const articleForm = this.childFormSchema;
		if (articleForm.fields[0]) {
			set(articleForm.fields[0], 'placeholder', this.args.model?.parentArticle?.categoryName);
		}
		if (articleForm.fields[1]) {
			set(articleForm.fields[1], 'placeholder', this.args.model?.parentArticle?.folderName);
		}
		return articleForm;
	}

	handleReviewDate() {
		const dateFormat = helpdeskDateFormats[this.currentAccount.dateFormat];
		const minDate = moment(this.moment.moment().format('YYYY-MM-DD'), 'YYYY-MM-DD');

		const callback = (obj) => {
			if (obj.name === 'reviewDate' && obj.fieldOptions) {
				set(obj.fieldOptions, 'dateFormat', dateFormat);
				set(obj.fieldOptions, 'minDate', minDate);
			}
		};

		this.formSchema?.fields?.find(callback);
		CHILD_ARTICLE_FORM_SCHEMA.fields?.find(callback);
	}

	prefillModelValues() {
		this.prefillCloudAttachments();

		// for new article, reset folder options to empty array
		if (!this.args.editAction && this.args.model?.article) {
			this.setChoicesForFormFieldSchema('folderId', A([]));
		}

		// for new article, with solutions category selected (transitioned from other page)
		if (!this.args.editAction && this.solutions.selectedCategoryId) {
			const articleModel = this.args.model?.article;
			if (articleModel) {
				set(articleModel, 'categoryId', this.solutions.selectedCategoryId);
				set(articleModel, 'folderId', this.solutions.selectedFolderId);
				set(articleModel, 'author', {
					user_id: this.currentUser.userId,
					value: this.currentUser.userName
				});
			}
		} else if (!this.args.editAction && !this.solutions.selectedCategoryId) {
			// for new article, with no solutions category or folder selected (refresh case)
			if (this.args.model?.article) {
				set(this.args.model.article, 'author', {
					user_id: this.currentUser.userId,
					value: this.currentUser.userName
				});
			}
		}

		if (this.hasParent && !this.args.editAction) {
			this.prefillTranslations.perform();
		}
	}

	prefillCloudAttachments() {
		const cloudAttachments = A(this.args.model?.article?.cloudFiles?.toArray() || []);
		if (this.args.model?.article) {
			set(this.args.model.article, 'cloudAttachments', cloudAttachments);
		}
	}

	setChoicesForFormFieldSchema(fieldName, choices) {
		this.formSchema?.fields?.forEach((field) => {
			if (field.name === fieldName) {
				set(field, 'getChoices', choices.map((choice) => ({
					id: choice.id,
					label: choice.name
				})));
			}
		});
	}

	handleArticleError(e) {
		if(e.errors?.length && e.errors[0].code === 'article_version_mismatch') {
			this.versionMismatchError = true;
		}
		else if (e.errors?.length && e.errors[0].status === '403') {
			this.flashMessages.warning(this.intl.t('fs.solutions.folder.no_access'));
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	handleDraftArticleSuccess(article) {
		if (this.isCloneEnabled) {
			article.cloudFiles = article.cloudFiles?.toArray().filter((file) => !file.isNew);
		}

		const flashText = this.intl.t(
			`fs.solutions.actions.${this.args.editAction ? 'updated' : 'created'}.article`
		);
		this.flashMessages.success(flashText);
		this.router.transitionTo('solutions.articles.show', article.id);

		if (this.solutions.canShowEmptyState) {
			// In empty state scenario
			// Create new article button is not shown when no articles are present
			// Once article is added, we need to show the new article button again
			// So we need to reload solutions route when we create a new article
			getOwner(this).lookup('route:solutions')?.refresh();
		}
	}

	// Tasks - using @(task(function*() {...}).drop()) pattern for ember-concurrency 1.x
	@(task(function*() {
		const parentFolder = yield this.args.model?.parentArticle?.get('folder');
		const parentCategory = yield parentFolder?.get('category');

		if (this.args.model?.article && parentFolder && parentCategory) {
			set(this.args.model.article, 'translatedFolderName', parentFolder.get(`translations.${this.solutions.currentLang}.name`));
			set(this.args.model.article, 'translatedCategoryName', parentCategory.get(`translations.${this.solutions.currentLang}.name`));
		}
	}).drop()) prefillTranslations;

	@(task(function*(categoryId) {
		const folders = yield this.store.query('folder', {
			category_id: categoryId,
			per_page: PER_PAGE
		});
		this.setChoicesForFormFieldSchema('folderId', folders);
	}).drop()) loadFoldersForCategory;

	@(task(function*(categoryId, initiate) {
		const category = yield this.store.peekRecord('category', categoryId);
		if (category?.workspaceId) {
			const URL = getAutocompleteSearchUrl({
				workspaceId: category.workspaceId,
				module: 'solutions',
				path: 'tags',
				setHost: true,
				currentAccount: this.currentAccount
			});

			if (initiate) {
				this.setTagsFieldUrl(this.formSchema.fields, URL);
				if (this.solutions.hasMultiLingual && this.hasParent) {
					this.setTagsFieldUrl(CHILD_ARTICLE_FORM_SCHEMA.fields, URL);
				}
			} else {
				this.setTagsFieldUrl(this.formSchema.fields, URL);
			}
		}
	}).drop()) setTagsSearchAutocompleteUrl;

	//Add stamping only for accounts in which rediskey modern_text_editor_enabled_previously is set to true
	stampArticleContentOrigin(model) {
		if (this.currentAccount.modernTextEditorEnabledPreviously) {
			const description = model.description?.string ?? model.description ?? '';
			if (description) {
				const editor = this.isModernEditorEnabled ? 'tinymce' : 'froala';
				set(model, 'description', stampContentOrigin(description, editor));
			}
		}
	}

	@(task(function*(model) {
		if (!this.args.editAction && this.hasParent) {
			set(model, 'folderId', this.args.model?.parentArticle?.get('folderId'));
			set(model, 'categoryId', this.args.model?.parentArticle?.get('categoryId'));
		}

		if (!this.hasParent) {
			set(model, 'translatedCategoryName', '');
			set(model, 'translatedFolderName', '');
		}

		this.stampArticleContentOrigin(model);

		const { validations } = yield model.validate();

		if (validations.isValid && model.hasDirtyAttributes) {
			// hasErrors to be set explicitly, if individual fields used from ember form addon
			set(model, 'hasErrors', false);

			if (model.status !== ARTICLE_STATUS_IDS.DRAFT) {
				set(model, 'status', ARTICLE_STATUS_IDS.DRAFT);
			}

			const adapterOptions = (!this.currentAccount.hasTempFeature('mee_kbase_author_collab') || this.skipVersionValidation)
				? {}
				: { currentVersion: this.args.model?.article?.version.id };

			this.skipVersionValidation && (adapterOptions.isOverrideCall = true);

			yield model.save({ adapterOptions })
				.then(this.handleDraftArticleSuccess.bind(this))
				.catch(this.handleArticleError.bind(this));
		} else {
			set(model, 'hasErrors', true);
		}
	}).drop()) dispatchAction;

	// Actions
	@action
	toggleBorder() {
		const pageContent = document.getElementsByClassName('page-content')[0];
		pageContent?.classList.toggle('focus');
	}

	@action
	onFieldChange(model, property, value) {
		if (property === 'categoryId') {
			this.loadFoldersForCategory.perform(value);
			this.setTagsSearchAutocompleteUrl.perform(value);
		}
	}

	@action
	updateAttachments(model, fileIds) {
		const files = this.store.peekAll('attachment').filter((file) => fileIds.includes(file.id));
		set(model.article, 'attachments', files);
	}

	@action
	onFileSelected(selectedFiles) {
		selectedFiles.forEach((item) => {
			this.attachments.pushObject(item);
		});
	}

	@action
	onCloudAttachmentSelected(cloudAttachments) {
		this.args.model?.article?.cloudAttachments?.pushObject(cloudAttachments);
		this.cloudAttachments.pushObject(cloudAttachments);
	}

	@action
	deleteCloudAttachment(targetFile) {
		this.args.model?.article?.cloudAttachments?.removeObject(targetFile);
		this.cloudAttachments.removeObject(targetFile);
	}

	@action
	deleteAttachment(targetFile) {
		this.args.model?.article?.attachments?.removeObject(targetFile);
		this.attachments.removeObject(targetFile);
	}

	@action
	toggleShowParent(value) {
		this.showParent = value !== undefined ? value : !this.showParent;
	}

	@action
	fillFreddyGeneratedArticle({ title, descriptionHtml }) {
		if (this.args.model?.article) {
			set(this.args.model.article, 'title', title);
			set(this.args.model.article, 'description', descriptionHtml);

			// Push content update to React TinyMCE when freddy provides content
			if (this.isModernEditorEnabled) {
				this.tinyMceEditorActions?.updateContent?.(descriptionHtml);
			}
		}
	}

	@action
	onTinymceEditorInitialized(editorActions) {
		this.tinyMceEditorActions = editorActions;
		this.isEditorReady = true;
	}

	@action
	onFroalaEditorInsert() {
		this.isEditorReady = true;
	}

	@action
	onFroalaInit(editor) {
		this.froalaEditor = editor;
	}

	@action
	disableEditorActions(disableEditor) {
		this.disableEditor = disableEditor;

		if (!this.isModernEditorEnabled) {
			if (disableEditor) {
				this.froalaEditor?.edit?.off();
			} else {
				this.froalaEditor?.edit?.on();
			}
		}
	}

	@action
	toggleSkipVersionValidation(value) {
		this.versionMismatchError = false;
		this.skipVersionValidation = Boolean(value);
		this.skipVersionValidation && this.dispatchAction.perform(this.args.model?.article);
	}

	@action
	onContentChange(content) {
		if (this.args.model?.article) {
			set(this.args.model.article, 'description', content);
		}
	}
}
