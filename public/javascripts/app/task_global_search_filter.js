(function ($) {
    var taskGlobalSearchFilter;

    var TaskGlobalSearchFilter = function () {
        this.constant = {
            URL: window.location.origin + "/a/task-global-search-filter",
            eventChannel: "taskGlobalSearchFilter",
            eventActions: {
                CLOSE: 'close',
                SHOW_COMPONENT: 'show-component',
                UPDATED: 'updated'
            },
        };

        this.initIframe();
        this.initResetFilterHandler();
    };

    TaskGlobalSearchFilter.prototype = {
        /**
         * Expose mode property from parent window to iframe window
         * Used for UI mode detection in the iframe component
         * @param {Window} iframeWindow - The iframe's content window
         */
        exposePropertiesToIframe: function(iframeWindow) {
            if (!iframeWindow) return;
            
            if (window.mode && !iframeWindow.mode) {
                iframeWindow.mode = window.mode;
            }
        },

        initIframe() {
            var self = this;
            var iframeUrl = this.constant.URL;
            // Read filter options from data attribute and construct URL if available
            var $sliding = jQuery('#sliding');
            var filterOptions = $sliding.length ? $sliding.data('task-filter-options') : null;
            if (filterOptions) {
                // Construct URL with filter options as query parameter
                iframeUrl += '?filter_options=' + encodeURIComponent(filterOptions);
            }
            
            this.iframeManager = new IframeManager({
                iframeId: "task-global-search-filter-pane",
                iframeClass: "fservice-app-in-iframe",
                appendToCont: $('body'),
                url: iframeUrl,
                eagerLoad: true,
                eventChannel: this.constant.eventChannel,
                eventActions: {
                    [this.constant.eventActions.CLOSE]:
                        this.onModalClose.bind(this),
                    [this.constant.eventActions.UPDATED]:
                        this.onModalUpdate.bind(this),
                },
            });
            
            // Expose window properties to iframe when it loads
            // This ensures view-query-form component can correctly detect the UI mode
            this.iframeManager.iframe.on('load', function() {
                try {
                    var iframeWindow = self.iframeManager.iframe[0].contentWindow;
                    self.exposePropertiesToIframe(iframeWindow);
                } catch (e) {
                    // If we can't access iframe window (cross-origin), ignore
                }
            });
        },

        onModalClose: function () {
            this.iframeManager.toggleIframe(false);
            $("body").removeClass("modal-in-iframe");
        },

        onModalUpdate: function(obj) {
            // Handle filter update from iframe
            if (obj && obj.action === 'save-filters' && obj.data) {
                var queryHash = obj.data.queryHash;
                
                // Call API to search tasks with filters and close the modal
                this.performSearch(queryHash);
                this.onModalClose();
            }
        },

        getSearchTerm: function() {
            // Get the search term from the search input
            var searchInput = jQuery("#sticky_header .search_head .search-input");
            return searchInput.length ? searchInput.val() : '';
        },

        performSearch: function(queryHash) {
            var self = this;
            var searchTerm = this.getSearchTerm();
            var apiData = {
                term: searchTerm,
                data_hash: JSON.stringify(queryHash || [])
            };

            jQuery.ajax({
                url: "/search/tasks",
                type: "POST",
                dataType: "json",
                data: apiData,
                success: function(data) {
                    self.updateSearchResults(data);
                    self.updateFilterUIState(queryHash || []);
                },
                error: function() {
                    // Update filter UI state even on error for reset case
                    if (!queryHash || queryHash.length === 0) {
                        self.updateFilterUIState([]);
                    }
                }
            });
        },

        updateSearchResults: function(data) {
            // Update the search results container
            jQuery("#result-wrapper").html("<div id='search-page-results'></div>");
            
            // Initialize search results page
            window.SEARCH_RESULTS_PAGE = {
                data: data,
                initializeSearchPageDefaults: function() {
                    window['search_page'] = new window.SearchResults();
                    window['search_page'].asyncRender();
                }
            };
            window.SEARCH_RESULTS_PAGE.initializeSearchPageDefaults();
        },

        updateFilterUIState: function(queryHash) {
            // Update filter button and reset filter visibility
            var hasFilters = queryHash && queryHash.length > 0;
            
            if (hasFilters) {
                jQuery("#reset_filter").removeClass("hide");
                jQuery(".page-filter").addClass("filter_applied");
                jQuery(".page_info").addClass("mr160");
            } else {
                jQuery("#reset_filter").addClass("hide");
                jQuery(".page-filter").removeClass("filter_applied");
                jQuery(".page_info").removeClass("mr160");
            }
        },

        resetFilters: function() {
            // Notify iframe to clear appliedQueryHash in controller
            this.iframeManager.triggerIframeEvent(
                this.constant.eventActions.UPDATED,
                {
                    action: 'reset-filters',
                    data: { queryHash: null }
                }
            );
            
            // Reload search results without filters (empty queryHash)
            this.performSearch([]);
        },

        initResetFilterHandler: function() {
            var self = this;
            // Handle reset filter click - remove existing handlers and add our own handler
            jQuery(document).off('click.taskGlobalSearchFilter', '#reset_filter a').on('click.taskGlobalSearchFilter', '#reset_filter a', function(e) {
                e.preventDefault();
                e.stopPropagation();
                self.resetFilters();
                return false;
            });
        },

        showIframePanel: function () {
            this.iframeManager.toggleIframe(true);
            $("body").addClass("modal-in-iframe");
            this.iframeManager.triggerIframeEvent(
                this.constant.eventActions.SHOW_COMPONENT
            );
        },
    };

    $LAB.script(LAB_URL_LIST.iframe_manager).wait(function () {
        if (!taskGlobalSearchFilter) {
            taskGlobalSearchFilter = new TaskGlobalSearchFilter();
        }
        
        // Handle clicks on #sliding when on tasks search page
        // Check data-search-view attribute to determine if it's tasks
        jQuery(document).off('click.taskFilter', '#sliding').on('click.taskFilter', '#sliding', function(e) {
            var $sliding = jQuery(this);
            var searchView = $sliding.data('search-view') || $sliding.attr('data-search-view');
            
            if (searchView === 'tasks') {
                e.stopImmediatePropagation(); // Prevent other handlers from executing
                taskGlobalSearchFilter.showIframePanel();
                return false;
            }
        });
    });
})(jQuery);