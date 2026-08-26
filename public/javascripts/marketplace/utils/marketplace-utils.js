var MarketplaceUtils = {
  /**
   * Builds the app URL from display name with optional workspace ID parameter
   * @param {string} displayName - The app's display name
   * @param {string|number} workspaceId - Optional workspace ID
   * @returns {string} URL-friendly app URL with workspace query param if provided
   */
  buildAppUrl: function(displayName, workspaceId) {
    var formattedUrl = displayName.replace(/&/g, "amp").replace(/[^\w\s]/g, "").trim().replace(/\s/g, "_").toLowerCase();
    return workspaceId ? formattedUrl + "?ws=" + workspaceId : formattedUrl;
  },

  /**
   * Checks if workspace level app installation is enabled
   * @returns {boolean} True if workspace level app installation is enabled
   */
  isWorkspaceLevelAppInstallationEnabled: function() {
    return window.marketplace_attributes && window.marketplace_attributes.workspace_level_app_installation_enabled;
  },

  /**
   * Sets the position of the full-page app workspace selector based on the navigation width
   * @param {boolean} waitForTopNavTransition - If true, waits for top nav transition to complete before positioning
   */
  setAppWorkspaceSelectorPosition: function(waitForTopNavTransition) {
    var topNav = jQuery('.top_nav_bg');
    var workspaceSelector = jQuery('.full-page-app-workspace-selector');
    
    if (topNav.length && workspaceSelector.length) {
      var updatePosition = function() {
        var workspaceSelectorPosition = topNav.outerWidth() + MarketplaceConstants.WORKSPACE_SELECTOR_LEFT_OFFSET;
        var isRTL = jQuery('html').attr('dir') === 'rtl';
        workspaceSelector.css(isRTL ? 'right' : 'left', workspaceSelectorPosition + 'px');
      };

      if (waitForTopNavTransition) {
        // Read transition duration from CSS variable
        var transitionDuration = parseInt(getComputedStyle(topNav[0]).getPropertyValue('--nav-transition-duration-in-ms')) || 0;
        setTimeout(updatePosition, transitionDuration + 10);
      } else {
        updatePosition();
      }
    }
  }
};
