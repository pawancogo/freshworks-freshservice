import { dragSortList } from 'freshservice/tests/pages/components/drag-sort-list';
import { clickable, clickOnText, fillable, create, isVisible, value, count, collection, text, visitable, hasClass, property, triggerable, isPresent } from 'ember-cli-page-object';

const SELECTORS = {
	FOLDERS_ENTRY     : '.folder-tile '
}

export default create({
	visitIndexPage: visitable('/solutions/categories/:category_id/folders/:folder_id'),
	numEntries	: count(SELECTORS.FOLDERS_ENTRY),
	newForm: {
		exists: isVisible('[data-test-id="folder-form"]'),
		// errors
		hasErrorName: isVisible('[data-test-field-name="name"] .form-field--errors'),
		hasErrorApproverIds: isVisible('[data-test-field-name="approvalSettings.approverIds"] .form-field--errors'),
		hasErrorApprovalType: isVisible('[data-test-field-name="approvalSettings.approvalType"] .form-field--errors'),
		hasErrorLocation: isVisible('[data-test-id="folder-loaction-field"] .form-field--errors'),
		// fields
		hasFieldName: isVisible('[data-test-field-name="name"] input'),
		hasFieldDescription: isVisible('[data-test-field-name="description"] textarea'),
		hasFieldCategoryId: isVisible('[data-test-field-name="categoryId"]'),
		hasFieldManageByGroupIds: isVisible('[data-test-field-name="manageByGroupIds"]'),
		hasFieldVisibility: isVisible('[data-test-field-name="visibility"]'),
		hasFieldWorkspaceIds: isVisible('[data-test-field-name="workspaceIds"]'),
		hasFieldDepartmentIds: isVisible('[data-test-field-name="departmentIds"]'),
		hasFieldGroupIds: isVisible('[data-test-field-name="groupIds"]'),
		hasCategoryList : isVisible('[data-test-id="folder-list"]'),
		hasLocationSubmitButton: isVisible('[data-test-id = "location-submit-button"]'),
		hasFieldRequesterGroupIds: isVisible('[data-test-field-name="requesterGroupIds"]'),
		hasFieldApproverIds: isVisible('[data-test-field-name="approvalSettings.approverIds"]'),
		hasFieldApprovalType: count('[data-test-field-name="approvalSettings.approvalType"]'),
		hasFolderLocationForm: isVisible('[data-test-id="folder-location-form"]'),
		hasLongBreadCrumbs: isVisible('.long-breadcrumbs'),
		hasEmptyStateImage: isVisible('.empty-state-for-solutions'),
		isFieldCategoryIdDisabled: isVisible('[data-test-field-name="categoryId"].disabled'),
		isFieldVisibilityDisabled: isVisible('[data-test-field-name="visibility"].disabled'),
		isFieldManageByGroupIdsDisabled: isVisible('[data-test-field-name="manageByGroupIds"].disabled'),
		locationInvalidError: isVisible('[data-test-id="folder-loaction-field"] .form-field--errors'),
		draftWsPreviewTooltip: isVisible('.draft-ws-info'),
		draftWsPreviewTooltipText: text('.draft-ws-info .info'),
		submitButtonText: text('[data-test-id = "location-submit-button"]'),
		// inputs
		fillSubLangFolderName: fillable('[data-test-field-name="translations.es.name"] input'),
		getSubLangFolderName: value('[data-test-field-name="translations.es.name"] input'),
		fillSubLangDescription: fillable('[data-test-field-name="translations.es.description"] textarea'),
		getSubLangDescription: value('[data-test-field-name="translations.es.description"] textarea'),
		fillName: fillable('[data-test-field-name="name"] input'),
		fillDescription: fillable('[data-test-field-name="description"] textarea'),
		getName: value('[data-test-field-name="name"] input'),
		getDescription: value('[data-test-field-name="description"] textarea'),
		//disabled
		folderLocationSubmitBtnDisabled: property('disabled','[data-test-id = "location-submit-button"]'),
		//collections
		breadcrumbItems: collection('.breadcrumb-item',{
			hasBreadcrumbValue: isVisible(this),
			getBreadcrumbValue: text(this),
			clickBreadcrumb: clickable(this),
		}),
		folderItems: collection('.folder-tile', {
			hasSubFolderName: isPresent(this),
			hasFolderName: isPresent(this),
			isHighlighted: hasClass('highlighted', this),
			dblClickFolderButton: triggerable('dblclick','[data-test-id="folder-location-name"]'),
			// get values
			getListedFolderName: text(this),
			hasViewFolderButton: isVisible('.folder-button'),
			hasCategoryIcon: isVisible('[data-test-id="folder-type-icon-solution-category"]'),
			hasFolderIcon: isVisible('[data-test-id="folder-type-icon-folder-blue"]'),
			viewFolderButton: clickable('.folder-button'),
		}),
		// buttons
		hasGoBackBtn: isVisible('[data-test-id="go-back-btn"]'),
		goBackAction: clickable('[data-test-id="go-back-btn"]'),
		folderLocationSubmitAction: clickable('[data-test-id = "location-submit-button"]'),
		folderTileButton: clickable('[data-test-id="folder-location-name"]'),
		save: clickable('[data-test-id="folder-form-submit"]'),
		cancel: clickable('[data-test-id="modal-cancel"]'),
		// form (checkbox, radio)
		addApproval: clickOnText('[data-test-field-name="hasApproval"] label'),
		selectApprovalTypeAll: clickable('[data-test-field-name="approvalSettings.approvalType"] [value="1"]'),
		selectApprovalTypeAny: clickable('[data-test-field-name="approvalSettings.approvalType"] [value="4"]'),
		applicableToField: {
			scope: '[data-test-field-name="applicableTo"]',
			label: {
				scope: '.control-label.form-field--label'
			},
			options: collection('.radio-field', {
				input: {
					scope: 'input[type="radio"]',
					checked: property('checked')
				},
				label: {
					scope: '.form-field--label '
				},
			}),
		},
		specificClientsField: {
			scope: '.folder-clients-autocomplete',
			label: {
				scope: '.form-field--label'
			},
			dropdown: {
				scope: '.ember-basic-dropdown',
				input: {
					scope: '.ember-basic-dropdown-trigger input',
				},
				selectedOption: {
					scope: '.selected-workspace-option',
				},
				options: {
					scope: '.ember-power-select-options',
					list: collection('.ember-power-select-option')
				},
				selectedOptions: {
					scope: '.ember-power-select-multiple-options',
					list: collection('.ember-power-select-multiple-option', {
						removeBtn: {
							scope: '.ember-power-select-multiple-remove-btn',
						}
					})
				}
			},
		},
		contactGroupsField: {
			scope: '[data-test-field-name="requesterGroupIds"]',
			label: {
				scope: '.form-field--label'
			},
			dropdown: {
				scope: '.ember-basic-dropdown',
				input: {
					scope: '.ember-basic-dropdown-trigger input',
				},
				selectedOption: {
					scope: '.selected-workspace-option',
				},
				options: {
					scope: '.ember-power-select-options',
					list: collection('.ember-power-select-option')
				},
				selectedOptions: {
					scope: '.ember-power-select-multiple-options',
					list: collection('.ember-power-select-multiple-option', {
						removeBtn: {
							scope: '.ember-power-select-multiple-remove-btn',
						}
					})
				}
			},
		},
		visibilityField: {
			scope: '[data-test-field-name="visibility"]',
			label: {
				scope: '.form-field--label'
			},
			dropdown: {
				scope: '.ember-basic-dropdown',
				trigger: {
					scope: '.ember-power-select-trigger'
				},
				selectedOption: {
					scope: '.ember-power-select-selected-item'
				},
				options: {
					scope: '.ember-power-select-options',
					list: collection('.ember-power-select-option', {
						isSelected: hasClass('is-selected', this),
						isHighlighted: hasClass('is-highlighted', this),
						getOptionValue: text(this),
						clickOption: clickable(this),
					})
				}
			}
		}
	},
	folderList:collection('[data-test-id="category-folders"]',{
		clickFolder: clickable(this),
		folderName: text(this),
	}),
	folderActions:{
		folderReorder: isVisible('[data-test-id = "folder-reorder-link"]'),
		articleReorder: isVisible('[data-test-id = "article-reorder-link"]')
  },
	folderMeta:{
		folderVisibilityValue: text('[data-test-id="folder-visibility"]'),
		metaVisibility: {
			scope: '.folder-meta-container [data-test-id="meta-visibility"]',
			label: {
				scope: '.meta-label'
			},
			value: {
				scope: '.meta-value'
			}
		}
	},
	locationField: {
		selectedLocationButton: isVisible('[data-test-id="selected-location-button"]'),
		chooseLocationButton: isVisible('[data-test-id="choose-location-button"]'),
		getFolderLocationValue: text('[data-test-id="selected-location-button"]'),
		updateLocationValue: clickable('[data-test-id="selected-location-button"]'),
		clickFolderLocationBtn: clickable('[data-test-id="choose-location-button"]'),
	},
	articleLocationFields:{
		hasArticleLocationField: isVisible('[data-test-id="folder-loaction-field"]'),
	},
	actions: {
		exists: isVisible('.folder-actions'),
		itemsCount: count('.folder-actions .ember-basic-dropdown-content li'),
		deleteModal: {
			confirmName: fillable('[data-test-field-name="delete-folder-confirm-input"] input'),
			invalidName: count('.folder-name-validation .form-field--errors'),
			exists: isVisible('.folder-delete-confirm-modal'),
			submit: clickable('.folder-delete-confirm-modal [data-test-id="modal-submit"]'),
			cancel: clickable('.folder-delete-confirm-modal [data-test-id="modal-cancel"]')
		}
	},
	reordering: {
		lib: { ...dragSortList({}, '.drag-handle'), scope: '.dragSortList' },
		list: collection('.folder-list .dragSortItem', {
			text: text('.folder-title'),
			dragHandle: {
				scope: '.handle',
			}
		}),
		compareList(orginalList, sortedList) {
			return JSON.stringify(orginalList) === JSON.stringify(sortedList);
		}
	}
});
