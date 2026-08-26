/**
 * Virtual Agent Portal Route Handler
 * Manages the virtual agent interface display and navigation
 */

/**
 * Virtual Agent Portal Controller
 * @param {Object} ctx - Page context object
 */
function vaOnPortal(ctx) {
    var context = ctx;

    // Constants
    var VA_CONSTANTS = {
        CONTAINER_ID: 'freddy-page',
        BACK_BUTTON_ID: 'va-back-button',
        DOM_READY_DELAY: 50,
        ASK_FREDDY_BUTTON_ID: 'ask-freddy-button',
        SEARCH_RESULTS_BUTTON_ID: 'search-results-button',
        LEXICAL_SEARCH_CONTAINER_ID: 'lexical-search-container',
        CONTENT_CONTAINER_ID: 'freddy-agent-content-container'
    };

    var portalTabs;

    /**
     * Check if there's page history to navigate back to
     * @returns {boolean}
     */
    var hasPageHistory = function () {
        return CURR_PAGE_CONTEXT && CURR_PAGE_CONTEXT.prevCtx;
    };

    /**
     * Hide and empty the main page content
     */
    var hideMainPage = function () {
      if (PAGE_MAIN && !DOC_BODY.hasAttribute("data-freddy-home")) {
        PAGE_MAIN.innerHTML = '';
        PAGE_MAIN.style.display = 'none';
      }
    };

    /**
     * Handle tab click events
     */
    var handleTabClick = function (event) {
        var clickedTab = event.target;
        if (!clickedTab.classList.contains('btn')) {
            return;
        }
        
        var tabId = clickedTab.id;

        hideMainPage();
        
        // Get the parent container
        var container = document.getElementById(VA_CONSTANTS.CONTAINER_ID);
        if (!container) return;

        // Get current state to prevent redundant clicks
        var currentDataShow = container.getAttribute('data-show');
        var currentPath = window.location.pathname;

        // Prevent multiple clicks on the same tab
        if (tabId === VA_CONSTANTS.ASK_FREDDY_BUTTON_ID) {
            // Prevent click if already on freddy tab and freddy page
            if (currentDataShow === 'freddy' && currentPath === '/support/freddy') {
                return;
            }
            container.setAttribute('data-show', 'freddy');
            page.replace('/support/freddy');
        } else if (tabId === VA_CONSTANTS.SEARCH_RESULTS_BUTTON_ID) {
            // Prevent click if already on search tab and search page
            if (currentDataShow === 'search' && currentPath === '/support/search') {
                return;
            }
            container.setAttribute('data-show', 'search');
            var searchValue = container.getAttribute('data-search-value');
            var searchUrl = '/support/search' + (searchValue ? '?term=' + encodeURIComponent(searchValue) : '');
            page.replace(searchUrl);
        }
    };

    /**
     * Attach tab click events handler directly
     */
    var attachTabClickEvents = function () {
        var tabsContainer = document.querySelector('.freddy-agent-tabs');
        if (tabsContainer && !tabsContainer.getAttribute('data-handle-click')) {
            // Store the handler reference on the element and add listener
            tabsContainer.addEventListener('click', handleTabClick);
            tabsContainer.setAttribute('data-handle-click', true)
        }
    };

    /**
     * Render the virtual agent template with animation
     */
    var renderTemplate = function () {
        try {
            hideMainPage();
            
            // Set initial state - default to freddy active using data-show pattern
            var container = document.getElementById(VA_CONSTANTS.CONTAINER_ID);
            if (container) {
                if(context.pathname === '/support/freddy') {
                    container.setAttribute('data-show', 'freddy');
                }
                else {
                    container.setAttribute('data-show', 'search');
                }
                activateCurrentSelectedTab(portalTabs);
            }
        } catch (error) {
            console.error('VA Portal: Failed to render template:', error);
        }
    }

    /**
     * Render the virtual agent interface
     */
    var render = function () {
        var headerData = {
            urls        : PAGE_URLS
        };
        renderTemplate();
        attachTabClickEvents();
        jQuery('#lexical-search-container').html(PAGES_TEMPLATES.search(headerData));
        
        // Update the back button href with the correct URL
        var backButtonElement = document.getElementById(VA_CONSTANTS.BACK_BUTTON_ID);
        
        if (backButtonElement) {
            var backURL = backButtonElement.getAttribute('data-back-value') || '/support/home';
            if(CURR_PAGE_CONTEXT && CURR_PAGE_CONTEXT.prevCtx && !([PAGE_URLS.search_show, PAGE_URLS.freddy_agent].includes(CURR_PAGE_CONTEXT.prevCtx.pathname))){
                backURL =  CURR_PAGE_CONTEXT.prevCtx.path;
            }
            backButtonElement.setAttribute('data-back-value', backURL);
            backButtonElement.href = backURL;
        }
        if(ctx){
            triggerFSEvent({
                event: FSEVENTS.PAGEUPDATE,
                detail: {
                    ctx: ctx,
                    page: PAGE_NAME[ctx.routePath],
                }
            });
        }
    };

    /**
     * Activate the freddy tab by default
     * @param {Object} portalTabs - The PortalTabs instance
     */
    var activateCurrentSelectedTab = function(portalTabs) {
        var freddyButton = document.getElementById(ctx.pathname.includes('/support/search') ? VA_CONSTANTS.SEARCH_RESULTS_BUTTON_ID : VA_CONSTANTS.ASK_FREDDY_BUTTON_ID);
        portalTabs.activateTab(freddyButton, false);
    };

    /**
     * Initialize the virtual agent portal
     */
    var init = function () {
        if (!PORTAL.logged_in){
            page.redirect(PAGE_URLS.login);
            return;    
        }
        if (!FEATURES.freddy_agent_enabled) {
            page.redirect(PAGE_URLS.search_show);
            return;
        }
        setPageName(context);
        portalTabs = new PortalTabs({ tabSelector: '.freddy-agent-tabs [role="tab"]' });
        portalTabs.init();
        activateCurrentSelectedTab(portalTabs);
        render();
        if(ctx.pathname.includes('/support/search')) {
            lexicalSearchPage(context);
        }
    };
    // Initialize immediately
    init();
}

/**
 * Hide the virtual agent and show main content
 * @param {Object} ctx - Page context
 * @param {Function} next - Callback to proceed to next route handler
 */
function hideFreddyAgent(ctx, next) {
    // URLs that should bypass freddy agent hiding (support dynamic URLs with IDs)
    var bypassUrls = [PAGE_URLS.announcements, PAGE_URLS.search_show, PAGE_URLS.freddy_agent];

    // Check if current page starts with any of the bypass URLs (with null safety)
    var shouldBypass = ctx.page.current && bypassUrls.some(function(url) {
        return ctx.page.current.startsWith(url);
    });

    if(shouldBypass){
        next();
        return;
    }

    var isSearchPage = ['/support/search', '/support/freddy'].includes(ctx.pathname);
    
    // Clean up DOM state
    hideFreddyUI();

    if (shouldUseViewTransition()) {
        document.startViewTransition(function(){
            completeFreddyTransition(next, isSearchPage);
        });
    }
    else {
        completeFreddyTransition(next, isSearchPage);
    }
}

function hideFreddyUI() {
    // Show main page content
    if (PAGE_MAIN) {
        PAGE_MAIN.style.display = '';
    }
}

function shouldUseViewTransition() {
    var prefersReducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    var freddyInHomePage = DOC_BODY.hasAttribute('data-freddy-home');
    
    return document.startViewTransition && 
           !prefersReducedMotion && 
           freddyInHomePage;
}

//Complete the freddy agent transition by calling next and cleaning up data attributes
function completeFreddyTransition(next, isSearchPage) {
    next();
    if (!isSearchPage) {
        DOC_BODY.removeAttribute('data-freddy-home');
        PAGE_MAIN && PAGE_MAIN.removeAttribute('inert');
        var headerMain = DOC_BODY.querySelector('#header-main');
        headerMain && headerMain.removeAttribute('inert');
    }
}