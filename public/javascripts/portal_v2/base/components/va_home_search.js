/**
 * VA Portal Home Search Component
 * Handles the replacement and enhancement of the home search functionality
 */
function VAPortalHomeSearch() {
  this.elements = {};
  this.state = {
    prefersReducedMotion: false
  };
}

VAPortalHomeSearch.prototype = {
  // Constants
  SELECTORS: {
    homeSearch: '#banner-search',
    vaSearchInput: '#va-search-input-home',
    searchContainer: '.va-search-container-home',
    searchButton: '.search-submit',
    searchSuggestions: '.search-suggestions',
    searchPill: '.search-pill',
    animationAttribute: 'data-animation-state',
    searchTextBox: '.absolute-text-box'
  },
  SEARCH_PILL_CLASS: 'search-pill',
  searchInputHeight: {
    min: 48,
    max: 120
  },
  replaceHomeSearch: function () {
    var homeSearchElement = document.querySelector(this.SELECTORS.homeSearch);

    if(!homeSearchElement && homeSearchElement.dataset.vaSearch === 'true') return;

    homeSearchElement.outerHTML = PARTIALS.va_home_search({
      pills: VA_ON_PORTAL_CONSTANTS.HOME_SEARCH.pills
    });

    this.init();
  },

  init: function () {
    this.cacheElements();
    this.initializeState();
    this.attachEventListeners();
    this.setInitialSearchInputHeight();
    this.adjustSearchInputHeight();
  },

  /**
   * Cache DOM elements for performance
   */
  cacheElements: function () {
    var searchContainer = document.querySelector(this.SELECTORS.searchContainer);

    this.elements = {
      searchInput: document.querySelector(this.SELECTORS.vaSearchInput),
      searchContainer: searchContainer,
      searchTextBox: searchContainer ? searchContainer.querySelector(this.SELECTORS.searchTextBox) : null,
      searchButton: searchContainer ? searchContainer.querySelector(this.SELECTORS.searchButton) : null,
      searchSuggestions: document.querySelector(this.SELECTORS.searchSuggestions)
    };
  },

  initializeState: function () {
    this.state.prefersReducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  },

  attachEventListeners: function () {
    var searchInput = this.elements.searchInput;
    var searchButton = this.elements.searchButton;
    var searchSuggestions = this.elements.searchSuggestions;
    var searchTextBox = this.elements.searchTextBox;

    searchTextBox && searchTextBox.addEventListener('click', this.handleSearchTextBoxClick.bind(this));

    if (searchInput) {
      searchInput.addEventListener('input', this.handleSearchInput.bind(this));
      searchInput.addEventListener('focus', this.handleSearchFocus.bind(this));
      searchInput.addEventListener('blur', this.handleSearchBlur.bind(this));
      searchInput.addEventListener('keydown', this.handleSearchKeyDown.bind(this));
    }

    if (searchButton) {
      // Prevent input blur on button click to avoid container shrinking before click fires
      searchButton.addEventListener('mousedown', function(event) {
        event.preventDefault(); 
      });

      searchButton.addEventListener('click', this.handleSearchButtonClick.bind(this));
    }
    searchSuggestions && searchSuggestions.addEventListener('click', this.handleSearchSuggestionsClick.bind(this));
  },

  handleSearchTextBoxClick: function () {
    var searchInput = this.elements.searchInput;
    searchInput && searchInput.focus();
  },

  handleSearchInput: function () {
    var hasValue = this.elements.searchInput && this.elements.searchInput.value;
    var hasValueAfterTrim = hasValue && hasValue.trim();
    this.updateSearchButtonState(hasValueAfterTrim);
    this.adjustSearchInputHeight();
  },

  /**
   * Update search button enabled/disabled state
   */
  updateSearchButtonState: function (hasValue) {
    if (!this.elements.searchButton) {
      return;
    }

    if (hasValue) {
      this.elements.searchButton.removeAttribute('disabled');
    } else {
      this.elements.searchButton.setAttribute('disabled', 'disabled');
    }
  },

  handleSearchFocus: function () {
    this.adjustSearchInputHeight();
  },

  handleSearchBlur: function () {
    
    if (this.elements.searchInput) {
      this.elements.searchInput.style.height = 'auto';
    }
  },

  handleSearchKeyDown: function (event) {
    if (event.key === 'Enter' && !event.shiftKey) {
      event.preventDefault();
      this.performSearch();
    }
  },

  handleSearchButtonClick: function () {
    this.performSearch();
  },

  handleSearchSuggestionsClick: function (event) {
    var target = event.target;
    var parent = target.parentElement;
    var isSearchPillClicked = target.classList.contains(this.SEARCH_PILL_CLASS) || parent.classList.contains(this.SEARCH_PILL_CLASS);
    
    if (!isSearchPillClicked) return;

    var pillText = target.textContent;
    if (pillText) {
      pillText = pillText.trim ? pillText.trim() : pillText;
      this.navigateToVAPortal(pillText);
    }
  },

  performSearch: function () {
    var searchValue = this.elements.searchInput && this.elements.searchInput.value.trim();
    if (!searchValue) return;

    this.navigateToVAPortal(searchValue);
  },
  showVAPortal: function (searchQuery) {
    if (typeof window.showVAPortalWithTransition !== 'function') return;
    window.showVAPortalWithTransition(null, searchQuery);
  },

  /**
   * Navigate to VA Portal with search query
   */
  navigateToVAPortal: function (searchQuery) {
    DOC_BODY.setAttribute("data-freddy-home", "true");
    // Add inert attribute to page main & header to prevent focus on elements behind the Freddy search page
    PAGE_MAIN && PAGE_MAIN.setAttribute('inert', true);
    var headerMain = DOC_BODY.querySelector('#header-main');
    headerMain && headerMain.setAttribute('inert', true);
    
    if (document.startViewTransition && !this.state.prefersReducedMotion) {
      document.startViewTransition(this.showVAPortal.bind(this, searchQuery));
    } else {
      this.showVAPortal(searchQuery);
    }
  },

  setInitialSearchInputHeight: function(){
    var input = this.elements.searchInput;
    var searchContainer = this.elements.searchContainer;
    if(!input || !searchContainer) return;
    var hasAnnouncement = HOME_DATA && HOME_DATA.announcement && HOME_DATA.announcement[0];
    
    if(hasAnnouncement){
      searchContainer.classList.add('has-announcement');
      this.searchInputHeight.min = 24; //Single line
    }
  },

  adjustSearchInputHeight: function () {
    var input = this.elements.searchInput;
    if (!input) return;

    var minHeight = this.searchInputHeight.min;
    var maxHeight = this.searchInputHeight.max;

    // Reset to auto to shrink if text is deleted
    input.style.height = 'auto';

    var newHeight = input.scrollHeight;

    if (newHeight < minHeight) {
      newHeight = minHeight;
    } else if (newHeight > maxHeight) {
      newHeight = maxHeight;
    }

    input.style.height = newHeight + 'px';
  }
};