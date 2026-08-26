var FWAnalyticsSequentialPageLoad = false;

/**
 * Check if freddy agent is enabled and hide it if necessary
 * @param {Object} ctx - Page context
 * @param {Function} next - Callback to proceed to next route handler
 * @returns {boolean} - True if freddy agent was handled, false otherwise
 */
function handleFreddyAgentIfEnabled(ctx, next) {
  if(window.FEATURES.freddy_agent_enabled) {
    hideFreddyAgent(ctx, next);
    return true;
  }
  return false;
}

function setPageConfigs(ctx, next){
  handleServiceCatalogPageSearchRedirect();
  if(hasAccess(ctx)){
    FWAnalyticsSequentialPageLoad && window.FW_RUM_SSR_ADAPTER.registerRouteTransition(ctx.pathname);
    
    // Handle freddy agent if enabled - return early if handled
    if (handleFreddyAgentIfEnabled(ctx, next)) {
      return;
    }
    next();
  }
}

// As this function is called for search redirects as well, passing the context there causes double load
// Hence have skipped passing the context here and handled the context check there.
function handleServiceCatalogPageSearchRedirect() {
  if(CURR_PAGE_CONTEXT && CURR_PAGE_CONTEXT.ctx && isServiceCatalogPageSearchRedirect(CURR_PAGE_CONTEXT.ctx)){
    destroyCatalogList();
  }
}

function isServiceCatalogPageSearchRedirect(ctx){
  return ctx.path && ctx.path.includes("/support/catalog/items")
      && document.location.pathname.includes("/support/search")
}

function redirectToV1Layout(ctx) {
  window.location.href = ctx.path;
}

function redirectToAgentPortal(){
  window.location.href = '/support/agent_portal/view';
}

// Instrumentation
$(document).on('PageChange', function(ev) {
  FWAnalyticsSequentialPageLoad && window.FW_RUM_SSR_ADAPTER.resolveRouteTransition(window.location.href, ev.detail.pathname);
  FWAnalyticsSequentialPageLoad = true;
});

$(document).on('PageUpdate', function(ev) {
  window.FW_RUM_SSR_ADAPTER.resolveHeroRendered();
});
