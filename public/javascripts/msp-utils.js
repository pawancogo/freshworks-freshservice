/**
 * Common utility functions for MSP-specific features like workspace modals,
 * pagination, and workspace rendering
 */
var MSP_UTILS = (function($) {
  var methods = {};

  /**
   * Initialize and display the applicable workspaces modal with pagination
   * @param {Object} options - Configuration options
   * @param {string} options.modalId - The ID of the modal element
   * @param {number} options.itemId - The catalog item ID
   * @param {string} options.itemName - The name of the catalog item
   * @param {number} options.totalClients - Total number of applicable clients
   */
  methods.initApplicableWorkspacesModal = function({ modalId, itemId, itemName, totalClients }) {
    var contentId = '#' + modalId + '-content';
    var template = HBSUtils.getTemplate('service_catalog/applicable_workspaces')({
      itemName: itemName,
      totalClients: totalClients
    });
    jQuery(contentId).html(template);

    var $scrollContainer = jQuery(contentId).find('.workspaces-list-container');
    var $modal = jQuery('#' + modalId);
  
    $scrollContainer.html(
      '<div class="workspaces-loading" role="status" aria-live="polite">' +
        '<i class="ficon-spinner ficon-spin"></i> ' +
        '<span>' + I18n.t('js_translations.loading') + '</span>' +
      '</div>'
    );

    // Initialize pageless with server-side pagination
    $scrollContainer.pageless({
      container: $scrollContainer,
      url: '/api/_/catalog/service-items/' + itemId + '/applicable-workspaces',
      currentPage: 0, // Start from 0, first request will be page 1
      totalPages: Infinity, // Set high initially to prevent premature stopping
      distance: 60,
      loaderMsg: I18n.t('js_translations.loading'),
      pagination: null,
      params: {},
      dataType: 'json',
      
      scrape: function(response) {
        if (response.meta && response.meta.has_next === false) {
          jQuery.extend(this, { totalPages: this.currentPage });
        }
        
        var isInitialLoad = this.currentPage === 1;
        
        if (isInitialLoad) {
          $scrollContainer.find('.workspaces-loading').remove();
        }
        
        var html = methods.renderWorkspacesList(response, isInitialLoad);
        
        if (html) {
          if (isInitialLoad) {
            $scrollContainer.append(html);
          } else {
            $scrollContainer.children('.workspaces-list').append(html);
          }
        }
        
        return false;
      },
      
      error: function(xhr) {
        $scrollContainer.find('.workspaces-loading').remove();
        jQuery('#pageless-loader').remove();

        var ERROR_HTML = '<div class="error-message">' +
          '<i class="ficon-warning"></i> ' +
          I18n.t('js_translations.common.something_went_wrong') +
        '</div>';
        
        var isInitialLoad = this.currentPage === 1;
        
        if (isInitialLoad) {
          $scrollContainer.html(ERROR_HTML);
        } else {
          $scrollContainer.append(ERROR_HTML);
        }
      }
    });

    $modal.off('hidden.bs.modal').on('hidden.bs.modal', function() {
      $scrollContainer.unbind('.pageless');
      $scrollContainer.empty();
      jQuery('#pageless-loader').remove();
    });
  };

  /**
   * Render the workspaces list HTML
   * @param {Object} data - Response data containing workspace information
   * @param {Array} data.applicable_workspace_ids - Array of workspace objects
   * @param {boolean} isInitialLoad - Whether this is the initial load or pagination
   * @returns {string} HTML string for the workspaces list
   */
  methods.renderWorkspacesList = function(data, isInitialLoad) {
    const workspaces = data.applicable_workspace_ids;
    
    const content = workspaces.map(function(workspace) {
      const logoHtml = methods.renderWorkspaceLogo(workspace);
      const escapedName = escapeHtml(workspace.name || '');
      return '<div class="workspace-item">' +
               '<div class="workspace-logo-container">' + logoHtml + '</div>' +
               '<div class="workspace-label ellipsis">' + escapedName + '</div>' +
             '</div>';
    }).join('');
    
    return isInitialLoad ? '<div class="workspaces-list">' + content + '</div>' : content;
  };

  /**
   * Render a workspace logo using Handlebars helper
   * @param {Object} workspace - Workspace object
   * @param {string} workspace.workspace_logo - URL of the workspace logo
   * @param {string} workspace.name - Name of the workspace
   * @returns {string} HTML string for the workspace logo
   */
  methods.renderWorkspaceLogo = function(workspace) {
    var logoData = {
      workspace_logo: workspace.workspace_logo || null,
      name: workspace.name,
      logo_class: 'small-drop',
      show_name: false
    };
    
    return Handlebars.helpers.workspace_logo(logoData, "/images/fillers/profile_blank_thumb.gif").string;
  };

  return methods;
})(jQuery);

