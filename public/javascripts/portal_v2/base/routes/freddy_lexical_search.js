function freddylexicalsearch() {
	portalSearch.call(this, 'lexical-search-container');
}

window.addEventListener('DOMContentLoaded', function() {

	freddylexicalsearch.prototype = Object.create(portalSearch.prototype);

	Object.assign(freddylexicalsearch.prototype, {
		openFromRoute: function (ctx) {
			this.isFromRoute = true;
			this.page = getParams(ctx.path).page || 1;
		
			this.routeCtx = ctx;
		
			this.init();
			/**
				* Page.js updates `routeCtx` before `location.pathname`.
				* This means `routeCtx.pathname` always reflects the most recent route,
				* while `location.pathname` may still hold the previous URL during transitions.
				* So we are preferring routeCtx
			*/
			var params = new URLSearchParams(this.routeCtx.querystring || window.location.search);
			var searchText = params.get('term') || '';
			var searchResultsTabs = new PortalTabs({tabSelector: '.search-result-container [role="tab"]', panelSelector: '.search-result-container [role="tabpanel"]',check: 'freddy_lexical_search' });
			searchResultsTabs.init();
			if (searchText.length) {
				this.setSearchTerm(searchText);
				this.currentTerm = searchText;
				if (this.getCurrentModule() === 'all-result')
					this.searchWith(searchText);
				else {
					this.showCurrentBlock('search-results');
					jQuery('#' + this.getCurrentModule()).trigger('click');
				}
			}
			document.title = I18n.t('portal.search.search_title') + " : " + PORTAL.name;
		},

		// Override init to skip recent searches and popular articles
		init: function () {
			this.isOpen = true;
			this.searchOverlay.classList.remove('hide');
			var sOverLay = this.searchOverlay;
			sOverLay.classList.add('show');
			
			this.elements.searchInput.focus();
		
			// Skip popular articles / recent searches
			this.showCurrentBlock('start-search');
		
			this.activePageState = {
				title: document.title,
				url: location.href.replace(location.origin, ''),
			};
		
			triggerFSEvent({ event: FSEVENTS.SEARCHOPEN });
		},

		// Override renderPopularAricles to do nothing
		renderPopularAricles: function () {
			// No-op
		},
	
		// Override showRecentSearches to do nothing
		showRecentSearches: function () {
			// No-op
		},
	
		// Override globalEscClose to prevent auto closing
		globalEscClose: function (e) {
			// Ignore ESC key completely
		},

		// Explicitly detach event listeners and timers for lexical/VA routes
		closeLexicalSearch: function () {
			// Clear any pending debounce
			clearTimeout(this.getResultTimer);

			// Re-resolve lexical overlay in case the node was replaced
			var overlayElement = (this.searchOverlay && document.getElementById(this.searchOverlay.id));
			if (overlayElement) {
				this.searchOverlay.removeEventListener('click', this.dynamicContentEventsFn);
			}
		}
	});
});

function lexicalSearchPage(ctx) {
	var lexicalSearch = new freddylexicalsearch();
	window.LEXICAL_SEARCH = lexicalSearch;
	setPageName(ctx);

	// document.title = I18n.t('portal.search.search_title') + " : " + PORTAL.name;
	lexicalSearch.openFromRoute(ctx);
	VAPortalUtils.hide();
}
