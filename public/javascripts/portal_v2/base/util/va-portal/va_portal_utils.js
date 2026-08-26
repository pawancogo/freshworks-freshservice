/**
 * Virtual Agent Portal Utilities
 * Contains utility functions specific to VA portal functionality
 */
var VAPortalUtils = {

    /**
     * Show VA Portal with transition and search value
     * @param {HTMLElement} element - Source element that triggered the transition
     * @param {string} searchValue - Search query to pass to the MFE
     */
    showWithTransition: function (element) {
        page.show(PAGE_URLS.freddy_agent);
    },

    /**
     * Hide VA Portal and return to previous state
     */
    hide: function () {
        const searchOverlay = document.getElementById('search-layout-container');
        if (searchOverlay) {
            searchOverlay.remove();
        }
    }
}; 