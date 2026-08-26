/**
 * MODULE : SERVICE CATALOG
 */

var POLLING_INITIAL_INTERVAL = 10000;       // 10 seconds
var POLLING_MAX_INTERVAL = 300000;          // 5 minutes
var POLLING_MAX_TOTAL_TIME = 1800000;       // 30 minutes

var ACTIONS = {
  create: 0,
  update: 1,
  delete: 2
};

var CatalogUtils = function () {
  var initState = {};
  var hierarchyDetails = {};
  var modalSelector;
  var lastSelectedCategoryId = null;

  /**
   * Helper function to add/update applicable_to_workspace_id in URLs
   * @param {string} url - The URL to modify
   * @param {string} workspaceId - The workspace ID to add/update
   * @returns {string} - The modified URL
   */
  function addWorkspaceIdToUrl(url, workspaceId) {
    if (!url) return url;
    const urlObj = new URL(url, window.location.origin);
    
    if (workspaceId) {
      urlObj.searchParams.set('applicable_to_workspace_id', workspaceId);
    } else {
      urlObj.searchParams.delete('applicable_to_workspace_id');
    }
    return urlObj.pathname + urlObj.search;
  }

  /**
   * Helper function to get current workspace ID
   * @returns {string} - The current workspace ID
   */
  function getCurrentWorkspaceId() {
    return initState.currentWorkspaceId || WorkspaceStrategiesUtils.GLOBAL_WORKSPACE_ID;
  }

  /**
   * Update the current workspace ID
   * @param {string} workspaceId - The new workspace ID
   */
  function updateCurrentWorkspaceId(workspaceId) {
    initState.currentWorkspaceId = workspaceId;
    hierarchyDetails.selectedWorkspaceId = parseInt(workspaceId);
  }

  /**
   * Initialize the catalog utils functions
   * @param {Object} catalogObjects 
   */
  function init(catalogObjects) {
    initState = catalogObjects;
    hierarchyDetails = initState.hierarchyDetails;
    if (initState.isCategoryHierarchyAllowed) _fetchMainCategoriesList();
    _addCatalogEvents()
    if(catalogObjects.previewObj && catalogObjects.previewObj.inPreviewMode) {
      _fetchSupportedLanguage();
      _addEventsInPreview();
      _handleStyling();
    }
  }
  
  function _handleStyling() {
    var rtlLanguages = ['ar', 'he'];
    var queryParams = new URLSearchParams(window.location.search);
    var selectedlang = queryParams.get('language');
    var dir = rtlLanguages.includes(selectedlang) ? 'rtl' : 'ltr';
    jQuery(".category-items-container.with-preview-mode").attr('dir', dir);
  }
  
  function _fetchSupportedLanguage() {
    var queryParams = new URLSearchParams(window.location.search);
    var selectedlang = queryParams.get('language');
    privateApiAjax({
      url: API_V2_PATH + "/languages?supported=true",
      type: "get",
      success: function (response) {
          var languages = response.languages;
          var supporttedLanguages = languages.map(lang => {
              return {
                id: lang.id,
                text: lang.value + ' (' + lang.id.capitalize() + ')'
              }
          });
          jQuery('#supported-language-dropdown').select2({
            data: supporttedLanguages,
            minimumResultsForSearch: -1,
          });
          jQuery('#supported-language-dropdown').select2('val', selectedlang);
      },
      error: function () {
        ItilUtil.showToastr(I18n.t('js_translations.common.something_went_wrong'), 'error');
      },
    });
  }
  
  function _addEventsInPreview() {
    jQuery("#supported-language-dropdown").on("change", function(e) {
      window.location = "/ws/" + initState.previewObj.wsId  + "/catalog/items?preview=true&language=" + e.target.value;
    })
  }

  /**
   * Attach the event listeners to the required controls in service catalog page.
   */
  function _addCatalogEvents() {
    var category_id = "all";
    var serviceCatalog = jQuery('.admin-page.service-catalog');
    var selectFilter = jQuery('#select_filter li a');
    var categories = jQuery('#categories li a');
    var $this,allUsersId;

    if (!initState.isCategoryHierarchyAllowed) {
      categories.click(function () {
          jQuery('#catalog_items_container table').removeClass('search-results');
          category_id = jQuery(this).data('item');
          jQuery('#category_edit_btn').click(function () {
            _openCategory(category_id);
          }).show();
          jQuery('#category_title').text(jQuery(this).text());
          jQuery('#item_new_btn').attr('href', initState.newItemPath + "?category_id=" + category_id)
          _globalCatalogActions(jQuery(this), category_id);
      });

      categories.click(function () {
        var categoryTitle = jQuery('#category_title');
        jQuery(this).parents("li").siblings().removeClass('active');
        jQuery(this).parents("li").addClass('active');
        jQuery('#select_filter').hide();
        categoryTitle.parent().removeClass('open');
        _selectionChange();
        if (jQuery(this).data('item') !== 'all') {
          jQuery('#category_edit_btn').show();
          categoryTitle.removeAttr('data-toggle');
        }
        else {
          jQuery('#category_edit_btn').hide();
          categoryTitle.html(jQuery(this).text() + " <span class='ficon-caret-down'></span>");
          categoryTitle.attr('data-toggle', 'dropdown');
        }
        _setCategoryEdit(jQuery(this));
      });

      categories.on("click", function () {
        jQuery('#catalog_search').val('');
        jQuery('#catalog_items_container').html('<div class=\"loading-box\" />');
        var url = jQuery(this).data("url");
        
        if (initState.isSharedCatalog && initState.currentWorkspaceId) {
          url = addWorkspaceIdToUrl(url, getCurrentWorkspaceId());
        }
        
        ajaxHelper({
          url: url,
          type: 'GET',
          success: function (data) {
            jQuery("#catalog_items_container").html(data);
            jQuery('#catalog_items_container .add-items').attr('href', initState.newItemPath + "?category_id=" + category_id)
          },
          error: function (err) {
            console.error(err);
          },
          asynchronous: true
        });
      });
    }

    jQuery("#service_category_reorder_button").on("click", function () {
      jQuery(".catalog-sidebar > .title").hide();
    });

    jQuery("#service_category_sort_cancel").on('click', function () {
      jQuery(".catalog-sidebar > .title").show();
    });

    jQuery("#catalog_search").on('keyup', function (e) {
      category_id = jQuery('#categories li.active a').data('item') || 'all';
      if (e.keyCode == 13) {
        search_string = jQuery('#catalog_search').val();
        var obj = null;
        var item_visible = null;
        var value = jQuery('#category_title').text().trim();
        if (value == initState.visibilityPublished) {
          item_visible = initState.published;
        }
        else if (value == initState.visibilityDrafts) {
          item_visible = initState.drafts;
        }
        obj = {
          search_term: search_string,
          page: 1
        };
        if (category_id === 'all') {
          obj['item_visibility'] = item_visible;
        }
        else {
          obj['category_id'] = category_id;
        }
        
        if (initState.isSharedCatalog && initState.currentWorkspaceId) {
          obj['workspace_id'] = getCurrentWorkspaceId();
        }
        
        ajaxHelper({
          url: initState.searchPath,
          type: "GET",
          success: function (data) {
            jQuery('#catalog_items_container').html(data);
            if (jQuery('#take_to_index_crs').length == 0) {
              jQuery('#catalog_search').after("<i class='icon-close2' id='take_to_index_crs'></i>");
            }
            if (initState.isCategoryHierarchyAllowed) {
              var hasSubCategory = jQuery('#categories li.active').data('has-sub-category');

              // Show/hide the note accordingly for empty catalog list
              jQuery('.empty-catalog-list .no-items-note').toggle(hasSubCategory);
              handleSubcategoryButtonState();
            }
          },
          error: function () {
            ItilUtil.showToastr(I18n.t('js_translations.common.something_went_wrong'), 'error');
          },
          data: obj,
          beforeSend: function (e) {
            loading_box("#catalog_items_container");
          }
        });
      }
    });

    //Page switch icons above the top of the service catalog table
    serviceCatalog.off('.catalogs').on('click.catalogs', '#page-left', function () {
      jQuery('.pjax-pagination ul li a[rel="prev"]').first().trigger('click');
    });

    serviceCatalog.on('click.catalogs', '#page-right', function () {
      jQuery('.pjax-pagination ul li a[rel="next"]').first().trigger('click');
    });

    //New category creation
    serviceCatalog.on('submit.catalogs', '#new-category-modal #category-form', function () {
      return _updateOrDeleteOperation(0, jQuery('#new-category-modal #category-name').val());
    });

    //Editing existing category
    serviceCatalog.on('submit.catalogs', '#edit-category-modal #category-form', function () {
      return _updateOrDeleteOperation(1, jQuery('#edit-category-modal #category-name').val());
    });

    //Opens Delete Confirmation Modal
    serviceCatalog.on('click.catalogs', '#category-delete', function () {
      var deleteCategoryName = jQuery('#edit-category-modal #category-name').val();
      var categoryId = jQuery('#categories li.active a').data('item');
      jQuery((categoryId ? '#edit-' : '#new-') + 'category-modal-cancel').trigger('click');
      ItilUtil.createConfirmModal({
        title: I18n.t('js_translations.catalog.categories.delete_category'),
        content: "<div class='catalog-delete-confirm'>" + I18n.t('js_translations.catalog.categories.delete_popup', { name: jQuery('#edit-category-modal #category-name').val().fs_escapeHTML() }) + "</div>",
        submitClass: 'btn btn-danger',
        confirmCallback: function () {
          return _updateOrDeleteOperation(2, deleteCategoryName);
        },
        backdrop: "static",
        rel: 'freshdialog',
        submit_label: initState.confirmDelete,
        close_label: initState.confirmCancel
      });
    });

    //Opens the Category Creation Modal
    jQuery('.service-category-new').click(function () {
      _openCategory();
    });

    //Provides tick icon to the first(All service) item in the dropdown
    selectFilter.first().addClass('ficon-tickmark item-selection').attr('data-prev', true);

    serviceCatalog.on('click.catalogs', '#take_to_index_crs', function () {
      category_id = "all";
      if (initState.isCategoryHierarchyAllowed) {
        jQuery('#categories li.active').removeClass('active');
      } else {
        jQuery('#categories li').siblings().removeClass('active');
      }
      jQuery('#category-all').addClass('active');
      jQuery('#category_title').html(initState.title + " <span class='ficon-caret-down'></span>");
      jQuery("#catalog_search").val('');
      jQuery('#category-desc').text(jQuery('#category-all span a').data('desc'));
      jQuery("#take_to_index_crs").remove();
      jQuery("#take_to_index").trigger('click');
      jQuery('#category_edit_btn').hide();
      _selectionChange();
      if (jQuery('#category_title').attr("data-toggle") == undefined)
        jQuery('#category_title').attr("data-toggle", "dropdown").css('cursor', 'pointer');
      lastSelectedCategoryId = null; // MultiLevel - Reset last selected category ID
    });

    selectFilter.click(function () {
      jQuery('#category_title').html("" + jQuery(this).text() + " <span class='ficon-caret-down'></span>");
      _selectionChange.call(this);
    });

    jQuery('#items-select-all').on('change.catalogs', function () {
      var isChecked = jQuery(this).is(":checked");
      jQuery('input[name="catalog-input-check"]').each(function () {
        jQuery(this).prop("checked", isChecked);
      });
      jQuery('input[name="catalog-input-check"]').trigger('change');
    });

    // Clear body content once the modal is hidden
    serviceCatalog.on('hidden.catalogs', '.modal', function() {
      jQuery(this).find('.modal-body, .catalog-count').html('');
    });

    // Set html content once the modal is open for bulk operations
    serviceCatalog.on('shown.catalogs', '#change-status-modal.modal, #move-category-modal.modal, #items-requester-visibility-modal.modal, #items-agent-visibility-modal.modal, #items-client-applicability-add-modal.modal, #items-client-applicability-remove-modal.modal, #applicable-workspaces-modal.modal', function () {
      switch(jQuery(this).attr('id')) {
        case 'change-status-modal':
          const statusList = [,
            {
              id: 'drafts',
              value: '1',
              name: I18n.t('js_translations.sandbox.change_lifecycle.draft'),
              checked: true
            },
            {
              id: 'published',
              value: '2',
              name: I18n.t('js_translations.sandbox.change_lifecycle.published'),
            }
          ];

          jQuery('#change-status-modal-content').html(
            HBSUtils.getTemplate('service_catalog/status')({
              status: statusList,
              draftWsInfo: I18n.t('js_translations.catalog.categories.draft_ws_publish_info', { workspace: initState.workspaceName }),
            })
          );

          jQuery('#change-status-modal-content').on('change', 'input[name="catalog-status"]', function () {
            let selectedValue = jQuery(this).val();
            let isPublishChecked = selectedValue === '2';
            let showBanner = initState.isDraftWorkspace && isPublishChecked
            if (showBanner) {
              document.querySelector('.draft-ws-warning').removeClassName('hide')
            } else {
              document.querySelector('.draft-ws-warning').addClassName('hide')
            }
          });
          break;
        case 'items-requester-visibility-modal':
            jQuery('#items-requester-visibility-modal-content').html(
              HBSUtils.getTemplate('service_catalog/visibility')(
                {
                  visibilityTypeOpts: initState.visibilityObj.requesterVisibilityTypeOptions,
                  groupOptionsTag: initState.visibilityObj.requesterGrpsOptionsTag,
                  operations: initState.visibilityObj.visibilityOperationTypes,
                  userType: 'requester'
                }
              )
            );
            performAfterVisibilityModal(initState.visibilityObj.requesterGrpPlaceholder);
            performAfterVisibilityModalWs(initState.visibilityObj.wsPlaceholder);
            break;
        case 'items-agent-visibility-modal':
            jQuery('#items-agent-visibility-modal-content').html(
              HBSUtils.getTemplate('service_catalog/visibility')(
                {
                  visibilityTypeOpts: initState.visibilityObj.agentVisibilityTypeOptions,
                  groupOptionsTag: initState.visibilityObj.agentGrpsOptionsTag,
                  wsOptionsTag: initState.visibilityObj.agentWsOptionsTag,
                  operations: initState.visibilityObj.visibilityOperationTypes,
                  userType: 'agent'
                }
              )
            );
            performAfterVisibilityModal(initState.visibilityObj.agentGrpPlaceholder);
            performAfterVisibilityModalWs(initState.visibilityObj.wsPlaceholder);
            break;
        case 'items-client-applicability-add-modal':
            initClientApplicabilityModal({
              modalId: 'items-client-applicability-add-modal',
              templateName: 'service_catalog/add_clients',
              submitBtnId: 'items-client-applicability-add-modal-submit',
              confirmContainer: '#all-clients-confirmation'
            });
            break;
        case 'items-client-applicability-remove-modal':
            initClientApplicabilityModal({
              modalId: 'items-client-applicability-remove-modal',
              templateName: 'service_catalog/remove_clients',
              submitBtnId: 'items-client-applicability-remove-modal-submit'
            });
            break;
        case 'applicable-workspaces-modal':
            var $source = jQuery(this).data('source');
            MSP_UTILS.initApplicableWorkspacesModal({
              modalId: 'applicable-workspaces-modal',
              itemId: $source.data('item-id'),
              itemName: $source.data('item-name'),
              totalClients: $source.data('total-clients')
            });
            jQuery('#applicable-workspaces-modal .modal-footer [data-dismiss="modal"]').hide();
            
            var $submitBtn = jQuery('#applicable-workspaces-modal-submit');
            $submitBtn.removeAttr('href').attr('data-action', 'close');
            break;
        default:
            var options = {
              moveToCategory: I18n.t('js_translations.default_field_labels.Category'),
              optionsTag: initState.categoryOptionsTag,
              isCategoryHierarchyAllowed: initState.isCategoryHierarchyAllowed,
              isShowBanner: initState.isSharedCatalog
            };
            if (initState.isCategoryHierarchyAllowed) {
              // Get the active category's <li>
              var $li = jQuery('#categories li.active');
              var categoryId = $li.data('id');
              var categoryName = $li.find('> .category-item-container .category-item-name').text().trim();
              options.category = {
                id: categoryId || '',
                name: categoryName || '',
              };
            }
            jQuery('#move-category-modal-content').html(
              HBSUtils.getTemplate('service_catalog/move_category')(options)
            );
            if (initState.isCategoryHierarchyAllowed) {
              var handleAutoSelectFirstCategory = function(options) {
                // Auto-select the first option after Select2 is initialized only for All Service Items
                if (!categoryId && options && options.length > 0) {
                  var $categorySelect = jQuery('#category-select');
                  $categorySelect.data('id', options[0].id);
                  $categorySelect.select2('val', options[0].id);
                }
              }
              fetchAllCategoriesList(null, jQuery('#category-select'), handleAutoSelectFirstCategory);
            } else {
              jQuery('#category-select').select2({
                placeholder: I18n.t('js_translations.select')
              }).addClass('category-options');
            }
      }

      setTimeout(function() {
        ItilUtil.redefineWsSelect2("#visibility-select-workspaces");
      }, 0);

      var itemsCount = jQuery('input[name="catalog-input-check"]:checked').length;
      var itemsSelectedTranslationKey = 'js_translations.sandbox.service_catalog.catalog/item.items_selected';
      if (initState.isCategoryHierarchyAllowed) {
        itemsSelectedTranslationKey = itemsCount > 1 ? 'js_translations.catalog.multi_level.multiple_items_selected' : 'js_translations.catalog.multi_level.one_item_selected';
      }
      jQuery('.catalog-count').html(I18n.t(itemsSelectedTranslationKey, { count: itemsCount }));
    });

    //Add to or Replace Groups container should be hidden based on group visibility.
    serviceCatalog.on('change.catalogs', '#visibility-type-select', function () {
      $this = jQuery(this);

      if ($this.data('user-type') == 'requester') {
        var isAllReq = $this.find('option:selected').val() === initState.visibilityObj.allRequestersId;

        jQuery('#visibility-select-groups, .operations-container').toggleClass('hide', isAllReq);
        jQuery('#visibility-select-workspaces').toggleClass('hide', true);
      } else {
        var isAllAgent = $this.find('option:selected').val() === initState.visibilityObj.allAgentsId;
        var isWsAgent = $this.find('option:selected').val() === initState.visibilityObj.agentWsVisibilityId;

        if (isAllAgent) {
          jQuery('#visibility-select-groups, #visibility-select-workspaces, .operations-container').toggleClass('hide', true);
        } else if (isWsAgent) {
          jQuery('#visibility-select-workspaces, .operations-container').toggleClass('hide', false);
          jQuery('#visibility-select-groups').toggleClass('hide', true);
        } else {
          jQuery('#visibility-select-groups, .operations-container').toggleClass('hide', false);
          jQuery('#visibility-select-workspaces').toggleClass('hide', true);
        }
      }

      visbilityError(false);
      wsVisbilityError(false);
    });

    serviceCatalog.on('click.catalogs', '.applicable-workspaces-modal .modal-footer, #applicable-workspaces-modal-submit', function (e) {
      e.preventDefault();
      e.stopPropagation();
            
      var $modal = jQuery(this).closest('.modal');
      var $backdrop = jQuery('.modal-backdrop');
      
      $modal.removeClass('fade');
      $modal.modal('hide');
      $backdrop.remove();
      
      return false;
    });

    //Bulk Operations execution
    serviceCatalog.on('click.catalogs', '#change-status-modal-submit, #items-agent-visibility-modal-submit, #items-requester-visibility-modal-submit, #move-category-modal-submit, #items-client-applicability-add-modal-submit, #items-client-applicability-remove-modal-submit', function () {
      var mapValue;
      var selectedItems = _getSelectedItems();
      switch(jQuery(this).attr('id')) {
        case 'change-status-modal-submit': 
            mapValue = _getBulkChangeStatusData(selectedItems);
            break;
        case 'move-category-modal-submit': 
            mapValue = _getBulkMoveToCategoryData(selectedItems);
            break;
        case 'items-requester-visibility-modal-submit': 
        case 'items-agent-visibility-modal-submit': 
            mapValue = _getBulkChangeVisibilityData(selectedItems);
            break;
        case 'items-client-applicability-add-modal-submit':
            mapValue = _getBulkClientApplicabilityData(selectedItems, 'add');
            break;
        case 'items-client-applicability-remove-modal-submit':
            mapValue = _getBulkClientApplicabilityData(selectedItems, 'remove');
            break;
      }
      if (mapValue) {
        ajaxHelper({
          url: initState.bulkUpdatePath,
          type: 'PUT',
          success: function () {
            window.location.reload();
          },
          error: function () {
            window.location.reload();
          },
          data: ItilUtil.jsonStringifyWrapper(mapValue),
          contentType: 'application/json'
        });
        jQuery(this).attr("disabled", true);
      }
    });

    serviceCatalog.on('click.catalogs', '#item-delete', function () {
      ItilUtil.createConfirmModal({
        title: I18n.t('js_translations.catalog.items.delete_service_item'),
        submitClass: 'btn btn-danger',
        content: "<div class='catalog-delete-confirm'>" + I18n.t('js_translations.catalog.items.delete_confirm_message', { count: jQuery('input[name="catalog-input-check"]:checked').length }) + "</div>",
        confirmCallback: bulkDelete,
        backdrop: "static",
        rel: 'freshdialog',
        submit_label: initState.confirmDelete,
        close_label: initState.confirmCancel
      });
    });
  }

  /**
   * Show workspace name, status in global service catalog
  * */
  function _globalCatalogActions(el, categoryId) {
    jQuery('#category-details').hide();
    jQuery('#category-desc').show();
    if(initState.globalCatalog && categoryId !== 'all') {
      jQuery('#category-desc').hide();
      jQuery('#category-details').show();
      jQuery('#category-workspace-name').text(el.data('categoryWorkspace'));
      el.data('categoryWorkspaceStatus') === 0 ? jQuery('#category-workspace-draft').addClass('show') : jQuery('#category-workspace-draft').removeClass('show');
    }
  }

  /**
   * Bulk Deletion of Service Items
   */
  function bulkDelete() {
    ajaxHelper({
      url: initState.bulkDeletePath,
      type: "POST",
      success: function () {
        window.location.reload();
      },
      error: function () {
        ItilUtil.showToastr(I18n.t('js_translations.common.something_went_wrong'), 'error');
      },
      data: _getBulkDeleteData()
    });
  }

  /**
   * Handles (Adding and Removing tick icon) selected status of Service Items in the dropdown.
   */
  function _selectionChange() {
    var visibilityElement = !(this instanceof Window) ? jQuery(this) : jQuery('#select_filter li a').first();
    jQuery('#select_filter li a[data-prev]').removeClass('ficon-tickmark item-selection').removeAttr('data-prev');
    visibilityElement.addClass('ficon-tickmark item-selection').attr('data-prev', true);
  }

  /**
   * It is responsible for create, edit and delete service category.
   * operation === 0, CREATION
   * operation === 1, UPDATION
   * operation === 2, DELETION
   * @param {number} operation
   */
  function _updateOrDeleteOperation(operation, categoryName) {
    var category = (operation > 0) && jQuery('#categories li.active a').data('item');
    var categoryId = (category && category !== 'all') ? category : undefined;
    var isDelete = operation === 2;
    ajaxHelper({
      url: initState.categoriesPath + (categoryId ? ('/' + categoryId) : ''),
      type: categoryId ? (isDelete ? 'DELETE' : 'PUT') : 'POST',
      success: function () {
        window.location.reload();
      },
      error: function (error) {
        _.each(JSON.parse(error.responseText), function (value, key) {
          ItilUtil.showToastr(((categoryName.length > 255) ? (key === 'name' ? I18n.t('js_translations.sandbox.service_catalog.catalog/category.name') : I18n.t('js_translations.sandbox.service_catalog.catalog/category.description')) : ('<b>' + categoryName.fs_escapeHTML() + '</b>')) + ' ' + value, 'warning');
        });
      },
      data: isDelete ? {} : {
        catalog_category: {
          name: categoryName,
          description: (categoryId) ? jQuery('#edit-category-modal #category-description').val() : jQuery('#new-category-modal #category-description').val()
        }
      }
    });
    return false;
  }

  /**
   * Opens Modal for creating new category or editing existing category.
   * @param {string} categoryId 
   */
  function _openCategory(categoryId) {
    ajaxHelper({
      url: categoryId ? initState.categoriesPath + '/' + categoryId + '/edit' : initState.categoriesPath + '/new',
      type: "GET",
      success: function (data) {
        jQuery((categoryId ? '#edit-' : '#new-') + 'category-modal-content').html(data);
      },
      error: function () {
        ItilUtil.showToastr(I18n.t('js_translations.common.something_went_wrong'), 'error');
      }
    });
  }

  /**
   * Helper function executes ajax request with the given options. 
   * @param {Object} options 
   */
  function ajaxHelper(options) {
    jQuery.ajax(options);
  }

  /**
   * Function returns the request body data for bulk items deletion
   * @returns {Object}
   */
  function _getBulkDeleteData() {
    return {
      ids: _getSelectedItems()
    };
  }

  /**
   * Function returns the request body data for bulk operation move to category
   * @returns {Object}
   */
  function _getBulkMoveToCategoryData(selectedIds) {
    var categoryId = jQuery('#category-select :selected').val();
    if (initState.isCategoryHierarchyAllowed) {
      categoryId = jQuery('#category-select').select2('data').id;
    }
    return {
      ids: selectedIds,
      catalog_item: {
        category_id: categoryId
      }
    }
  }

  /**
   * Function returns the request body data for bulk operation change status
   * @returns {Object}
   */
  function _getBulkChangeStatusData(selectedIds) {
    return {
      ids: selectedIds,
      catalog_item: {
        visibility: jQuery('input[name="catalog-status"]:checked').val()
      }
    }
  }

  /**
   * Function returns the request body data for bulk operation change visibility
   * @returns {Object}
   */
  function _getBulkChangeVisibilityData(selectedIds) {
    var visibilityTypeEle = jQuery('#visibility-type-select');
    var visibilityTypeSelected = visibilityTypeEle.find('option:selected').val();
    var returnObj = {}, isAppend;

    if (visibilityTypeEle.data('user-type') == 'requester') {
      if (visibilityTypeSelected == initState.visibilityObj.requesterGrpVisibilityId) {
        var selReqGrpIds = jQuery('#visibility-select-groups').val();
        isAppend = (jQuery('input[name="visibility-operation"]:checked').val() == initState.visibilityObj.appendGrps);

        if (selReqGrpIds) {
          jQuery.extend(
            returnObj,
            {
              user_type: 'requester',
              ids: selectedIds,
              append: isAppend,
              catalog_item: {
                group_visibility: initState.visibilityObj.requesterGrpVisibilityId,
                requester_group_visibilities: {
                  'group_id': selReqGrpIds
                }
              }
            }
          );
        } else {
          visbilityError(true);
          wsVisbilityError(false);
          return null;
        }
      } else {
        jQuery.extend(
          returnObj,
          {
            user_type: 'requester',
            ids: selectedIds,
            catalog_item: {
              group_visibility: initState.visibilityObj.allRequestersId,
              requester_group_visibilities: {}
            }
          }
        );
      }
    } else {
      var allAgentsId = initState.visibilityObj.allAgentsId;
      var grpVisibilityId = initState.visibilityObj.agentGrpVisibilityId;

      hasGrps = (visibilityTypeSelected == grpVisibilityId);
      isAllAgents = (visibilityTypeSelected == allAgentsId);
      
      if (isAllAgents) {
        jQuery.extend(
          returnObj,
          {
            user_type: 'agent',
            ids: selectedIds,
            catalog_item: {
              agent_group_visibility: allAgentsId,
              agent_group_visibilities: {}
            }
          }
        );
      } else {
        isAppend = (jQuery('input[name="visibility-operation"]:checked').val() == initState.visibilityObj.appendGrps);
        if (hasGrps) {
          var selAgentGrpIds = jQuery('#visibility-select-groups').val();

          if (selAgentGrpIds) {
            jQuery.extend(
              returnObj,
              {
                user_type: 'agent',
                ids: selectedIds,
                append: isAppend,
                catalog_item: {
                  agent_group_visibility: initState.visibilityObj.agentGrpVisibilityId,
                  agent_group_visibilities: {
                    'group_id': selAgentGrpIds
                  }
                }
              }
            );
          } else {
            visbilityError(true);
            wsVisbilityError(false);
            return null;
          }
        } else {
          var selAgentWsIds = jQuery('#visibility-select-workspaces').val();

          if (selAgentWsIds) {
            jQuery.extend(
              returnObj,
              {
                user_type: 'agent',
                ids: selectedIds,
                append: isAppend,
                catalog_item: {
                  agent_group_visibility: initState.visibilityObj.agentWsVisibilityId,
                  agent_workspace_visibilities: {
                    'group_id': selAgentWsIds
                  }
                }
              }
            );
          } else {
            visbilityError(false);
            wsVisbilityError(true);
            return null;
          }
        }
      }
    }

    return returnObj;
  }

  /**
  * Function after visibility modal opens
  */
  function performAfterVisibilityModal(placeholderText) {
    visbilityError(false);

    jQuery('#visibility-select-groups')
      .select2({placeholder: placeholderText})
      .addClass('group-options');

    jQuery('#visibility-select-groups, .operations-container').addClass('hide');
  }

  function performAfterVisibilityModalWs(placeholderText) {
    wsVisbilityError(false);

    jQuery('#visibility-select-workspaces')
      .select2({placeholder: placeholderText})
      .addClass('group-options');

    jQuery('#visibility-select-workspaces, .operations-container').addClass('hide');
  }

  /** 
  * Add error to visibility bulk modal
  */
  function visbilityError(_show){
    jQuery('#visibility-select-groups-error').toggleClass('hide',!_show);
    jQuery('.visible-group.groups').toggleClass('error',_show);
  }

  function wsVisbilityError(_show) {
    jQuery('#visibility-select-workspaces-error').toggleClass('hide', !_show);
    jQuery('.visible-group.workspaces').toggleClass('error', _show);
  }

  /**
   * Function returns the selected items for bulk operations
   * @returns {Object}
   */
  function _getSelectedItems() {
    return _.map(jQuery('input[name="catalog-input-check"]:checked'), function (element) {
      return parseInt(jQuery(element).closest('tr').data('id'));
    });
  }

  function _setCategoryEdit(el) {
    const editBtn = jQuery('#category_edit_btn');
    const workspaceList = editBtn.data('userWorkspaces');
    if(workspaceList && workspaceList.length > 0) {
      const categoryWorkspaceId = el.data('categoryWorkspaceId');
      workspaceList.indexOf(categoryWorkspaceId) > -1 ? editBtn.show() : editBtn.hide();
    }
  }

  // Fetch the categories list
  function _fetchMainCategoriesList() {
    // isSharedCatalog will be true for MSP mode and false for ITSM mode
    var endPoint = '/catalog/categories?category_hierarchy=true';
    var baseUrl = hierarchyDetails.workspaceGlobal && !initState.isSharedCatalog ? `/admin${endPoint}` : endPoint;
    var url = ESM_UTILS.url_generator(hierarchyDetails.wsId, baseUrl);
    
    if (initState.isSharedCatalog && initState.currentWorkspaceId) {
      url = addWorkspaceIdToUrl(url, getCurrentWorkspaceId());
    }
    
    ajaxHelper({
      url,
      type: "get",
      success: function (response) {
        renderCategoriesList(response);
      },
      error: function (error) {
       ItilUtil.showToastr(I18n.t('js_translations.common.something_went_wrong'), 'error');
      }
    });
  }

  // Render the categories list in the multi-level sidebar
  function renderCategoriesList(categoriesList) {
    var transformedCategories = transformCategoriesList(categoriesList, {
      inPreviewMode: hierarchyDetails.inPreviewMode,
      categoryContext: hierarchyDetails.categoryContext,
      workspaces: hierarchyDetails.workspaces,
      workspaceGlobal: hierarchyDetails.workspaceGlobal,
      allItemsUrl: hierarchyDetails.allItemsUrl
    });
    var template = HBSUtils.getTemplate("multi_level_catalog/categories_list")(Object.assign({}, hierarchyDetails, {
      categories: transformedCategories,
      level: 1,
      isSharedCatalog: initState.isSharedCatalog,
      categoryHierarchyLimit: hierarchyDetails.hierarchyMaxLevel - 1,
      selectedWorkspaceId: hierarchyDetails.selectedWorkspaceId || WorkspaceStrategiesUtils.GLOBAL_WORKSPACE_ID
    }));
    jQuery('#multi-level-sidebar').html(template);
    jQuery('body').addClass('multi-level-sc'); // To override the twipsy styles
    _attachMultiCatalogEvents();
    _attachReorderFormEvents();
    // Hide sub category button in list page if the categories are empty
    if (!categoriesList.length) {
      jQuery('li:has(.service-category-new)').hide();
    }

    // Start Polling if category update is in progress
    if (hierarchyDetails.categoryUpdateInProgress) {
      pollMoveCategoryStatus();
    }
  }

  // Transform categories list to include additional properties needed for rendering
  function transformCategoriesList(categoriesList, options) {
  // options: { inPreviewMode, categoryContext, workspaces, workspaceGlobal, catalog_url_path }
    var translatedValues = null;
    if (
      options.inPreviewMode &&
      options.categoryContext &&
      options.categoryContext.translation_context &&
      options.categoryContext.translation_context.translated_field_data &&
      options.categoryContext.translation_context.translated_field_data.translated_values
    ) {
      translatedValues = options.categoryContext.translation_context.translated_field_data.translated_values;
    }
    return categoriesList.map(function(cat) {
      // 1. display_name logic (decode HTML entities for correct display, e.g. &amp; -> &)
      var rawName;
      if (options.inPreviewMode && translatedValues) {
        rawName = translatedValues[cat.name] || cat.name;
      } else {
        rawName = cat.name;
      }
      cat.display_name = unescapeHtml(rawName);

      if (options.workspaceGlobal || !options.workspaceMultiMode) {
        const baseUrl = options.workspaceGlobal && !initState.isSharedCatalog ? "/admin/catalog/categories" : "/catalog/categories";
        cat.editCategoriesOrderUrl = ESM_UTILS.url_generator(initState.hierarchyDetails.wsId, `${baseUrl}/${cat.id}/child_categories_reorder`);
        cat.customOrderCategoriesUrl = ESM_UTILS.url_generator(initState.hierarchyDetails.wsId, `${baseUrl}/${cat.id}/view_child_categories`);
      }

      // 2. workspace_name logic
      if (options.workspaceGlobal && cat.workspace_id && options.workspaces[cat.workspace_id]) {
        cat.workspace_name = options.workspaces[cat.workspace_id];
      }

      // 3. data_url logic
      var separator = options.allItemsUrl.indexOf('?') === -1 ? '?' : '&';
      cat.data_url = options.allItemsUrl + separator + 'category_id=' + encodeURIComponent(cat.id);
      
      if (initState.isSharedCatalog && initState.currentWorkspaceId) {
        cat.data_url = addWorkspaceIdToUrl(cat.data_url, getCurrentWorkspaceId());
      }

      return cat;
    });
  }

  function getItemsPosition() {
    var position_hash = {};
    var item_id;
    jQuery("#categories.ml-categories-list > li").each(function(index, item){
      item_id = jQuery(item).data("id");
      if(item_id !== 'all') {
        position_hash[item_id] = index + 1;
      }
    });
    return JSON.stringify(position_hash);
  }

  function _attachReorderFormEvents() {
    var $reorderForm = jQuery("#category-reorder-info");
    if (!$reorderForm.length) return;

    // On submit, set the reorderlist value
    $reorderForm.off('submit.reorder').on('submit.reorder', function(ev){
      this['reorderlist'].value = getItemsPosition();
    });

    // On close icon click, submit the form
    $reorderForm.find('.ficon-close').off('click.reorder').on('click.reorder', function(ev) {
      ev.preventDefault();
      $reorderForm.submit();
    });
  }

  function pollMoveCategoryStatus() {
    var interval = POLLING_INITIAL_INTERVAL;
    var pollingTimeout = null;
    var startTime = Date.now();

    function clearPolling() {
      if (pollingTimeout) {
        clearTimeout(pollingTimeout);
        pollingTimeout = null;
      }
    }

    function handleSuccess(response) {
      var inProgress = response.catalog_category_move_in_progress;
      var elapsed = Date.now() - startTime;
      hierarchyDetails.categoryUpdateInProgress = inProgress;
      if (inProgress && elapsed < POLLING_MAX_TOTAL_TIME) {
        interval = Math.min(interval * 2, POLLING_MAX_INTERVAL);
        pollingTimeout = setTimeout(startPolling, interval);
      } else {
        clearPolling();
      }
    }

    function handleError() {
      hierarchyDetails.categoryUpdateInProgress = false;
      clearPolling();
      ItilUtil.showToastr(I18n.t('js_translations.common.something_went_wrong'), 'error');
    }

    function startPolling() {
      var url = API_V2_PATH + ESM_UTILS.url_generator(hierarchyDetails.wsId, "/catalog/categories/move_category_status");
      privateApiAjax({
        url: url,
        type: 'GET',
        success: handleSuccess,
        error: handleError
      });
    }

    // Initial delay of 10 seconds before first poll
    pollingTimeout = setTimeout(startPolling, interval);
  }

  // Attach all event listeners for multi-level catalog UI
  function _attachMultiCatalogEvents() {
    var serviceCatalog = jQuery('.admin-page.service-catalog');
    
    // unsubscribe the previous event handlers to avoid duplication
    jQuery('#categories.ml-categories-list').off('click', 'li');
    jQuery('#categories li a').off('click');
    jQuery('.ml-categories-list .add-category-icon-container').off('click');
    jQuery('#category_edit_btn').off('click');
    jQuery('.service-category-new').off('click');

    // Handle submit in Add Category Modal
    jQuery(document).on('click.catalogs', '#new-edit-category-modal #service_category_btn_submit', function (e) {
      e.preventDefault();
      if (!jQuery('#service-category-form').valid()) return;
      _createOrUpdateCategory(ACTIONS.create);
    });

    // Handle submit in Edit Category Modal
    jQuery(document).on('click.catalogs', '#update-category-modal #service_category_btn_submit', function (e) {
      e.preventDefault();
      if (!jQuery('#service-category-form').valid()) return;
      if (hierarchyDetails.workspaceGlobal) {
        // In global workspace, move categories is not allowed, so we use existing api to update category
        _createOrUpdateCategory(ACTIONS.update);
      } else {
        _updateCategoryWithMove();
      }
    });

    // Handle close in both Add/Edit Category Modal
    jQuery(document).on('click.catalogs', '#new-edit-category-modal #service_category_btn_cancel, #update-category-modal #service_category_btn_cancel', function (e) {
      e.preventDefault();
      closeAddEditCategoryModal();
    });

    // Show/hide parent select dropdown based on radio selection (root/subcategory)
    jQuery(document).on('change.catalogs', 'input[name="category_type"]', function() {
      if (jQuery(this).val() === 'sub') {
        jQuery('#select-parent-li').show();
      } else {
        jQuery('#select-parent-li').hide();
        // Properly clear select2 value
        jQuery('#parent-category').select2('val', '');

        // Hide any parent category error
        jQuery('.parent-category-error').addClass('hide');

        // Enable the submit button
        jQuery('#service_category_btn_submit').removeClass('disabled');
      }
    });

    // Handle click on add-category icon (shows modal for adding subcategory)
    jQuery('#categories.ml-categories-list').on('click', '.add-category-icon-container', function (e) {
      e.preventDefault();
      if (checkIfCategoryUpdateInProgress() || hierarchyDetails.categoryPortalCustomizationEnabled || hierarchyDetails.supportPortalV1Enabled) return;
      // Find the parent <li> and extract category data
      var $li = jQuery(this).closest('li');
      var category = {};
      var parentId = $li.data('id');
      var parentName = $li.find('> .category-item-container .category-item-name').text().trim();
      category = {
        parentId, parentName
      };

      openCategoryModal({
        action: ACTIONS.create,
        modalSelector: "new-edit-category-modal",
        modalTitle: I18n.t('js_translations.catalog.multi_level.create_service_category'),
        submitText: I18n.t("js_translations.create"),
        category: category // will be {} for root, or with parent info for subcategory
      });
    });

    serviceCatalog.on('click', '.create-sc-btn', function (e) {
      e.preventDefault();

      if (checkIfCategoryUpdateInProgress()) return;
      openCategoryModal({
        action: ACTIONS.create,
        modalSelector: "new-edit-category-modal",
        modalTitle: I18n.t('js_translations.catalog.multi_level.create_service_category'),
        submitText: I18n.t("js_translations.create"),
        category: {} // Root category creation (no parent)
      });
    });

    jQuery('.catalog-mainpage').on('click', '#category_edit_btn', function (e) {
      e.preventDefault();

      // Get the active category's <li>
      var $li = jQuery('#categories li.active');
      var parentId = null, parentName = '';
      var categoryId = $li.data('id');
      var categoryName = $li.find('> .category-item-container .category-item-name').text().trim();
      var categoryDescription = jQuery('#category-desc').text() || '';

      // For parent info, get parentId and parentName if this is a subcategory
      if ($li.length && $li.data('level') > 1) {
        var $parentLi = $li.parents('ul').first().closest('li');
        parentId = $parentLi.data('id');
        parentName = $parentLi.find('> .category-item-container .category-item-name').text().trim();
      }

      // Build the category object for the modal
      var category = {
        id: categoryId,
        name: categoryName,
        description: categoryDescription,
        parentId: parentId,
        parentName: parentName
      };

      var handleSubCategoryLimit = function(categoriesList, isSubCategoryLimitReached) {
        // Dynamically update modal UI based on subcategory limit, portal customization, and support portal V1
        if (isSubCategoryLimitReached || hierarchyDetails.categoryPortalCustomizationEnabled || hierarchyDetails.supportPortalV1Enabled) {
          // Disable the radio button and disable option
          jQuery('#category-type-sub, #parent-category').prop('disabled', true);
          jQuery('.radio-option.sub-category-option').addClass('disable-option');
        } else {
          // Enable if limit is not reached
          jQuery('#category-type-sub, #parent-category').prop('disabled', false);
          jQuery('.radio-option.sub-category-option').removeClass('disable-option');
        }
      }

      openCategoryModal({
        action: ACTIONS.update,
        modalSelector: "update-category-modal",
        modalTitle: I18n.t('js_translations.catalog.multi_level.edit_service_category'),
        submitText: I18n.t("js_translations.update"),
        category: category, // prefilled category object
        cb: handleSubCategoryLimit // callback to handle subcategory limit
      });
    });

    jQuery('#categories.ml-categories-list').on('click', '.category-item', function (e) {
      // Prevent default link behavior and event bubbling
      e.preventDefault();

      var $clicked = jQuery(this);
      var $li = $clicked.closest('li');
      var categoryId = $clicked.data('item');
      var dataUrl = $clicked.data('url');
      var level = parseInt($li.data('level'), 10);

      // Expand/collapse logic for categories with children
      var $icon = $clicked.find('.expand-icon').first();
      var $childrenList = $li.children('.nested-category-list').first();
      if ($icon.length) {
        var state = $icon.attr('data-state');
        if (state === 'expand') {
          $icon.removeClass('ficon-square-plus').addClass('ficon-square-minus');
          $icon.attr('data-state', 'collapse');

          // Lazy-load children if not already loaded and within hierarchy limit
          if (level < hierarchyDetails.hierarchyMaxLevel && !$childrenList.data('loaded')) {
            fetchAndRenderSubCategories($childrenList, categoryId, level);
          }
          $childrenList.slideDown(200);
        } else {
          $icon.removeClass('ficon-square-minus').addClass('ficon-square-plus');
          $icon.attr('data-state', 'expand');
          $childrenList.slideUp(200);
        }
      }

      // Handle click on category in sidebar (selects category, loads items, updates UI)
      jQuery('#categories li').removeClass('active');
      jQuery('.ml-service-category-title').removeClass('active');
      $li.addClass('active');

      // Update right pane with category info
      var categoryTitle = jQuery('#category_title');
      categoryTitle.text($clicked.find('.category-item-name').text());
      jQuery('#catalog_items_container table').removeClass('search-results');
      jQuery('#item_new_btn').attr('href', initState.newItemPath + "?category_id=" + categoryId);

      // Hide select filter and remove open class from category title parent
      jQuery('#select_filter').hide();
      categoryTitle.parent().removeClass('open');
      _selectionChange();
      categoryTitle.removeAttr('data-toggle');
      _setCategoryEdit($clicked);

      // Avoid redundant API call for right pane
      if (lastSelectedCategoryId === categoryId && $li.hasClass('active')) {
        return;
      }
      lastSelectedCategoryId = categoryId;

      // Load items for selected category
      loadCatalogItems(dataUrl, categoryId, level);

      // Show the edit button
      jQuery('#category_edit_btn').show();

      // Show/hide add-category button based on hierarchy level
      if (level < hierarchyDetails.hierarchyMaxLevel) {
        jQuery('li:has(.service-category-new)').show();
      } else {
        jQuery('li:has(.service-category-new)').hide();
      }

      // Update workspace info if needed
      _globalCatalogActions($clicked, categoryId);
    });

    // Handle click on "All Service Items" in the multi-level sidebar
    jQuery('#multi-level-sidebar').on('click', '.ml-service-category-title', function (e) {
      e.preventDefault();
      var categoryTitle = jQuery('#category_title');
      var clicked$ = jQuery(this);
      var categoryId = clicked$.data('id');
      // Remove 'active' class from all li and service items, then add to the clicked item
      jQuery('#categories li').removeClass('active');
      clicked$.addClass('active');

      // Update the right pane for "All Items"
      jQuery('#category_edit_btn').hide();
      categoryTitle.html(clicked$.text() + " <span class='ficon-caret-down'></span>");
      categoryTitle.attr('data-toggle', 'dropdown');
      jQuery('#item_new_btn').attr('href', initState.newItemPath + "?category_id=" + categoryId);

      // Prevent redundant reload if already selected
      if (lastSelectedCategoryId === categoryId && clicked$.hasClass('active')) {
        return;
      }
      lastSelectedCategoryId = categoryId;
      
      // Load all catalog items and update global actions
      loadCatalogItems(hierarchyDetails.allItemsUrl, categoryId);
      _globalCatalogActions(clicked$, categoryId);
    });

    // Handle click on "Add Sub Category" button in the main page
    jQuery('.catalog-mainpage').on('click', '.service-category-new', function (e) {
      e.preventDefault();

      if (checkIfCategoryUpdateInProgress() || hierarchyDetails.categoryPortalCustomizationEnabled || hierarchyDetails.supportPortalV1Enabled) return;
      // Find the currently selected category in the sidebar
      var $selected = jQuery('#categories.ml-categories-list li.active').first();

      // Prepare data for the modal (set parent info if subcategory)
      var category = {};
      if ($selected.length) {
        category.parentId = $selected.data('id');
        category.parentName = $selected.find('> .category-item-container .category-item-name').text().trim();
      }
      // Open the modal for creating a new category (root or subcategory)
      openCategoryModal({
        action: ACTIONS.create,
        modalSelector: "new-edit-category-modal",
        modalTitle: I18n.t('js_translations.catalog.multi_level.create_service_category'),
        submitText: I18n.t("js_translations.create"),
        category: category // or {} for root
      });
    });

    // Handle parent category selection in modal (for subcategory)
    jQuery(document).on('change.catalogs', '#parent-category', function () {
      var data = jQuery(this).select2('data');
      var level = data && data.hierarchyList ? data.hierarchyList.length : 1;
      // Set the selected parent id as a data attribute
      jQuery(this).data('id', data.id);
      if (level === hierarchyDetails.hierarchyMaxLevel) {
        // Show error if parent category is at max hierarchy
        var errorMsg = I18n.t('js_translations.catalog.multi_level.select_parent_error', { name: data.name });
        jQuery('.parent-category-error .parent-category-error-text').text(errorMsg);
        jQuery('.parent-category-error').removeClass('hide');
        jQuery('#service_category_btn_submit').addClass('disabled');
      } else {
        jQuery('.parent-category-error').addClass('hide');
        jQuery('#service_category_btn_submit').removeClass('disabled');
      }
      jQuery(this).valid();
    });

    jQuery('.add-category-icon-container, .category-item-name, .main-category-sort-icon, .sub-category-sort-icon').twipsy({
      template: '<div class="twipsy-inner"></div>',
      offset: 0
    });

    serviceCatalog.on('click.catalogs', '#service_category_btn_delete', function (e) {
      e.preventDefault();
      var categoryName = jQuery('#update-category-modal #category-name').val();
      jQuery('#service_category_btn_cancel').trigger('click');
      ItilUtil.createConfirmModal({
        title: I18n.t('js_translations.catalog.multi_level.delete_category'),
        content: "<div class='catalog-delete-confirm'>" + I18n.t('js_translations.catalog.multi_level.delete_popup_content', { name: categoryName.fs_escapeHTML() }) + "</div>",
        submitClass: 'btn btn-danger',
        classes: 'confirm-delete-category',
        confirmCallback: function () {
          return _createOrUpdateCategory(ACTIONS.delete, categoryName);
        },
        backdrop: "static",
        rel: 'freshdialog',
        submit_label: initState.confirmDelete,
        close_label: initState.confirmCancel
      });
    });

    jQuery('#categories.ml-categories-list').on('click', '.sub-category-sort-icon', function (e) {
      e.preventDefault();
      e.stopPropagation(); // Prevents parent li click logic
      // Show the dropdown menu
      var $container = jQuery(this).closest('.sort-icon-container');
      $container.find('.sub-category-sort-menu').toggle();
      $container.toggleClass('open');
      $container.closest('li').toggleClass('sort-menu-open'); // Add to li for CSS
    });

    jQuery('#categories.ml-categories-list').on('mouseleave', 'li', function () {
      // Only hide if the menu is open
      if (jQuery(this).hasClass('sort-menu-open')) {
        jQuery(this).find('.sub-category-sort-menu').hide();
        jQuery(this).find('.sort-icon-container').removeClass('open');
        jQuery(this).removeClass('sort-menu-open');
      }
    });
  }
  // Fetch and render all categories for select2 in the modal
  function fetchAllCategoriesList(categoryId, categoryEl, cb) {
    CatalogUtils.fetchAndInitCategorySelect2(
      hierarchyDetails.wsId,
      categoryId,
      categoryEl,
      null,
      hierarchyDetails,
      cb,
      { width: '100%' }
    );
  }

  // Fetch and render sub categories recursively with "Show More" support
  function fetchAndRenderSubCategories(container, categoryId, level) {
    /**
     * Fetches and renders children categories (used for both initial load and "Show More").
     * Uses the pageId stored as a data attribute on the container for pagination.
     */
    function fetchAndRenderChildren() {
      // Remove any existing "Show More" button before appending new content
      container.find('.show-more-btn').remove();

      // Show loader before AJAX
      var $loader = jQuery(HBSUtils.getTemplate('multi_level_catalog/options_loader')());
      container.append($loader);

      // Get pageId from data attribute (will be undefined in the initial load)
      var pageId = container.data('page-id');

      var endPoint = `/catalog/categories/${categoryId}/children${pageId ? `?page=${pageId}` : ''}`;
      var baseUrl = hierarchyDetails.workspaceGlobal && !initState.isSharedCatalog ? `/admin${endPoint}` : endPoint;
      var url = ESM_UTILS.url_generator(hierarchyDetails.wsId, baseUrl);
      
      if (initState.isSharedCatalog && initState.currentWorkspaceId) {
        url = addWorkspaceIdToUrl(url, getCurrentWorkspaceId());
      }
      
      ajaxHelper({
        url,
        type: "get",
        success: function (response) {
          $loader.remove();
          var transformedCategories = transformCategoriesList(response.data, {
            inPreviewMode: hierarchyDetails.inPreviewMode,
            categoryContext: hierarchyDetails.categoryContext,
            workspaces: hierarchyDetails.workspaces,
            workspaceGlobal: hierarchyDetails.workspaceGlobal,
            allItemsUrl: hierarchyDetails.allItemsUrl
          });
          var template = HBSUtils.getPartials('multi_level_catalog')['_categories_list_recursive'](Object.assign({}, hierarchyDetails, {
            categories: transformedCategories,
            isSharedCatalog: initState.isSharedCatalog,
            level: level + 1,
            categoryHierarchyLimit: hierarchyDetails.hierarchyMaxLevel - 1,
          }));
          container.append(template).data('loaded', true);

          // Re-initialize tooltips for new elements
          container.find('.add-category-icon-container, .category-item-name').twipsy({
            template: '<div class="twipsy-inner"></div>',
            offset: 0
          });

          // If there are more children to load, update pageId and append "Show More" button again
          if (response.meta && response.meta.show_more) {
            container.data('page-id', response.meta.next_page);
            appendShowMoreBtn();
          } else {
            // No more children to load, remove the data attribute
            container.removeData('page-id');
          }
        },
        error: function () {
          ItilUtil.showToastr(I18n.t('js_translations.common.something_went_wrong'), 'error');
        }
      });
    }

    // Append "Show More" button with the closure handler
    function appendShowMoreBtn() {
      var showMoreDiv = jQuery(
        '<button class="btn btn-link show-more-btn">' +
          hierarchyDetails.translations.showMore +
          ' <i class="ficon-chevron-down"></i></button>'
      );
      container.append(showMoreDiv);
      showMoreDiv.off('click').on('click', function () {
        fetchAndRenderChildren();
      });
    }

    // Initial load
    fetchAndRenderChildren();
  }

  // Fetch and render all categories for select2 in the modal
  function fetchAllCategoriesList(categoryId, categoryEl, cb) {
    CatalogUtils.fetchAndInitCategorySelect2(
      hierarchyDetails.wsId,
      categoryId,
      categoryEl,
      null,
      hierarchyDetails,
      cb,
      { width: '100%' }
    );
  }

  // Fetch and render sub categories recursively with "Show More" support
  function fetchAndRenderSubCategories(container, categoryId, level) {
    /**
     * Fetches and renders children categories (used for both initial load and "Show More").
     * Uses the pageId stored as a data attribute on the container for pagination.
     */
    function fetchAndRenderChildren() {
      // Remove any existing "Show More" button before appending new content
      container.find('.show-more-btn').remove();

      // Show loader before AJAX
      var $loader = jQuery(HBSUtils.getTemplate('multi_level_catalog/options_loader')());
      container.append($loader);

      // Get pageId from data attribute (will be undefined in the initial load)
      var pageId = container.data('page-id');

      var endPoint = `/catalog/categories/${categoryId}/children${pageId ? `?page=${pageId}` : ''}`;
      var baseUrl = hierarchyDetails.workspaceGlobal && !initState.isSharedCatalog ? `/admin${endPoint}` : endPoint;
      var url = ESM_UTILS.url_generator(hierarchyDetails.wsId, baseUrl);
      
      if (initState.isSharedCatalog && initState.currentWorkspaceId) {
        url = addWorkspaceIdToUrl(url, getCurrentWorkspaceId());
      }
      
      ajaxHelper({
        url,
        type: "get",
        success: function (response) {
          $loader.remove();
          var transformedCategories = transformCategoriesList(response.data, {
            inPreviewMode: hierarchyDetails.inPreviewMode,
            categoryContext: hierarchyDetails.categoryContext,
            workspaces: hierarchyDetails.workspaces,
            workspaceGlobal: hierarchyDetails.workspaceGlobal,
            allItemsUrl: hierarchyDetails.allItemsUrl
          });
          var template = HBSUtils.getPartials('multi_level_catalog')['_categories_list_recursive'](Object.assign({}, hierarchyDetails, {
            categories: transformedCategories,
            isSharedCatalog: initState.isSharedCatalog,
            level: level + 1,
            categoryHierarchyLimit: hierarchyDetails.hierarchyMaxLevel - 1,
          }));
          container.append(template).data('loaded', true);

          // Re-initialize tooltips for new elements
          container.find('.add-category-icon-container, .category-item-name, .sub-category-sort-icon').twipsy({
            template: '<div class="twipsy-inner"></div>',
            offset: 0
          });

          // If there are more children to load, update pageId and append "Show More" button again
          if (response.meta && response.meta.show_more) {
            container.data('page-id', response.meta.next_page);
            appendShowMoreBtn();
          } else {
            // No more children to load, remove the data attribute
            container.removeData('page-id');
          }
        },
        error: function () {
          ItilUtil.showToastr(I18n.t('js_translations.common.something_went_wrong'), 'error');
        }
      });
    }

    // Append "Show More" button with the closure handler
    function appendShowMoreBtn() {
      var showMoreDiv = jQuery(
        '<button class="btn btn-link show-more-btn">' +
          hierarchyDetails.translations.showMore +
          ' <i class="ficon-chevron-down"></i></button>'
      );
      container.append(showMoreDiv);
      showMoreDiv.off('click').on('click', function () {
        fetchAndRenderChildren();
      });
    }

    // Initial load
    fetchAndRenderChildren();
  }

  /**
   * Create or delete a category, passing parent_id if subcategory is selected.
   * @param {number} operation - 0: create, 1: update, 2: delete
   */
  function _createOrUpdateCategory(operation, categoryNameValue) {
    var category = (operation !== ACTIONS.create) && jQuery('#categories li.active a').data('item');
    var categoryId = (category && category !== 'all') ? category : undefined;
    var isDelete = operation === ACTIONS.delete;

    // Get description from the correct modal
    var categoryName = isDelete ? categoryNameValue : jQuery(`#${modalSelector} #category-name`).val();
    var description = jQuery(`#${modalSelector} #category-description`).val();

    // Check if subcategory is selected and get parent_id
    var categoryType = jQuery('input[name="category_type"]:checked').val();

    // Build payload
    var payload = {
      catalog_category: {
        name: categoryName,
        description: description,
        parent_id: categoryType === 'sub' ? jQuery('#parent-category').data('id') : null
      }
    };

    return handleCategoryOperation({
      url: initState.categoriesPath + (categoryId ? ('/' + categoryId) : ''),
      type: categoryId ? (isDelete ? 'DELETE' : 'PUT') : 'POST',
      payload: payload,
      isDelete: isDelete,
      categoryName: categoryName,
      handleError: handleCategoryError
    });
  }

  /**
   * Update a category with move operation.
   */
  function _updateCategoryWithMove() {
    var $li = jQuery('#categories li.active');

    // Get description from the correct modal
    var categoryName = jQuery(`#${modalSelector} #category-name`).val();
    var description = jQuery(`#${modalSelector} #category-description`).val();

    // Check if subcategory is selected and get parent_id
    var categoryType = jQuery('input[name="category_type"]:checked').val();

    // Build payload
    var payload = {
      catalog_category: {
        name: categoryName,
        description: description,
        category_id: $li.data('id'),
        new_category_id: categoryType === 'sub' ? jQuery('#parent-category').data('id') : null
      }
    };

    return handleCategoryOperation({
      url: ESM_UTILS.url_generator(hierarchyDetails.wsId, "/catalog/categories/move_categories"),
      type: 'PUT',
      payload: payload,
      isDelete: false,
      categoryName: categoryName,
      handleError: handleCategoryError
    });
  }

  function handleCategoryOperation(options) {
    // options: { url, type, payload, isDelete, categoryName }
    ajaxHelper({
      url: options.url,
      type: options.type,
      success: function () {
        window.location.reload();
      },
      error: function(error) {
        options.handleError(error, options);
      },
      data: options.isDelete ? {} : options.payload
    });
    return false;
  }

  function handleCategoryError(error, options) {
    try {
      var messages = JSON.parse(error.responseText);
      _.each(messages, function (message, field) {
        // If the category name is too long, show a translated field name instead of the actual name
        var fieldLabel;
        var errorType = options.isDelete ? 'error' : 'warning';
        if (options && options.categoryName && options.categoryName.length > 255) {
          fieldLabel = (field === 'name')
            ? I18n.t('js_translations.sandbox.service_catalog.catalog/category.name')
            : I18n.t('js_translations.sandbox.service_catalog.catalog/category.description');
        } else if (options && options.categoryName) {
          fieldLabel = '<b>' + options.categoryName.fs_escapeHTML() + '</b>';
        } else {
          fieldLabel = '';
        }
        // Show the error message as a warning toast for create category and error toast for delete category
        ItilUtil.showToastr(fieldLabel + ' ' + message, errorType);
      });
    } catch (e) {
      ItilUtil.showToastr(I18n.t('js_translations.common.something_went_wrong'), 'error');
    }
  }

  /**
   * Show loader and hide modal body while fetching categories for select2.
   * @param {jQuery} $modalBody - The modal body element.
   */
  function showLoaderInCategoryFormModal($modalBody) {
    $modalBody.find('#service-category-form').hide();
    // Only append loader if not already present
    if ($modalBody.find('.sloading').length === 0) {
      $modalBody.append(HBSUtils.getTemplate("loading"));
    }
  };

  /**
   * Hide loader and show modal body after fetching categories.
   * @param {jQuery} $modalBody - The modal body element.
   */
  function hideLoaderInCategoryFormModal($modalBody) {
    $modalBody.find('.sloading').remove();
    $modalBody.find('#service-category-form').show();
  };

  // Modal open logic for create/edit category (multi-level)
  function openCategoryModal(options) {
    modalSelector = options.modalSelector || "new-edit-category-modal";
    var modal = HBSUtils.getTemplate("components/hbs_modal")({
      classes: "in modal-large",
      modal_id: modalSelector,
      modal_title: options.modalTitle,
      modal_body_content: HBSUtils.getTemplate("loading"),
      showBackdrop: true,
      body_class: "new-edit-category-modal-body",
      cancel_text: I18n.t('js_translations.cancel'),
      cancel_button_id: "service_category_btn_cancel",
      submit_text: options.submitText,
      submit_button_id: "service_category_btn_submit",
      cancel_button_class: "btn",
      submit_button_class: "btn btn-primary"
    });
    jQuery("#wrap").append(modal);

    // Movement of category can be updated only at the workspace level, not in Global Settings
    var categoryTypeDisabled = hierarchyDetails.workspaceGlobal && hierarchyDetails.workspaceMultiMode && !initState.isSharedCatalog;
    // Render the modal body with the category info (or empty for add)
    var template = HBSUtils.getTemplate("multi_level_catalog/new_edit_service_category_modal")({
      category: options.category || {},
      categoryTypeDisabled: categoryTypeDisabled,
      categoryPortalCustomizationEnabled: hierarchyDetails.categoryPortalCustomizationEnabled,
      supportPortalV1Enabled: hierarchyDetails.supportPortalV1Enabled,
      subCategoryTypeDisabled: hierarchyDetails.categoryPortalCustomizationEnabled || hierarchyDetails.supportPortalV1Enabled,
      isShowBanner: initState.isSharedCatalog && options.action === ACTIONS.update,
    });
    var $modalBody = jQuery('.modal-body.new-edit-category-modal-body');
    $modalBody.html(template);

    // Show loader and hide form before fetching categories
    showLoaderInCategoryFormModal($modalBody);

    if (options.action === ACTIONS.update && hierarchyDetails.canDeleteServiceCatalog) {
      // Add delete button if allowed
      var deleteBtnClass = (window.mode === 'modern-ui') ? 'btn btn-danger' : 'btn btn-link';
      jQuery("#update-category-modal .modal-footer").append(
        `<button type="button" class="${deleteBtnClass}" id="service_category_btn_delete">
          <i class='ficon-delete'></i>
          <span>${I18n.t('js_translations.delete')}</span>
        </button>`
      );
    }

    // Fetch and render all categories in select2 only for non-global workspaces
    if (!categoryTypeDisabled) {
      fetchAllCategoriesList(options.category.id || null, jQuery('#parent-category'), function() {
         // Hide loader and show add/edit category form after fetch
        hideLoaderInCategoryFormModal($modalBody);
        if (typeof options.cb === 'function') options.cb.apply(this, arguments);
      });
    } else {
      // Just show the form (no loader)
      hideLoaderInCategoryFormModal($modalBody);
    }
    addValidationToCategoryForm();

    jQuery(`#${modalSelector}`).toggleClass("hide", false);
  }

  // Add validation to the add/edit category modal form (multi-level)
  function addValidationToCategoryForm() {
    jQuery('#service-category-form').validate({
      errorElement: 'label',
      errorClass: 'error',
      rules: {
        name: { required: true },
        description: { required: true },
        parentId: {
          required: function () {
            return jQuery('#category-type-sub').is(':checked');
          }
        }
      },
      messages: {
        name: I18n.t('js_translations.common.field_required'),
        description: I18n.t('js_translations.common.field_required'),
        parentId: I18n.t('js_translations.common.field_required')
      },
      errorPlacement: function (error, element) {
        error.insertAfter(element);
      }
    });
  }

  // Check if a category update is in progress (multi-level)
  function checkIfCategoryUpdateInProgress() {
    if (hierarchyDetails.categoryUpdateInProgress) {
      ItilUtil.showToastr(I18n.t('js_translations.catalog.multi_level.category_update_inprogress_error_msg'), 'error');
      return true;
    }
    return false;
  }

  // Load catalog items for a given category and update add-item button/link (multi-level)
  function loadCatalogItems(url, categoryId, categoryLevel) {
    if (!url) return;
    jQuery('#catalog_search').val('');
    jQuery('#catalog_items_container').html('<div class="loading-box" />');
    
    if (initState.isSharedCatalog && initState.currentWorkspaceId) {
      url = addWorkspaceIdToUrl(url, getCurrentWorkspaceId());
    }
    
    ajaxHelper({
      url: url,
      type: 'GET',
      success: function (data) {
        jQuery("#catalog_items_container").html(data);
        // Only set add-items href if categoryId is present and not 'all'
        if (categoryId && categoryId !== 'all') {
          jQuery('.create-catalog-dropdown #item_new_btn').attr('href', initState.newItemPath + "?category_id=" + categoryId);
        }
        // Hide add-category button if at max hierarchy
        if (categoryLevel === hierarchyDetails.hierarchyMaxLevel) {
          jQuery('li:has(.service-category-new)').hide();
        }

        var $activeLi = jQuery('#categories li.active');
        var hasSubCategory = $activeLi.data('has-sub-category');

        // Show/hide the note accordingly for empty catalog list
        jQuery('.empty-catalog-list .no-items-note').toggle(hasSubCategory);
        handleSubcategoryButtonState();
      },
      error: function (err) {
        console.error(err);
      },
      asynchronous: true
    });
  }

  function handleSubcategoryButtonState() {
    // return early if both flags are false
    if (!hierarchyDetails.categoryPortalCustomizationEnabled && !hierarchyDetails.supportPortalV1Enabled) return;
    var $subCategoryBtn = jQuery('.empty-catalog-list .create-catalog-dropdown .service-category-new');
    var errorMsg = hierarchyDetails.categoryPortalCustomizationEnabled
      ? I18n.t('js_translations.catalog.multi_level.customized_portal_restriction')
      : I18n.t('js_translations.catalog.multi_level.v1_portal_restriction');
    $subCategoryBtn.addClass('disable-option');
    $subCategoryBtn.find('.subcategory-error-msg').text(errorMsg);
  }

  // Close the add/edit category modal and remove it from the DOM
  function closeAddEditCategoryModal() {
    jQuery(`#${modalSelector}`).removeClass("in");
    jQuery(`#${modalSelector}`).remove();
    jQuery(".modal-backdrop").remove();
  }

  // Helper to init client applicability modals (add/remove)
  function initClientApplicabilityModal({ modalId, templateName, submitBtnId, confirmContainer }) {
    var contentId = `#${modalId}-content`;
    jQuery(contentId).html(
      HBSUtils.getTemplate(templateName)()
    );
    var $content = jQuery(contentId);
    var options = {
      scope: $content,
      dropdownParent: $content,
      submitBtn: `#${submitBtnId}`,
      placeholder: I18n.t('js_translations.catalog.category.item.search_clients_placeholder')
    };
    if (confirmContainer) {
      options.confirmContainer = confirmContainer;
    }
    ApplicableToClients.init(options);
  }


  /**
   * Build payload for bulk client applicability
   */
  function _getBulkClientApplicabilityData(selectedIds, actionType) {
    var $openModal = jQuery('#items-client-applicability-add-modal.modal:visible, #items-client-applicability-remove-modal.modal:visible');
    var scopeId = $openModal.length ? ('#' + $openModal.attr('id') + '-content') : '#items-client-applicability-add-modal-content';
    var $scope = jQuery(scopeId);
    var mode = $scope.find('#applicable-action-type-select').val() || 'specific_clients';
    var wsIds;

    if (mode === 'all_clients') {
      wsIds = [WorkspaceStrategiesUtils.GLOBAL_WORKSPACE_ID];
    } else {
      var value = $scope.find('#client-search-select').val();
      if (typeof value === 'string') {
        wsIds = value ? value.split(',') : [];
      }
    }
    var payload = {
      ids: selectedIds,
      applicable_action_type: actionType,
      catalog_item: { applicable_to_workspace_ids: wsIds }
    };

    if (actionType === 'add') {
      var opVal = $scope.find('input[name="applicable-operation"]:checked').val();
      payload.append = (opVal === 'append');
    } else if (actionType === 'remove') {
      payload.append = false;
    }

    return payload;
  }

  return {
    init: init,
    updateCurrentWorkspaceId: updateCurrentWorkspaceId,
    addWorkspaceIdToUrl: addWorkspaceIdToUrl,
    getCurrentWorkspaceId: getCurrentWorkspaceId,
    refreshCategories: _fetchMainCategoriesList
  }
}

// Helper to initialize select2 with category data and event handlers
function initAllCategoriesSelect2($input, categories, metaInfo, selectedId, hierarchyDetails, cb, select2Options) {
  var isSubCategoryLimitReached;
  if (metaInfo && hierarchyDetails) {
    var subCategoryLevel = metaInfo.sub_category_level;
    isSubCategoryLimitReached = subCategoryLevel >= (hierarchyDetails.hierarchyMaxLevel - 1);
  }

  $input.select2(Object.assign({
    placeholder: I18n.t('js_translations.catalog.multi_level.select'),
    data: categories,
    dropdownCssClass: 'all-categories-dropdown',
    query: function (query) {
      var data = { results: [] };
      var term = query.term ? query.term.toLowerCase() : '';
      // Filter the categories array
      data.results = categories.filter(function(item) {
        return item.name && item.name.toLowerCase().indexOf(term) > -1;
      });
      query.callback(data);
    },
    formatResult: function(option, container, query, escapeMarkup) {
      var hierarchyPath = option.isRoot
        ? I18n.t('js_translations.catalog.multi_level.root_category')
        : escapeMarkup(option.hierarchy);
      return '<div>' +
        '<div class="category-name">' + escapeMarkup(option.name) + '</div>' +
        `<div class="category-hierarchy" title="${hierarchyPath}" data-placement="right">` +
          hierarchyPath + '</div>' +
      '</div>';
    },
    formatSelection: function(option, container, escapeMarkup) {
      return escapeMarkup(option.name);
    },
    escapeMarkup: function(m) { return m; },
    initSelection: function(element, callback) {
      var id = selectedId || jQuery(element).data('id');
      if (!id) return callback(null);
      var result = categories.find(function(item) {
        return item.id === id;
      });
      callback(result || null);
    }
  }, select2Options || {}));

  cb && cb(categories, isSubCategoryLimitReached);

  if (selectedId) $input.select2('val', selectedId);

  // Helper function to DRY up Twipsy attachment
  function attachTwipsyToCategoryHierarchy() {
    jQuery('.select2-results .category-hierarchy[title]').twipsy({
      template: '<div class="twipsy-inner"></div>',
      offset: 0
    });
  }

  $input.on('select2-open', function() {
    jQuery('body').addClass('all-category-modal-open');
    attachTwipsyToCategoryHierarchy();

    // Re-attach Twipsy after every search/filter in select2 results
    var $search = jQuery('.select2-search input');
    $search.off('keyup.twipsy').on('keyup.twipsy', function() {
      // Optionally, also hide any visible .twipsy elements (if any remain)
      jQuery('.twipsy').css('display', 'none');
      setTimeout(attachTwipsyToCategoryHierarchy, 0);
    });
  });

  $input.on('select2-close', function() {
    jQuery('body').removeClass('all-category-modal-open');
    jQuery('.select2-search input').off('keyup.twipsy');
    jQuery('.twipsy').css('display', 'none');
  });
}

CatalogUtils.fetchAndInitCategorySelect2 = function(wsId, categoryId, $input, selectedId, hierarchyDetails, callback, select2Options) {
  function handleSuccess(response) {
    var hierarchy, isRoot;
    var categoriesList = response.categories;
    var categories = categoriesList.map(function(cat) {
      hierarchy = cat.hierarchy ? cat.hierarchy.join(' > ') : '';
      isRoot = cat.hierarchy && cat.hierarchy.length === 1;
      return {
        id: cat.id,
        name: cat.name,
        hierarchy: hierarchy,
        hierarchyList: cat.hierarchy || [],
        isRoot: isRoot
      };
    });

    initAllCategoriesSelect2($input, categories, response.meta_info, selectedId, hierarchyDetails, callback, select2Options);
  }

  var baseUrl = '/catalog/categories/parent_path';
  if (categoryId) {
    baseUrl += `?id=${categoryId}`;
  }
  jQuery.ajax({
    url: ESM_UTILS.url_generator(wsId, baseUrl),
    type: 'GET',
    success: handleSuccess,
    error: function() {
      ItilUtil.showToastr(I18n.t('js_translations.common.something_went_wrong'), 'error');
    }
  });
};
