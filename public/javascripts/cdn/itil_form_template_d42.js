//= require itil/d42-utils

/**
 * Device42 Template Association Modal Handler
 * Handles D42 CI association for ticket and change form templates
 */
(function ($) {
  'use strict';
  
  if (typeof window.D42TemplateAssociation !== 'undefined') {
    return; // Already initialized
  }
  
  // Use constants from D42Util
  var ENTITY_TO_FIELD_ID_MAP = D42Util.ENTITY_TO_FIELD_ID_MAP;
  var ENTITY_LABELS = D42Util.ENTITY_LABELS;
  
  /**
   * Normalize entity type for consistent handling
   * @param {string} entityType - Raw entity type
   * @returns {string} Normalized entity type
   */
  function normalizeEntityType(entityType) {
    if (entityType === 'businessapps' || entityType === 'services') {
      return 'business_services';
    }
    return entityType;
  }
  
  
  /**
   * Extract entity IDs from DOM elements
   * @returns {string[]} Array of entity IDs in format "entityType_id"
   */
  function getDisplayIdList() {
    var displayIds = [];
    var associateCiList = $('.associate_ci_list');
    if (associateCiList.length) {
      associateCiList.find('.associate_ci_item').each(function() {
        var entityType = $(this).attr('data-entity-type');
        var entityId = $(this).attr('data-entity-id');
        if (entityType && entityId) {
          displayIds.push(entityType + '_' + entityId);
        }
      });
    }
    return displayIds;
  }
  
  /**
   * Build selectedRecords object from current DOM state
   * @returns {Object} {devices: [], assets: [], resources: [], services: []}
   */
  function getSelectedRecordsFromDOM() {
    var selectedRecords = {
      devices: [],
      assets: [],
      resources: [],
      services: []
    };
    
    var associateCiList = $('.associate_ci_list');
    if (associateCiList.length) {
      associateCiList.find('.associate_ci_item').each(function() {
        var entityType = $(this).attr('data-entity-type');
        var entityId = $(this).attr('data-entity-id');
        
        if (entityType && entityId) {
          var id = parseInt(entityId, 10);
          if (!isNaN(id)) {
            var normalizedType = normalizeEntityType(entityType);
            if (normalizedType === 'business_services') {
              selectedRecords.services.push(id);
            } else if (selectedRecords[normalizedType]) {
              selectedRecords[normalizedType].push(id);
            }
          }
        }
      });
    }
    
    return selectedRecords;
  }
  
  
  /**
   * Update DOM with fetched CI names
   * @param {Object} response - API response
   * @param {Object} itemsByType - Items grouped by type
   */
  function updateDOMWithNames(response, itemsByType) {
    Object.keys(itemsByType).forEach(function(apiKey) {
      var ids = itemsByType[apiKey];
      if (!ids.length) {
        return;
      }
      
      var items = response[apiKey] || [];
      var normalizedEntityType = (apiKey === 'businessapps') ? 'business_services' : apiKey;
      
      items.forEach(function(item) {
        var extracted = D42Util.extractIdAndName(item, apiKey);
        if (extracted) {
          var rowId = 'row_' + normalizedEntityType + '_' + extracted.id;
          var $row = $('#' + rowId);
          if ($row.length) {
            $row.find('span:first').text(extracted.name);
            $row.show(); // Show the item after name is fetched
          }
        }
      });
    });
    
    // Update UI visibility after names are loaded
    var associateCiList = $('.associate_ci_list');
    var visibleItems = associateCiList.find('.associate_ci_item:visible').length;
    if (visibleItems > 0) {
      $('.no-data').addClass('hide');
      $('.main-title').removeClass('hide');
      $('#itil_item_sec').removeClass('hide');
    }
  }
  
  window.D42TemplateAssociation = {
    /**
     * Initialize D42 association modal for a template
     * @param {Object} config - Configuration object
     * @param {string} config.selectorId - DOM selector ID for the modal container
     */
    init: function(config) {
      var self = this;
      var selectorId = config.selectorId;
      var domElementSelector = '#' + selectorId;
      
      // Get component controls reference for mount/unmount operations
      // Note: d42ComponentControls uses selectorId as the key (without # prefix)
      function getComponentControls() {
        return d42ComponentControls && d42ComponentControls[selectorId];
      }
      
      // Initialize modal on document ready
      $(document).ready(function() {
        $('.render-component.d42-vue-app').removeClass('show');
        fetchNamesForExistingItems();
      });
      
      /**
       * Fetch names for existing CI items displayed on page load
       */
      function fetchNamesForExistingItems() {
        var associateCiList = $('.associate_ci_list');
        if (!associateCiList.length) {
          return;
        }
        
        // Collect all existing CI items grouped by entity type
        var itemsByType = {
          devices: [],
          assets: [],
          resources: [],
          businessapps: []
        };
        
        associateCiList.find('.associate_ci_item').each(function() {
          var $item = $(this);
          var entityType = $item.data('entity-type') || 'devices';
          var entityId = parseInt($item.data('entity-id'), 10);
          
          if (entityId) {
            var apiKey = D42Util.getApiKey(entityType);
            if (itemsByType[apiKey]) {
              itemsByType[apiKey].push(entityId);
            }
          }
        });
        
        // Build query params for all entity types that have items
        var queryParams = [];
        Object.keys(itemsByType).forEach(function(key) {
          if (itemsByType[key].length) {
            queryParams.push(encodeURIComponent(key) + '=' + encodeURIComponent(itemsByType[key].join(',')));
          }
        });
        
        // Only make API call if we have items to fetch
        if (!queryParams.length) {
          return;
        }
        
        // Call API to fetch names
        $.ajax({
          url: '/api/channel/itam/config-items?' + queryParams.join('&'),
          type: 'GET',
          success: function(response) {
            if (response) {
              updateDOMWithNames(response, itemsByType);
            }
          },
          error: function() {
            console.error('Failed to fetch D42 CI names for existing items');
          }
        });
      }
      
      // Message channel is handled by D42ComponentManager, no need to track it here
      
      /**
       * Unmount Vue component when modal is closed
       * Uses the exposed unmount method from D42ComponentControls which handles
       * all cleanup including message port communication and instance management
       */
      function unmountVueComponent(shouldTriggerManualModalClose = true) {
        var componentControls = getComponentControls();
        if (componentControls && componentControls.unmount) {
          try {
            componentControls.unmount();
            if (shouldTriggerManualModalClose) {
              jQuery('.associate-ci-form .close-sideModal').trigger('click');
            }
          } catch (e) {
            console.error('Error unmounting Vue component:', e);
          }
        }
      }
      
      /**
       * Create modal header if it doesn't exist
       */
      
      /**
       * Build props object for Vue component
       */
      function buildProps(selectedRecords) {
        var initialProps = window.d42InitialProps && window.d42InitialProps[selectorId];
        return {
          includeRequesterTab: initialProps ? initialProps.includeRequesterTab : false,
          accountId: initialProps ? initialProps.accountId : null,
          requesterDetails: initialProps ? initialProps.requesterDetails : null,
          modalTitle: initialProps ? initialProps.modalTitle : 'Associate Inventory & Services',
          selectedRecords: selectedRecords,
          tableConfig: initialProps && initialProps.tableConfig ? initialProps.tableConfig : {
            sendSelectedAsRecord: true
          }
        };
      }
      
      /**
       * Proceed with mounting the Vue component
       */
      function proceedWithMount(componentControls) {
        var container = $('.render-component.d42-vue-app');
        var selectedRecords = getSelectedRecordsFromDOM();
        var props = buildProps(selectedRecords);
        
        // Check if component is already mounted
        var isMounted = componentControls.isMounted ? componentControls.isMounted() : false;
        
        if (!isMounted) {
          // Mount component for the first time
          componentControls.render(props).then(function() {
          }).catch(function(error) {
            console.error('Error rendering Vue component:', error);
          });
        } else {
          // Remount with updated props
          componentControls.render(props).then(function() {
          }).catch(function(error) {
            console.error('Error remounting Vue component:', error);
          });
        }
        
        container.addClass('show');
        
        // Wait for Vue component to be ready
        var messageSent = false;
        var checkComponentReady = function() {
          if (messageSent) {
            return;
          }
          
          // Check if component is mounted using exposed API
          var isMounted = componentControls.isMounted ? componentControls.isMounted() : false;
          var vueContainer = $('#' + selectorId);
          var hasContent = vueContainer.find('.fs-vue-view, .vue-wrapper, [data-v-app]').length;
          
          if (hasContent || isMounted) {
            messageSent = true;
            var selectedRecords = getSelectedRecordsFromDOM();
            var displayIdList = getDisplayIdList();
            
            window.dispatchEvent(new CustomEvent('fs-vue-mfe-post-message', {
              detail: {
                actionName: 'open',
                data: { 
                  displayIds: displayIdList,
                  selectedRecords: selectedRecords
                },
                selector: selectorId
              }
            }));
          } else {
            setTimeout(checkComponentReady, 200);
          }
        };
        
        setTimeout(checkComponentReady, 500);
      }

      $(document).on('click', '.associate-ci-form .close-sideModal', function(e){
        unmountVueComponent(false);
      });
      
      // D42 Associate CI Button Handler
      $(document).on('click', "#itil_item_pmy,#itil_item_sec", function(e){
        e.preventDefault();
        e.stopPropagation();
        
        var componentControls = getComponentControls();
        if (!componentControls) {
          // Component controls should be initialized by the vue/d42_component partial
          // If not found, the partial may not be rendered on this page
          console.error('D42ComponentControls not found for selector:', selectorId, '- Make sure the D42 component partial is rendered on the page.');
          return;
        }
        proceedWithMount(componentControls);

        show_associate_asset_panel();
      });
      var associate_ci_sidepanel = new sideModal();
      var show_associate_asset_panel = function(){
        jQuery(this).addClass('disabled');
        associate_ci_sidepanel.initialize('associate-ci-form');
        var oldFjaxFunc = Fjax.afterNextPage;
        Fjax.afterNextPage = function() {    
          if(typeof oldFjaxFunc == "function")    
            oldFjaxFunc();
          associate_ci_sidepanel.destroy('associate-ci-form');                
        }  
      }
      
      // D42 Message Event Listener
      window.addEventListener('fs-vue-mfe-message', function(event) {
        var data = event.detail.eventData;
        
        if (!data || !data.action) {
          return;
        }
        
        // Handle modal close
        if (data.action === 'closeAssociationView' || data.action === 'close') {
          unmountVueComponent();
          return;
        }
        
        // Handle CI association
        if (data.action === 'selectedRecords' || data.action === 'associate') {
          var payload = data.payload || {};
          var entityType = payload.entity || 'devices';
          
          var ids = [];
          var itemsWithNames = []; // Array of {id: number, name: string}
          
          // Extract IDs and names from payload.ids (array of objects with name.id and name.label)
          if (Array.isArray(payload.ids) && payload.ids.length) {
            payload.ids.forEach(function(item) {
              if (item && item.name && item.name.id && item.name.label) {
                var id = parseInt(item.name.id, 10);
                var name = item.name.label;
                if (!isNaN(id) && name) {
                  ids.push(id);
                  itemsWithNames.push({ id: id, name: name });
                }
              }
            });
          }
          
          if (!ids.length) {
            toastr.warning('Please select at least one item to associate.');
            $('.render-component.d42-vue-app').removeClass('show');
            return;
          }
          
          // Update hidden field with new IDs
          var hiddenFieldId = ENTITY_TO_FIELD_ID_MAP[entityType] || ENTITY_TO_FIELD_ID_MAP['devices'];
          var hiddenField = $('#' + hiddenFieldId);
          
          if (hiddenField.length) {
            var existingIds = D42Util.parseIdsFromString(hiddenField.val());
            var allIds = existingIds.concat(ids);
            var uniqueIds = allIds.filter(function(id, index, self) {
              return !isNaN(id) && self.indexOf(id) === index;
            });
            hiddenField.val(uniqueIds.join(','));
          }
          
          // Use names directly from payload
          var normalizedEntityType = normalizeEntityType(entityType);
          var associateCiList = $('.associate_ci_list');
          
          itemsWithNames.forEach(function(item) {
            var rowId = 'row_' + normalizedEntityType + '_' + item.id;
            
            // Skip if already exists
            if ($('#' + rowId).length) {
              return;
            }
            
            var escapedName = $('<div>').text(item.name).html();
            var itemHtml = '<div class="associate_ci_item" id="' + rowId + 
              '" data-entity-type="' + normalizedEntityType + 
              '" data-entity-id="' + item.id + '">' +
              '<span>' + escapedName + '</span>' +
              '<span class="icon-minus delete-row delete_btn d42-delete-handler"></span>' +
              '</div>';
            associateCiList.append(itemHtml);
          });
          
          // Update UI visibility
          unmountVueComponent();
        }
      });
    }
  };
  
  // Export helper functions for use in templates
  window.D42TemplateAssociation.removeIdFromHiddenField = function(entityType, entityId) {
    if (!entityType || !entityId) return;
    
    var hiddenFieldId = ENTITY_TO_FIELD_ID_MAP[entityType];
    var hiddenField = $('#' + hiddenFieldId);
    
    if (hiddenField.length) {
      var existingIds = D42Util.parseIdsFromString(hiddenField.val());
      var idNum = parseInt(entityId, 10);
      
      if (!isNaN(idNum)) {
        existingIds = existingIds.filter(function(id) {
          return id !== idNum;
        });
        hiddenField.val(existingIds.join(','));
      }
    }
  };
  
  window.D42TemplateAssociation.isValidRequestId = function(requestId) {
    return requestId && /^\d+$/.test(String(requestId));
  };
  
  /**
   * Handle UI updates after deleting a CI item
   * @param {$} deleteButton - The delete button element
   */
  function afterDelete(deleteButton) {
    var row = deleteButton.closest('div.associate_ci_item');
    var associateCiList = row.parent();
    
    // Update UI visibility
    if (associateCiList.find('div.associate_ci_item').length === 1) {
      $('#itil_item_sec, h3.main-title').hide();
      $('.item-list').find('span.no-data').show();
    }
    
    // Remove the row
    row.remove();
  }
  
  /**
   * Initialize delete row handler for D42 CI items
   * Uses event delegation to handle dynamically added items
   */
  function initDeleteRowHandler() {
    // Remove any existing handler to avoid duplicates
    $(document).off('click', '.delete-row.d42-delete-handler');
    
    // Add handler with namespace for easy removal
    $(document).on('click', '.delete-row.d42-delete-handler', function(e) {
      e.preventDefault();
      e.stopPropagation();
      
      var deleteButton = $(this);
      var itemElement = deleteButton.closest('div.associate_ci_item');
      var entityType = itemElement.data('entity-type');
      var entityId = itemElement.data('entity-id');
      var requestId = itemElement.data('request-id');
      
      if (!entityType || !entityId) {
        console.warn('D42 delete: Missing entity type or ID');
        return;
      }
      
      if (requestId && window.D42TemplateAssociation.isValidRequestId(requestId)) {
        // Delete from server if requestId exists
        $.ajax({
          url: '/api/_/cmdb_request/' + requestId + '/destroy',
          type: 'DELETE',
          success: function() {
            window.D42TemplateAssociation.removeIdFromHiddenField(entityType, entityId);
            afterDelete(deleteButton);
          },
          error: function() {
            toastr.error(I18n.t('js_translations.common.something_went_wrong'));
          }
        });
      } else {
        // Just remove from UI and hidden fields (for new items not yet saved)
        window.D42TemplateAssociation.removeIdFromHiddenField(entityType, entityId);
        afterDelete(deleteButton);
      }
    });
  }
  
  // Initialize delete handler when module loads
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', initDeleteRowHandler);
  } else {
    initDeleteRowHandler();
  }
  
})(window.jQuery);
