/**
 * Paginator constructor function to handle pagination logic and rendering.
 *
 * Usage:
 * var paginator = new Paginator({
 *     containerSelector: '.pagination-container',     // CSS selector for the pagination container
 *     pagerContainerSelector: '.pager-container',     // CSS selector for the pager container
 *     page: 1,                                        // Current page number, defaults to 1
 *     perPage: 50,                                    // Number of items per page, defaults to 30
 *     perPageOptions: [30, 50, 80, 100],              // Array of options for items per page
 *     totalCount: 1000,                               // Total number of items to paginate
 *     surroundCount: 5,                               // Number of pages to show around the current page
 *     fetchData: fetchDataFunction,                   // Function to fetch data for the given page and perPage values
 *     onPageChange: onPageChangeFunction,             // Callback function when the page changes
 *     onPerPageChange: onPerPageChangeFunction,       // Callback function when the perPage changes
 *     isPager: true,                                  // Flag to enable or disable the pager UI
 *     isPagination: true,                             // Flag to enable or disable the pagination UI
 *     paginationTemplate: paginationTemplateFunction, // Template function to render the pagination UI
 *     pagerTemplate: pagerTemplateFunction            // Template function to render the pager UI
 * });
*/

function Paginator(options) {
	var perPageOptions = [30, 50, 80, 100];
    this.containerSelector = options.containerSelector;
    this.pagerContainerSelector = options.pagerContainerSelector;
    this.page = options.page || 1;
    this.perPage = options.perPage || perPageOptions[0];
    this.perPageOptions = options.perPageOptions || perPageOptions;
    this.totalCount = options.totalCount || 0;
    this.surroundCount = options.surroundCount || 5;
    this.fetchData = options.fetchData;
    this.onPageChange = options.onPageChange;
    this.onPerPageChange = options.onPerPageChange;
    this.isPager = options.isPager;
    this.isPagination = options.isPagination;
    this.paginationTemplate = options.paginationTemplate;
    this.pagerTemplate = options.pagerTemplate;

    this._totalPages = this.totalPages();

    this.render('attach-events');
}

Paginator.prototype.render = function(attachEvents) {
    if (this.isPager) {
        var pagerContainer = jQuery(this.pagerContainerSelector);;
        this.renderPager(pagerContainer);
        if (attachEvents) this.attachPagerEvents(pagerContainer);
    }
    if (this.isPagination) {
        var paginationContainer = jQuery(this.containerSelector);
        this.renderPagination(paginationContainer);
        if (attachEvents) this.attachPaginationEvents(paginationContainer);
    }
};

Paginator.prototype.updateTotalPages = function() {
    this._totalPages = this.totalPages();
};

Paginator.prototype.renderPager = function(container) {
	if (this.totalCount == 0) return;
    var context = {
        page: this.page,
        totalPages: this._totalPages,
        start: (this.page - 1) * this.perPage + 1,
        end: Math.min(this.page * this.perPage, this.totalCount),
        totalCount: this.totalCount,
        isLeftDisable: this.isLeftDisable(),
        isRightDisable: this.isRightDisable()
    };
    container.html(this.pagerTemplate(context));
};

Paginator.prototype.renderPagination = function(container) {
	if (this.totalCount <= this.perPageOptions[1]) return;

	var isLeftDisable = this.isLeftDisable();
	var isRightDisable = this.isRightDisable();

	var isModernUIEnabled = window.mode === 'modern-ui';
	
	var context = {
        page: this.page,
        perPage: this.perPage,
        totalPages: this._totalPages,
        totalCount: this.totalCount,
        visiblePages: this.visiblePages(),
        perPageOptions: this.perPageOptions,
        isLeftDisable: isLeftDisable,
        isRightDisable: isRightDisable,
        showPagination: !isLeftDisable || !isRightDisable,
        isModernUI: isModernUIEnabled
        // TODO [CLEANUP_CLASSIC_UI]: Remove the flag check when classic UI is sunset
    };
    container.html(this.paginationTemplate(context));

    container.find('.pagination-count').select2({
        minimumResultsForSearch: -1,
        formatSelection: function(result, container, query) {
            return I18n.t('js_translations.common.showing_per_page', { count: result.id });
        }
    });
};

Paginator.prototype.attachPagerEvents = function(container) {
    var self = this;

    container.off('.paginator');
    container.on('click.paginator', '.previous', function() {
        if (self.page > 1) {
            self.setPage(self.page - 1);
        }
    });

    container.on('click.paginator', '.next', function() {
        if (self.page < self._totalPages) {
            self.setPage(self.page + 1);
        }
    });
};

Paginator.prototype.attachPaginationEvents = function(container) {
    var self = this;

    container.off('.paginator');
    container.on('click.paginator', '.previous', function() {
        if (self.page > 1) {
            self.setPage(self.page - 1);
        }
    });

    container.on('click.paginator', '.next', function() {
        if (self.page < self._totalPages) {
            self.setPage(self.page + 1);
        }
    });

    container.on('click.paginator', '.page', function() {
        var page = parseInt(jQuery(this).text());
        self.setPage(page);
    });

    container.on('change.paginator', '.pagination-count', function() {
        var perPage = parseInt(jQuery(this).val());
        self.setPerPage(perPage);
    });
};

Paginator.prototype.totalPages = function() {
    return Math.ceil(this.totalCount / this.perPage);
};

Paginator.prototype.isLeftDisable = function() {
    return this.page <= 1;
};

Paginator.prototype.isRightDisable = function() {
    return this.page >= this._totalPages;
};

Paginator.prototype.visiblePages = function() {
    var totalPages = this._totalPages;
    var surroundCount = this.surroundCount;
    var page = this.page;

    page = page == undefined ? 1 : page;

    var pageFrom = page - surroundCount;
    var pageTo = page + surroundCount;

    if (pageTo > totalPages) {
        pageFrom -= pageTo - totalPages;
        pageTo = totalPages;
    }

    if (pageFrom < 1) {
        pageTo += 1 - pageFrom;
        pageFrom = 1;
        pageTo = pageTo > totalPages ? totalPages : pageTo;
    }

    var pages = Array.apply(null, Array(pageTo - pageFrom + 1)).map(
        function(val, i) { return i + pageFrom; }
    );

    if (pageFrom > 2) {
        pages.unshift('g');
    }

    if (pageFrom != 1) {
        pages.unshift(1);
    }

    if (pageTo < totalPages - 1) {
        pages.push('g');
    }

    if (totalPages != pageTo) {
        pages.push(totalPages);
    }

    return pages;
};

Paginator.prototype.setPage = function(page) {
	if (page == this.page) return;
    this.page = page;
    if (typeof this.onPageChange === 'function') {
        this.onPageChange(page);
    }
    this.fetchDataWrapper();
};

Paginator.prototype.setPerPage = function(perPage) {
    this.perPage = perPage;
    this.page = 1;
    this.updateTotalPages(); // Update total pages
    if (typeof this.onPerPageChange === 'function') {
        this.onPerPageChange(perPage);
    }
    this.fetchDataWrapper();
};

Paginator.prototype.fetchDataWrapper = function() {
    if (typeof this.fetchData === 'function') {
        this.render();
        this.fetchData(this.page, this.perPage, null, 'render-list');
    }
};
