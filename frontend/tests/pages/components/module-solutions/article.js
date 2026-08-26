import { triggerEvent, find } from '@ember/test-helpers';
import { dragSortList } from 'freshservice/tests/pages/components/drag-sort-list';
import { clickable, fillable, create, isVisible, text, value, count, visitable, collection, hasClass, triggerable, attribute } from 'ember-cli-page-object';

const createApplicableToFilterByPropertyName = (propertyName) => {
	return {
		scope: `[data-test-field-name="${propertyName}"]`,
		trigger: {
			scope: '.ember-power-select-trigger',
			input: {
				scope: 'input'
			}
		},
		dropdown: {
			scope: '.ember-power-select-options',
			options: collection('.ember-power-select-option', {
				name: {
					scope: '.ws-name'
				}
			})
		},
	}
}

export default create({
	externalNewForm: {
		exists: isVisible('.external-article-create-modal'),
		save: clickable('[data-test-id="external-article-form-submit"]'),
		cancel: clickable('.external-article-create-modal [data-test-id="modal-cancel"]'),
		// fields
		hasFieldTitle: isVisible('[data-test-field-name="title"]'),
		hasFieldUrl: isVisible('[data-test-field-name="url"]'),
		hasFieldCategoryId: isVisible('[data-test-field-name="categoryId"]'),
		hasFieldFolderId: isVisible('[data-test-field-name="folderId"]'),
		hasFolderForm: isVisible('[data-test-id="folder-loaction-field"]'),
		hasFieldAuthor: isVisible('[data-test-field-name="author"]'),
		hasFieldTags: isVisible('[data-test-field-name="tags"]'),
		hasFieldKeywords: isVisible('[data-test-field-name="keywords"]'),
		// errors
		hasErrorTitle: isVisible('[data-test-field-name="title"] .form-field--errors'),
		hasErrorUrl: isVisible('[data-test-field-name="url"] .form-field--errors'),
		hasErrorCategoryId: isVisible('[data-test-field-name="categoryId"] .form-field--errors'),
		hasErrorFolderId: isVisible('[data-test-field-name="folderId"] .form-field--errors'),
		// inputs
		fillTitle: fillable('[data-test-field-name="title"] input'),
		fillUrl: fillable('[data-test-field-name="url"] input'),

		//clickable fields
		clickFolderLocation: clickable('[data-test-id="choose-location-button"]')
	},
	articleLanguages:{
		articleLanguagesDropdownExists: isVisible('[data-test-id="article-languages-dropdown"]'),
		clickArticleLanguagesDropdown: clickable('[data-test-id="article-languages-dropdown"] [data-test-id="dropdown-trigger"]'),
		currentLangName: text('.current-language [data-test-id="language-name"]'),
		currentArticleStatus: text('.current-language [data-test-id="article-status"]'),
		clickTranslatedArticle: clickable('[data-test-id="current-lang-fr"]'),
		clickTranslatedArticle2: clickable('[data-test-id="current-lang-es"]'),
		hasSpanishArticleOutdated: isVisible('[data-test-id="current-lang-es"] [data-test-id="article-outdated"]'),
		hasFrenchArticleOutdated: isVisible('[data-test-id="current-lang-fr"] [data-test-id="article-outdated"]'),
		upToDateArticle: clickable('[data-test-id="up-to-date-article"]'),
		markOutDatetedArticle: clickable('[data-test-id="out-date-article"]')
	},
	externalShowPage: {
		exists: isVisible('.external-article-show-modal'),
		clickEdit: clickable('[data-test-id="edit-external-article"]'),
		clickDelete: clickable('[data-test-id="delete-external-article"]'),
		hasExternaLink: isVisible('[data-test-id="exteral-article-link"]'),
		hasDeleteButton: isVisible('[data-test-id="delete-external-article"]'),
		hasEditButton: isVisible('[data-test-id="edit-external-article"]'),
		confirmDeleteModal: {
			exists: isVisible('.article-delete-confirm-modal'),
			submit: clickable('.article-delete-confirm-modal [data-test-id="modal-submit"]')
		},
		// properties
		titleText: text('[data-test-id="title"]'),
		urlText: text('[data-test-id="url"]'),
		categoryText: text('[data-test-id="category"]'),
		folderText: text('[data-test-id="folder"]'),
		folderLocationText: text('[data-test-id="folder-location"]'),
		authorText: text('[data-test-id="author"]'),
		tagsText: text('[data-test-id="tags"]'),
		keywordsText: text('[data-test-id="keywords"]'),
	},
	externalEditForm: {
		exists: isVisible('.external-article-edit-modal'),
		cancel: clickable('.external-article-edit-modal [data-test-id="modal-cancel"]')
	},
	newForm: {
		visit: visitable('/solutions/articles/new'),
		exists: isVisible('[data-test-id="article-form"]'),
		save: clickable('[data-test-id="article-save-button"]'),
		cancel: clickable('[data-test-id="cancel-article-create"]'),
		formateBtn: clickable('[data-cmd="paragraphFormat"]'),
		selectText: triggerable('dblclick', '.fr-element.fr-view p'),
		hasDescriptionContent: collection('.fr-element.fr-view p'),
		description: text('.fr-element.fr-view p'),
		insertLink: clickable('[data-cmd="insertLink"]'),
		fillUrl: fillable('.fr-input-line input'),
		insertBtn: clickable('.fr-action-buttons [data-cmd="linkInsert"]'),
		linkInDesc: attribute('href', '.fr-element.fr-view a'),
		items: collection('.fr-dropdown-list li', {
			formate: clickable('.fr-command')
		}),
		heading: visitable('fr-element .fr-view h1'),
		// fields
		hasFieldTitle: isVisible('[data-test-field-name="title"]'),
		hasFieldDescription: isVisible('[data-test-field-name="description"]'),
		hasFieldCategoryId: isVisible('[data-test-field-name="categoryId"]'),
		hasFieldFolderId: isVisible('[data-test-field-name="folderId"]'),
		hasFieldType: isVisible('[data-test-field-name="articleType"]'),
		hasFieldAuthor: isVisible('[data-test-field-name="author"]'),
		hasFieldReviewDate: isVisible('[data-test-field-name="reviewDate"]'),
		hasFieldTags: isVisible('[data-test-field-name="tags"]'),
		hasFieldKeywords: isVisible('[data-test-field-name="keywords"]'),
		hasFieldAttachments: isVisible('[data-test-id="article-form-attached-files"]'),
		// errors
		hasErrorTitle: isVisible('[data-test-field-name="title"] .form-field--errors'),
		hasErrorDescription: isVisible('[data-test-field-name="description"] .form-field--errors'),
		hasErrorCategoryId: isVisible('[data-test-field-name="categoryId"] .form-field--errors'),
		hasErrorFolderId: isVisible('[data-test-field-name="folderId"] .form-field--errors'),
		// inputs
		fillTitle: fillable('[data-test-field-name="title"] input'),
		fillDescription: fillable('.froala-editor-container .fr-element'),
		// code insert
		codeInsert: {
			clickInsertCode: clickable('[data-cmd="codeInsert"]'),
			viewCode: clickable('[data-cmd="html"]'),
			viewCodeActive: hasClass('fr-active', '[data-cmd="html"]'),
			insertedCodeCount: count('[rel="highlighter"]'),
			modalExists: isVisible('.froala-insert-code-modal'),
			submit: clickable('.froala-submit-code-insert'),
			fillCode: fillable('.froala-insert-code-modal textarea')
		},
		// attachments
		async addAttachment(fileName) {
			await triggerEvent('input#attach_file', 'change', { files: [new Blob([fileName])] });
		},
		removeAttachment: collection('.attachment-list .list-file-item', {
			deleteFile: clickable('.delete-file')
		}),
		saGeneration: {
			hasSAGenClass: hasClass('sa-generation-enabled', '.module-solutions.new-article-form-page'),
			hasEmptyArticleClass: hasClass('empty-article', '.module-solutions.new-article-form-page'),
		},
		// version mismatch modal
		versionMismatchModal: {
			exists: isVisible('.ember-modal-confirm'),
			modalTitle: text('.ember-modal-confirm .ember-modal-header'),
			modalContent: text('.ember-modal-confirm .ember-modal-body'),
			clickContinue: clickable('.ember-modal-confirm [data-test-id="modal-submit"]'),
			clickCancel: clickable('.ember-modal-confirm [data-test-id="modal-cancel"]'),
			versionHistoryLink: {
				exists: isVisible('[data-test-id="goto-version-history"]'),
				href: attribute('href', '[data-test-id="goto-version-history"]'),
				target: attribute('target', '[data-test-id="goto-version-history"]'),
				rel: attribute('rel', '[data-test-id="goto-version-history"]'),
				hasIcon: isVisible('[data-test-id="goto-version-history"] .ember-svg')
			}
		}
	},
	editForm: {
		cancel: clickable('[data-test-id="goto-article-show-page"]'),
		cancelLink: attribute('href', '[data-test-id="goto-article-show-page"]'),
		hasCancelLink: isVisible('[data-test-id="goto-article-show-page"]'),
		fillTitle: fillable('[data-test-field-name="title"] input'),
	},
	editPage: {
		visit: visitable('/solutions/articles/:id/edit')
	},
	showPage: {
		visit: visitable('/solutions/articles/:id'),
		openAccordion: clickable('[data-test-id="ui-accordion-trigger"]'),
		sendForApprovalExists: isVisible('.btn-send-for-approval'),
		sendForApproval: clickable('.btn-send-for-approval'),
		approvalActionsExists: isVisible('.article-approval-actions'),
		clickApprovalActions: clickable('[data-test-id="article-approval-actions"]'),
		approveArticleExists: isVisible('[data-test-id="approve-article-btn"]'),
		approveArticle: clickable('[data-test-id="approve-article-btn"]'),
		addEditsToArticle: clickable('[data-test-id="edits-required-btn"]'),
		approveAndPublishArticleExists: isVisible('[data-test-id="approve-and-publish-article-btn"]'),
		approveAndPublishArticle: clickable('[data-test-id="approve-and-publish-article-btn"]'),
		addEditsModal: isVisible('.article-reject-modal'),
		cancelEdits: clickable('.article-reject-modal [data-test-id="modal-cancel"]'),
		submitEdits: clickable('.article-reject-modal [data-test-id="modal-submit"]'),
		addEditsError: count('.article-reject-modal .form-field--errors'),
		addEdits: fillable('.article-reject-modal [name="remark"]'),
		publishArticleVisible: isVisible('.btn-article-publish'),
		publishArticle: clickable('.btn-article-publish'),
		publishArticleExists: isVisible('.btn-article-publish'),
		articleActionsExists: isVisible('[data-test-id="article-actions"]'),
		clickArticleActions: clickable('[data-test-id="article-actions"]'),
		deleteArticleModal: isVisible('.article-delete-confirm-modal'),
		deleteArticleModalConfirm: clickable('.article-delete-confirm-modal [data-test-id="modal-submit"]'),
		clickEditsRequired: clickable('[data-test-id="edits-required-btn"]'),
		clickArticleApprovalDropdown: clickable('[data-test-id="article-approval-actions-btn"]'),
		changeFolderModaltriggerClick: clickable('[data-test-id="show-change-folder-modal"]'),
		changeFolderModalExist: isVisible('[data-test-id="solution-change-folder-modal"]'),
		changeFolderModalCancel: clickable('.solutions-modal [data-test-id="modal-cancel"]'),
		changeFolderModalSubmit: clickable('.solutions-modal [data-test-id="change-folder-button"]'),
		// attachments
		hasAttachments: count('.attachment-list .list-file-item'),
		articleProperties: isVisible('[data-test-id="article-properties-collapsible"]'),
		articleAnalytics: isVisible('[data-test-id="article-analytics-collapsible"]'),
		articleWorkspace: isVisible('[data-test-id="article-workspace"]'),
		// clone article
		cloneArticleButtonExists: isVisible('[data-test-id="clone-article-btn"]'),
		clickCloneArticle: clickable('[data-test-id="clone-article-btn"]'),
		cloneConfirmationModalExists: isVisible('.article-clone-confirmation-modal'),
		cloneLocationModalExists: isVisible('.clone-location-modal'),
		properties: {
			category: text('[data-test-id="goto-category-articles-list"]'),
			folder: text('[data-test-id="goto-folder-articles-list"]'),
			author: text('[data-test-id="article-author"]'),
			type: text('[data-test-id="article-type"]'),
			tags: text('[data-test-id="article-tags"]'),
			keywords: text('[data-test-id="article-keywords"]'),
			reviewDate: text('[data-test-id="article-review-date"]'),
			status: text('[data-test-id="article-status"]'),
			title: text('[data-test-id="article-title"]'),
			description: text('[data-test-id="article-content"]'),
			noVersion: isVisible('[data-test-id="no-versions-available"]'),
			version: isVisible('[data-test-id="article-version-details"]')
		},
		reviewExpiredRenewal: {
			bannerExists: isVisible('[data-test-id="article-review-expired-banner"]'),
			renewLinkExists: isVisible('[data-test-id="article-review-expired-renew-link"]'),
			clickRenewLink: clickable('[data-test-id="article-review-expired-renew-link"]'),
			renewReviewModalExists: isVisible('.article-renew-review-modal'),
			renewReviewDateInputExists: isVisible('[data-test-id="article-renew-review-date-input"]'),
			renewModalSubmitLabel: text('.article-renew-review-modal [data-test-id="modal-submit"]'),
			isRenewModalSubmitDisabled: hasClass('disabled', '.article-renew-review-modal [data-test-id="modal-submit"]'),
			clickRenewModalCancel: clickable('.article-renew-review-modal [data-test-id="modal-cancel"]'),
			clickRenewModalSubmit: clickable('.article-renew-review-modal [data-test-id="modal-submit"]')
		}
	},
	approvals: {
		collapsibleExists: isVisible('[data-test-id="article-approvers-collapsible"]'),
		openCollapsible: clickable('[data-test-id="article-approvers-collapsible"] .ui-accordion-header-trigger'),
		count: count('.article-approver'),
		rejectedVisible: isVisible('[data-test-id="rejected-hint"]'),
		viewComments: clickable('[data-test-id="rejected-hint"]'),
		comments: text('.ember-modal-body'),
		commentsModalExists: isVisible('.article-show-requested-edits-modal')
	},
	analytics: {
		propertiesCount: count('.article-analytics .article-property'),
		resetButtonExists: isVisible('[data-test-id="article-analytics-reset-button"]'),
		resetModalExists: isVisible('.article-reset-analytics-modal'),
		clickReset: clickable('[data-test-id="article-analytics-reset-button"]'),
		confirmReset: clickable('.article-reset-analytics-modal [data-test-id="modal-submit"]')
	},
	reordering: {
		articleFolderReorderModal: isVisible('[data-test-id="article-folder-reorder-modal"]'),
		list: collection('.dragSortList .dragSortItem', {
			text: text('.ember-alert')
		}),
		lib: { ...dragSortList({}), scope: '.dragSortList' },
		scrollList() {
			find('.infinity-loader').scrollIntoView();
		},
		listCount: count('.article-list .dragSortItem'),
		submit: clickable('.article-reorder-modal [data-test-id="modal-submit"]')
	},
	translateArticle: {
		exists: isVisible('[data-test-id="translate-article-from-table"]')
	},
	content: {
		title: text('[data-test-id="article-title"]'),
		content: text('[data-test-id="article-content"]'),
		hasContent: isVisible('[data-test-id="article-content"]'),
		hasAttachments: isVisible('[data-test-id="article-attachments"]'),
		attachments: collection('[data-test-id="article-attachments"] li', {
		  name: text()
		})
	},
	version: {
		listHeaderExists: isVisible('.article-versions-list-header'),
		listContainerExists: isVisible('.article-versions-list-container'),
		articleContentExists: isVisible('[data-test-id="article-content"]'),
		listLoaderExists: isVisible('.shimmer-loader'),
		listItems: collection('.version-list-item'),
		firstCardExists: isVisible('[data-test-id="version-1"]'),
		clickFirstVersion: clickable('[data-test-id="version-1"] .btn-version-link'),
		clickSecondVersion: clickable('[data-test-id="version-2"] .btn-version-link'),
		clickThirdVersion: clickable('[data-test-id="version-3"] .btn-version-link'),
		childVersionsExist: isVisible('.child-versions'),
		clickDraftToggle: clickable('.btn-draft-toggle'),
		clickDropdownTrigger: clickable('[data-test-id="dropdown-trigger"]'),
		statusName: text('.status-name-is-highlighted'),
		name: text('.avatar-name'),
		email: text('.avatar-email'),
		versionName: '.version-name',
		versionNameValue: value('.version-name'),
		isActive: hasClass('active-article-content', '[data-test-id="version-1"]'),
		backBtn: text('[data-test-id="goto-article-page"]'),
		languageContainerExists: isVisible('.lang-info-container'),
		languageContainerWithlangExists: isVisible('.lang-info-container .en'),
		languageText: text('.language-name'),
		clickRestoreBtn: clickable('[data-test-id="restore-modal-btn"]'),
		versionRestoreModalExists: isVisible('[data-test-id="version-restore-modal"]'),
		clickVersionRestoreModalSubmit: clickable('.ember-modal-dialog [data-test-id="modal-submit"]'),
		clickCopyLinkBtn: clickable('[data-test-id="copy-link-btn"]'),
		childVersions: {
			scope: '.child-versions',
			hasHideClass: hasClass('hide-child-versions'),
		},
		draftToggle: {
			scope: '.btn-draft-toggle',
			hasHideClass: hasClass('hide-toggle-btn'),
		}
	},
	table: {
		articleStatus: {
			reviewExpiredIconExists: isVisible('[data-test-id="article-review-expired-icon"]'),
			reviewExpiredIconHover: triggerable('mouseenter', '[data-test-id="article-review-expired-icon"]'),
			reviewExpiredTooltipExists: isVisible('.article-review-expired-tippy-wrap'),
		},
	},
	applicableToFilter: {
		scope: '[data-test-id="articles-clients-applicability"]',
		dropdownTrigger: {
			scope: '.ember-basic-dropdown-trigger',
		},
		filterMenu: {
			scope: '.applicable-to-filter-menu',
			options: collection('li .basic-dropdown-item'),
			applicableToFilterBackBtn: {
				scope: '.applicable-to-back-btn'
			},
			applicableToAutoComplete: {
				...createApplicableToFilterByPropertyName('applicableTo')
			},
			notApplicableToAutoComplete: {
				...createApplicableToFilterByPropertyName('notApplicableTo')
			},
		}
	}
});
