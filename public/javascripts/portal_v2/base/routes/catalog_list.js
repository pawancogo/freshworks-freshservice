
function CatalogList(ctx) {
    this.ctx = ctx;
    this.iframe_req = portal.page_type && portal.page_type == 'freshdesk';
    if (this.iframe_req){
      this.iframe_query = '?'+ctx.querystring;
      this.api_base_url = API_URLS.catalog.list+this.iframe_query;
      jQuery(DOC_BODY).addClass('iframe-version');
    }
    else{
      this.api_base_url = API_URLS.catalog.list;
    }
    this.freddyTraceId = getParams().trace_id;
    setPageName(this.ctx);
    this.iFrameRequest = new iFrameRequest();

    //This code checks if the portal is customized (Ref https://confluence.freshworks.com/display/FRES/Service+Catalog+Sub+categories+in+New+Portal)
    this.isPortalCustomized = $('head #tmpl_category_list').length;
    //Portal customization should take precedence over category_hierarchy_allowed flag
    this.isCategoryHierarchyAllowed = TEMP_FLAGS.is_category_hierarchy_allowed && !this.isPortalCustomized;
    this._categoryFlattenMediaQueryList = window.matchMedia && window.matchMedia('(max-width: 768px)');
    this.isSmallScreen = !!(this._categoryFlattenMediaQueryList && this._categoryFlattenMediaQueryList.matches);
    this.shouldFlattenCategories = this.isCategoryHierarchyAllowed && this.isSmallScreen;

    this.CATEGORIES={
      ALL: 'all',
      POPULAR: 'popular'
    }
    this.GENERAL_CATEGORIES = Object.keys(this.CATEGORIES).map(function(key) {
      return this.CATEGORIES[key];
    }.bind(this));

    this.init();
}

CatalogList.prototype = {
  init: function(){
    $('main').html(PARTIALS.catalog_list_loader());
    this.bindCategoryFlattenViewportListener();
    this.loadCategories();
  },

  bindCategoryFlattenViewportListener: function() {
    if (!this.isCategoryHierarchyAllowed || !this._categoryFlattenMediaQueryList || this._categoryFlattenMediaQueryHandler) {
      return;
    }
    this._categoryFlattenMediaQueryHandler = debounce(this.applyCategoryFlattenModeFromViewport, 150, this);
    this._categoryFlattenMediaQueryList.addEventListener('change', this._categoryFlattenMediaQueryHandler);
  },

  unbindCategoryFlattenViewportListener: function() {
    if (!this._categoryFlattenMediaQueryHandler || !this._categoryFlattenMediaQueryList) {
      return;
    }
    this._categoryFlattenMediaQueryList.removeEventListener('change', this._categoryFlattenMediaQueryHandler);
    this._categoryFlattenMediaQueryHandler = null;
  },

  applyCategoryFlattenModeFromViewport: function() {
    if (window.catalogListActivePage !== this) {
      return;
    }
    var matchesSmallViewport = !!this._categoryFlattenMediaQueryList.matches;
    if (matchesSmallViewport === this.shouldFlattenCategories) {
      return;
    }
    this.isSmallScreen = matchesSmallViewport;
    this.shouldFlattenCategories = matchesSmallViewport;
    if (this.pageLessObj) {
      this.pageLessObj.destroy();
    }
    var catalogListItems = $("#catalog-list-items");
    if (catalogListItems.length) {
      catalogListItems.addClass("loading");
    }
    this.loadCategories();
  },

  loadCategories: function(){
    var selectedCategory = this.ctx.querystring.match(/category_id=([^&]*)/);
    selectedCategory = selectedCategory && selectedCategory[1];
    var queryParams=getParams(this.ctx.path);
    
    //*The below is added to handle customization changes. Say when ?category_id=all or popular is used as hyperlink in a card
    if(selectedCategory && this.GENERAL_CATEGORIES.indexOf(selectedCategory)!==-1){
      var url = this.ctx.pathname + '?' + selectedCategory + '=true';
      /**
       * We're using page.replace here because the page hasn't fully rendered yet. If we use page.redirect, it will trigger updateCategory, which expects an element that hasn't been rendered yet, leading to an error and halting the main thread.
       * passing false here, to not dispatch the new context created from the params we pass as we have respective details in the current context
       */
      page.replace(url, null, null, false);
    }

    if(selectedCategory && parseInt(selectedCategory)){
      this.catalog_list_url = this.api_base_url + "?category_id="+selectedCategory;
      this.category_id = parseInt(selectedCategory);
    }
    else{
      this.catalog_list_url = this.api_base_url;
      var isAllSelected = selectedCategory && selectedCategory===this.CATEGORIES.ALL || queryParams.all;
      //* 0 is used instead of 'popular' as 'popular' will be decided based on the api response
      this.category_id = isAllSelected && this.CATEGORIES.ALL || 0;
    }

    if (this.shouldFlattenCategories) {
      var separator = this.catalog_list_url.indexOf('?') !== -1 ? '&' : '?';
      this.catalog_list_url += separator + 'flatten_categories=true';
    }

    var apiConfig = {
      url: this.catalog_list_url,
      type : "GET",
      getPageData: this.shouldFlattenCategories ? false : true
    };
    performServerCall(apiConfig).then(this.postRender.bind(this));
  },

  postRender: function(response){
    this.data = response;

    if (this.iFrameRequest.postErrMessage(response)) {
      return false;
    }
    // categories update to have 'all' and selected
    this.data.categories.unshift({id: this.CATEGORIES.ALL, type: this.CATEGORIES.ALL, name: I18n.t('portal.catalog.all_items')});

    var selectedCategoryItems = this.data.items.catalog_items;
    var queryParams = getParams(this.ctx.path);
    var popularItems = this.data.items.popular;
    var hasPopularItems = popularItems && popularItems.length;
    var categoryType = hasPopularItems && this.CATEGORIES.POPULAR || this.CATEGORIES.ALL;

    if(hasPopularItems){
      this.data.categories.unshift({id: this.CATEGORIES.POPULAR, type: this.CATEGORIES.POPULAR, name: I18n.t('portal.catalog.popular_items')});
      !this.category_id && (selectedCategoryItems = popularItems);
    }
    
    if(!this.category_id && categoryType){
      this.category_id = categoryType;
      var url = this.ctx.pathname + '?' + categoryType + '=true';
      !queryParams[categoryType] && page.replace(url, null, null, false);
    }

    if (this.iframe_req) {
      var categoryId = this.category_id;
      var allCategory = this.CATEGORIES.ALL;
      this.data.categories.forEach(function(category) {
        category.selected = (categoryId && category.id === categoryId || !categoryId && category.id === allCategory);
        category.text = category.name;
      });
    }

    var pageConfig = {
      breadcrumbs: {
        list: [{
          url: PAGE_URLS.home,
          content: I18n.t('portal.home')
        },
        {
          url: this.ctx.pathname,
          content: I18n.t('portal.service_catalog'),
          lastLink: true
        }]
      },
      categories: (this.isPortalCustomized || this.shouldFlattenCategories) ? this.data.categories :  this.data.categories.filter(function(category){ 
        return category.root_level || ['popular', 'all'].includes(category.id);
      }),
      items: selectedCategoryItems,
      //*this.category_id shouldn't be updated to 'all' when v2_enhancements is not enabled as that will affect sub-category customization
      selectedCategory: this.category_id || this.CATEGORIES.ALL,
      iframe_request: this.iframe_req,
      iframe_query: this.iframe_query,
      freddyTraceId: this.freddyTraceId,
      isCategoryHierarchyAllowed: this.isCategoryHierarchyAllowed,
      categoryName: this.data.items.meta.category_name || I18n.t('portal.catalog.all_items')
    };

    var catalogItems = TEMP_FLAGS.portal_v2_enhancement ? pageConfig.items: pageConfig.items.catalog_items;

    unescapeSpecificValues(catalogItems, ['name', 'short_description']);
    unescapeSpecificValues(pageConfig.categories, ['name']);

    $(PAGE_MAIN).html(PAGES_TEMPLATES.catalog_list(pageConfig));
    if (this.iframe_req) {
      new AppMenuActions('#categories-list-select', this.onCategoryChange.bind(this));
    } else {
      var categorySelect = $('#categories-list-select');
      categorySelect.val(this.category_id || this.CATEGORIES.ALL);
      var _catalogList = this;
      categorySelect.on('change', function () {
        _catalogList.processCategoryChange($(this).val());
      });

      //If the category is expanded, focus subcategory when we give tab focus, if not focus on the catalog title
      if(!$('#categories-list li.active').attr('data-expanded')){
        $("#catalog-title").focus();
      }
      $("#list-category").text($("#categories-list li.active a").text());

      //On page refresh with parent category id which has no items, needs to hide the category name in the header which is not applicable to customziation
      var shouldHideTitle = this.isCategoryHierarchyAllowed && !catalogItems.length;
      $("#list-category").toggle(!shouldHideTitle);

      if(this.category_id===this.CATEGORIES.POPULAR){
        var categoryDesc = document.getElementById('category-list-desc');
        //*Adding additional categoryDesc falsy check as sub-category customization code doesn't have this element
        categoryDesc && categoryDesc.classList.remove('hide');
      }
    }
    
    var searchString = $("#search-string");
    var pageEle = this;
    searchString.keydown(function(e){
      var keyCode = (e.keyCode ? e.keyCode : e.which);
      if (keyCode === KEYS.ENTER) {
        pageEle.serviceItemSearch();
      }
    });
    new Sticky("#catalog-list-categories", {bottomStickyScroll: true});
    if(this.category_id!==this.CATEGORIES.POPULAR){
      this.initiatePageless();
    }
    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: this.ctx,
        page: PAGE_NAME[this.ctx.routePath],
        data: response
      }
    });

    jQuery(window).scroll(function() {
      if (jQuery(this).scrollTop() > jQuery('#message-banner').height()){  
        jQuery('#header-main').addClass("sticky");
      }
      else{
        jQuery('#header-main').removeClass("sticky");
      }
    });

    if (!this.iframe_req) {
      setTimeout(function() {
        var activeItem = document.querySelector("#categories-list li.active");
        if (activeItem) {
          activeItem.scrollIntoView({ behavior: "smooth", block: "nearest" });
        }
      }, 100);
    }

    this.overridesForCustomization(pageConfig.selectedCategory, pageConfig.categories);
  },

  onCategoryChange: function(el) {
      var value = el.target.id;
      this.updateCategoryMenuState(el.target);
      this.processCategoryChange(value);
  },

  serviceItemSearch: function(el) {
    page.redirect(this.getIframeURL());
  },

  getIframeURL: function() {
    var searchValue = $("#search-string").val();
    var catValue = $("#categories-list-select-options").find("[selected=true]").attr("id")
    var url = PAGE_URLS.catalog_item_show + this.iframe_query;
    if(catValue !== this.CATEGORIES.ALL && catValue !== "") {
      url = url.replace(/([?/&])category_id=([0-9])/gm, "");
      url+='&category_id=' + catValue;
    }
    if(searchValue) {
      url = url.replaceAll(/([?/&])search_term=([^&]*)/gm, "");
      url+="&search_term="+searchValue;
    }
    return url;
  },

  processCategoryChange: function(value) {
    $("#catalog-list-items").addClass("loading");
    if (this.iframe_req){
      page.redirect(this.getIframeURL());
    }else{
      //*category_id || popular || all
      var queryParams = (parseInt(value) && ('?category_id='+value)) || ('?'+value+'=true');
      var url = PAGE_URLS.catalog_item_show+queryParams;
      page.redirect(url);
    }
  },

  updateCategoryMenuState: function(el) {
    $(el).addClass("selected");
    var header = $(el).closest(".menu-container").find(".menu-trigger");
    header.html("<h2 class='curr-selected-text'>"+ $.trim(header.text()) +"</h2>");
  },

  initiatePageless: function(){
    var pagelessConfig = {
      container: document.getElementById("list-items"),
      scrollContainer: document,
      ajaxURL: this.catalog_list_url,
      templateName: "catalog_items",
      resultKey: "items",
      meta: this.data.items.meta,
      preLoad: true,
      templateParams: {
        iframe_request: this.iframe_req,
        iframe_query: this.iframe_query,
        freddyTraceId: this.freddyTraceId
      },
      processResults: function(results) {
        unescapeSpecificValues(results.catalog_items, ['name', 'short_description']);
        return results;
      }
    };
    this.pageLessObj = new FsPageless(pagelessConfig);
  },

  renderTemplate: function(parentLi, response){
    var container = parentLi.find("> .children-container");

    var template = PARTIALS.category_list({
      categories: response.data,
    });
    container.html(template);
    if(response.meta.show_more) {
      var showMoreDiv = $('<div class="show-more-btn">' + I18n.t('portal.common.show_more') + ' <i class="ficon-chevron-down"></i></div>');

      container.append(showMoreDiv);
      // Store the last_seen_id for load more
      container.attr('data-next-page-id', response.meta.next_page);
      container.attr('data-category-id', parentLi.attr('data-category-id'));
      
      // Add click handler for show more
      var self = this;
      showMoreDiv.off('click').on('click', function() {
        self.loadMoreCategories(container);
      });
    }
  },

  fetchAndRenderChildren: function(parentLi, childContainer, category_id, categoryDom) {
    var self = this;
    var childCategoriesloaded = childContainer.attr('data-loaded') === "true";

    //If child categories is not fetched before, hitting api to fetch child categories
    if (!childCategoriesloaded) {
      var apiConfig = {
        url: API_URLS.catalog.child_category.replace('[category_id]', category_id),
        type : "GET"
      };
      var template = PARTIALS.options_loader();
      childContainer.html(template);
      var loader = childContainer.find('.results-loader');

      //show the loader to sub categories
      loader.show();

      performServerCall(apiConfig).then(function(response){
        // Store category_id in parentLi for later use
        parentLi.attr('data-category-id', category_id);
        self.renderTemplate(parentLi, response);
        childContainer.attr('data-loaded', true)
        categoryDom
          .find('i.ficon-square-plus')
          .addClass('ficon-square-minus')
          .removeClass('ficon-square-plus')
          .attr('aria-label', I18n.t('portal.aria.collapse_category_icon'));
      }).finally(function() {
        //hide the loader to sub categories
        loader.hide();
      });
    } else {
      //If already fetched, we have to just display it, and change plus icon to minus icon
      categoryDom
        .find('i.ficon-square-plus')
        .removeClass('ficon-square-plus')
        .addClass('ficon-square-minus')
        .attr('aria-label', I18n.t('portal.aria.collapse_category_icon'));
      childContainer.show();
    }
  },

  loadMoreCategories: function(container) {
    var categoryId = container.attr('data-category-id');
    var nextPageId = container.attr('data-next-page-id');
    // Show loader
    var template = PARTIALS.options_loader();
    var loaderDiv = $('<div class="more-categories-loader">' + template + '</div>');
    var showMoreEl = container.find('> .show-more-btn');

    container.append(loaderDiv);
    // Remove the show more button temporarily
    showMoreEl.hide();

    var loader = loaderDiv.find('.results-loader');
    //show the loader to when show more is clicked
    loader.show();
    
    var apiConfig = {
      url: API_URLS.catalog.child_category.replace('[category_id]', categoryId) + '?page=' + nextPageId,
      type: "GET"
    };
    
    performServerCall(apiConfig).then(function(response) {
      // Remove loader
      loaderDiv.remove();
      
      // Append new categories to existing container
      var newTemplate = PARTIALS.category_list({
        categories: response.data,
      });
      container.append(newTemplate);
      
      // Update last_seen_id for next pagination
      if (response.meta.next_page) {
        container.attr('data-next-page-id', response.meta.next_page);
      }
      
      // Show show more button again if there are more items
      if (response.meta.show_more) {
        container.append(showMoreEl[0]);
        showMoreEl.show();
      }
    }).catch(function() {
      // Remove loader
      loaderDiv.remove();
      container.find('> .show-more-btn').show();
    });
  },

  loadChildCategories: function(category_id, categoryDom) {
    //prevent fetching child categories for all service item, popular and category which has no child items
    var isCategoryHasFolderIcon = categoryDom.find(".ficon-folder").length;
    if(category_id === this.CATEGORIES.ALL || category_id === this.CATEGORIES.POPULAR || !this.isCategoryHierarchyAllowed || isCategoryHasFolderIcon) {
      return;
    }

    var parentLi = $(categoryDom).parent('li');
    var isCategoryExpanded = parentLi.attr('data-expanded') === "true";
    var childContainer = parentLi.find('> .children-container');

    //If categories is already expanded, we have to change minus icon to plus icon and hide child categories
    if(isCategoryExpanded) {
      parentLi.attr('data-expanded', false);
      categoryDom
        .find('i.ficon-square-minus')
        .removeClass('ficon-square-minus')
        .addClass('ficon-square-plus')
        .attr('aria-label', I18n.t('portal.aria.expand_category_icon'));
      childContainer.hide();
      return;
    }
    parentLi.attr('data-expanded', true);
    this.fetchAndRenderChildren(parentLi, childContainer, category_id, categoryDom)
  },

  updateCategory: function(newCtx) {
    this.ctx = newCtx;
    var queryParams = getParams(newCtx.path)
    var catIdParam = queryParams.category_id;

    this.category_id = parseInt(catIdParam) || (queryParams.popular && this.CATEGORIES.POPULAR) || this.CATEGORIES.ALL;

    if(this.GENERAL_CATEGORIES.indexOf(catIdParam)!==-1) {
      var url = this.ctx.pathname + '?' + catIdParam + '=true'
      page.redirect(url);
      return;
    }

    var catCheck = this.category_id;
    var categoryDom = $('#categories-list a[data-id="' + this.category_id + '"]');
    var categoriesSelect = $('#categories-list-select');
    var categoryValue = categoriesSelect.val();
    $("#list-category").text($(categoryDom).text());
    
    var categoryDesc = document.getElementById('category-list-desc');
    if(catCheck===this.CATEGORIES.POPULAR){
      categoryDesc && categoryDesc.classList.remove('hide');
    }
    else{
      categoryDesc && categoryDesc.classList.add('hide');
    }

    $("#categories-list li.active").removeClass("active").attr("aria-current", false);
    $(categoryDom).parent('li').addClass("active").attr("aria-current", true);
    if(categoryValue != catCheck) {
      categoriesSelect.val(catCheck);
    }
    $("#catalog-list-items").addClass("loading");
    this.loadCategoryItem(this.category_id);
    this.loadChildCategories(this.category_id, categoryDom);
  },

  loadCategoryItem: function(category_id) {
    if(this.pageLessObj){
      this.pageLessObj.destroy();
    }
    this.category_id = category_id;
    this.api_base_url = this.api_base_url.replace(/([?/&])category_id=([0-9])/gm, ""); // cleanup existing category_id query

    if(parseInt(this.category_id)){
      var categoryQueryPrefix = (this.api_base_url.indexOf("?") != -1) ? "&category_id=" : "?category_id=";
      this.catalog_list_url = this.api_base_url + categoryQueryPrefix + this.category_id;
      this.path_url = PAGE_URLS.catalog_item_show + categoryQueryPrefix + this.category_id;
    } else{
      this.catalog_list_url = this.api_base_url;
      this.path_url = PAGE_URLS.catalog_item_show;
    }

    if(this.category_id!==this.CATEGORIES.POPULAR){
      var querySeperator = (this.catalog_list_url.indexOf("?") != -1 && '&') || '?';
      this.catalog_list_url = this.catalog_list_url+querySeperator+'popular=false';
    }

    if(this.ctx.querystring.match(/search_term/)) {
      var term = this.ctx.querystring.match(/search_term=([^&]*)/);
      var termKey = (this.api_base_url.indexOf("?") != -1) ? "&search_term=" : "?search_term=";
      this.catalog_list_url = this.catalog_list_url + termKey + term[1];
      $("#search-string").val(term[1]);
    }

    var apiConfig = {
      url: this.catalog_list_url,
      type : "GET"
    };

    performServerCall(apiConfig).then(function(response){
      this.data = response;
      if (this.iFrameRequest.postErrMessage(response)){
        return false;
      }

      var catalogItems = response.items.catalog_items;
      var hasPopularItems = response.items.popular && response.items.popular.length;
      var isPopular = this.category_id===this.CATEGORIES.POPULAR;

      if(isPopular && hasPopularItems){
        catalogItems = response.items.popular;
      }
      else if(isPopular){
        page.redirect(this.ctx.pathname+'?all=true');
      }

      unescapeSpecificValues(catalogItems, ['name', 'short_description']);

      //If category has no items, we need  not to show the header title, it is applicable only to non portal customized account
      var shouldHide = this.isCategoryHierarchyAllowed && !catalogItems.length;
      $("#list-category").toggle(!shouldHide)

      var template = PARTIALS.catalog_items({
        catalog_items: catalogItems,
        iframe_request: this.iframe_req,
        iframe_query: this.iframe_query,
        freddyTraceId: this.freddyTraceId,
        isCategoryHierarchyAllowed: this.isCategoryHierarchyAllowed,
        categoryName: response.items.meta.category_name || I18n.t('portal.catalog.all_items')
      })
      $("#list-items").html(template);
      $("#catalog-list-items").removeClass("loading");
      if(this.category_id!==this.CATEGORIES.POPULAR){
        this.initiatePageless();
      }
      $(document).scrollTop(0);

      //If the category is expanded, focus subcategory when we give tab focus, if not focus on the catalog title
      if(!$('#categories-list li.active').attr('data-expanded')){
        $("#list-category").focus();
      }
      triggerFSEvent({
        event: FSEVENTS.PAGEUPDATE,
        detail: {
          ctx: this.ctx,
          page: PAGE_NAME[this.ctx.routePath],
          data: response
        }
      });
    }.bind(this));
  },
  overridesForCustomization: function(selectedCategory, categories){
    /**
     * Fallback for subcategory customisation, when selecting default category or when loading with ?all=true and ?popular=true query params or without query params 
     * Issue: All Service items / Popular Service items were not highlighted as selected in left category list nav bar if we pass ?all=true or ?popular=true
     * Ref {@link https://confluence.freshworks.com/display/FRES/Service+Catalog+Sub+categories+in+New+Portal}
     */
    setTimeout(function() {
      if(this.GENERAL_CATEGORIES.indexOf(selectedCategory)!==-1 && !document.querySelector('#categories-list li.active a')) {

        /**
         * Mocking pageLessObj with dummy destroy method 
         * Issue: pageLessObj will not be initialized when popular is selected and customization code always expects this, leading to an error and halting the main thread.
         * Scenario: Load ?popular=true first and then directly navigate to parent cateogry 
         */

        if(selectedCategory===this.CATEGORIES.POPULAR){
          this.pageLessObj = {destroy: function(){}}
        }

        var categoryLinkElem = document.querySelector('#categories-list li a[data-id='+selectedCategory+']')
        var categoryTitleElem = document.getElementById("list-category");
        if(categoryLinkElem){
          categoryLinkElem.closest('li').classList.add('active');
          categoryTitleElem.innerText = categoryLinkElem.innerText;
        }
      }

      /**
       * Removing irrelevant select option (category 0) and updating with expected value for mobile select
       * Issue: Expected select option from param is not selected and duplicated 'All Service items' option is found when the sub-category customization is used
       */
      var selectElement = document.getElementById('categories-list-select');
      if(selectElement){
        var option0 = selectElement.querySelector('option[value="0"]');
        //*considering if subcategory customization is done or not, based on the option value 0
        if(!option0) return;

        option0.remove();
        selectedCategoryOption = selectElement.querySelector('option[data-id="'+selectedCategory+'"]');
        if(!selectedCategoryOption.selected){
          selectedCategoryOption.selected = true;
        }
      }
    }.bind(this), 0)
  }
}

function catalogList(ctx) {
  if(window.catalogListActivePage) {
    window.catalogListActivePage.updateCategory(ctx);
    clearTimeout(window.catalogListTimer);
  }
  else
    window.catalogListActivePage = new CatalogList(ctx);
}

function destroyCatalogList(ctx, next) {
  window.catalogListTimer = setTimeout(function(){
    if (window.catalogListActivePage && window.catalogListActivePage.unbindCategoryFlattenViewportListener) {
      window.catalogListActivePage.unbindCategoryFlattenViewportListener();
    }
    window.catalogListActivePage = null;
  }, 50);

  ctx && next();
}

function catalogImgErr(img){
  img.src = ASSET_PATH["avatar.svg"];
}
