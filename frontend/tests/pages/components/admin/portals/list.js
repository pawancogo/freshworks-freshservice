import { collection, create, hasClass, fillable, triggerable } from 'ember-cli-page-object';
import { pageSideBar } from 'freshservice/tests/pages/components/app-components/side-bar';

export default create({
	portalsListPage: {
		scope: '.portals-list-page',
		pageSubheader: {
			scope: '.page-subheader',
			title: {
				scope: '[data-test-id="header-title"]',
			},
			addPortalBtn: {
				scope: '[data-test-id="add-portal-btn"]',
			},
			searchInput: {
				scope: '.portals-search-input',
				fill: fillable(),
				triggerKeyUp: triggerable('keyup')
			},
			searchClearBtn: {
				scope: '.search-clear'
			}
		},
		portalBanner: {
			scope: '.portal-designer-banner'
		},
		contentList: {
			scope: '.content-list',
			listItem: collection('.ui-list-item', {
				portalName: {
					scope: '.portal-name'
				},
				defaultTag: {
					scope: '.ember-badge-blue'
				},
				portalDesc: {
					scope: '.portal-description'
				},
				workspacesList: {
					scope: '.workspaces-list',
					firstName: {
						scope: '[data-test-id="workspace-first-name"]'
					},
					moreText: {
						scope: '[data-test-id="more-section"]'
					},
				},
                customizeBtn: {
                    scope: '.customize-btn'
                },
				tryNoCodeBtn: {
					scope: '[data-test-id="try-no-code-btn"]'
				},
				existingCustomizerBtn: {
					scope: '[data-test-id="existing-customizer-btn"]'
				},
				moreBtnContainer: {
					scope: '.btn-more-dots',
					trigger: {
						scope: '.ember-basic-dropdown-trigger'
					},
					viewPortalOption: {
						scope: '[data-test-id="view-portal"]'
					},
					editPortalOption: {
						scope: '[data-test-id="edit-portal"]'
					},
					deletePortalOption: {
						scope: '[data-test-id="delete-portal"]'
					}
				}
			}),
			pagination: {
				scope: '.pagination-wrapper',
				nextBtn: {
					scope: '[data-test-id="next-btn"]',
					isBtnDisabled: hasClass('pagination__link--disabled')
				},
				prevBtn: {
					scope: '[data-test-id="previous-btn"]',
					isBtnDisabled: hasClass('pagination__link--disabled')
				},
				paginationCount: {
					scope: '.pagination-count',
					dropdown: {
						scope: '.ember-basic-dropdown',
						trigger: {
							scope: '.ember-basic-dropdown-trigger'
						},
						contents: collection('[role="menuitem"]', {
							item: {
								scope: '.basic-dropdown-item'
							}
						})
					}
				}
			}
		},
		sideBar: {
			...pageSideBar,
		}
	},
	workspaceListModal: {
		scope: '.portal-workspaces-list',
		doneBtn: {
			scope: '[data-test-id="modal-submit"]'
		}
	},
	deleteModal: {
		scope: '.portal-delete',
		deleteBtn: {
			scope: '[data-test-id="modal-submit"]'
		}
	}
});
