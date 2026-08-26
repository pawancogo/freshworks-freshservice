function solutionHome(ctx) {

  if(!(this instanceof solutionHome))
    return new solutionHome(ctx)

  this.ctx = ctx;
  this.categoryId = ctx.params.category_id;
  this.isRTL = document.documentElement.getAttribute('dir').toLowerCase() === 'rtl';
  this.url = null;
  this.grid = null;
  this.solutionsContentContainer = null;

  this.isFolderHierarchySupported = !!FEATURES.solution_folder_hierarchy;

  this.init();
}

solutionHome.prototype = {
  constructor: solutionHome,

  setData: function(data) {

    data.breadcrumbs = {
      list: [{
        url: PAGE_URLS.home,
        content: I18n.t('portal.nav.home')
      }, {
        url: PAGE_URLS.solutions,
        content: I18n.t('portal.nav.solutions'),
        lastLink: true
      }]
    };
    data.isRTL = this.isRTL;

    data = this.updateDataForFolderHierarchy(data);
  },

  init: function() {
    var ajaxOptions = {
      type: 'GET',
      getPageData: true
    }; 
    this.solutionsContentContainer = document.getElementById('solutions-content-container');
    if (this.solutionsContentContainer) {
      $(this.solutionsContentContainer).html(PARTIALS.solution_home_grid_loader());
      ajaxOptions.data = {
        exclude: 'categories'
      };
      this.postRender();
    }
    else {
      this.showLoader();
    }
    if (this.categoryId != null) {
      this.url = API_URLS.solution.category + this.categoryId;
    }
    else {
      this.url = API_URLS.solution.home;
    }
    ajaxOptions.url = this.url;
    this.ctx.title = null;
    setPageName(this.ctx);
    performServerCall(ajaxOptions).then(this.render.bind(this));
  },

  showLoader: function() {
    var bootstrapData = {
      showLoader: true
    };
    this.setData(bootstrapData);
    $(PAGE_MAIN).html(PAGES_TEMPLATES.solutions_home(bootstrapData));
  },

  render: function(data) {
    var focusSolutionTitle = false;
    if (!this.solutionsContentContainer) {
      this.setData(data);
      $(PAGE_MAIN).html(PAGES_TEMPLATES.solutions_home(data));
      var listNavEl = document.querySelector('.solutions-category-list-nav');
      if (!listNavEl) {
        return;
      }
      this.solutionsContentContainer = document.getElementById('solutions-content-container');
      this.solutionsContentContainer.sticky = new Sticky('.solutions-category-list-nav');
      this.postRender();
      focusSolutionTitle = true;
      var mobileSolution = $('#solutions-category-list-mobile');
      if (this.categoryId != null) {
        mobileSolution.val(this.categoryId);
      }
      mobileSolution.on('change update', function () {
        var value = $(this).children("option:selected").data('url');
        page.redirect(value);
      });
    }

    if (!this.categoryId) {
      if (data.articles.popular.length === 0) {
        var popularArticlesLink = document.getElementById('solutions-category-popular-articles');
        popularArticlesLink.parentElement.classList.add('hide');
        var categoryItem = document.querySelector('#solutions-category-list [data-name]');
        if (categoryItem) {
          categoryItem.click();
        }
        return;
      }
      this.renderPopularArticles(data);
    }
    else {
      this.setData(data);
      this.renderFoldersList(data);
    }
    this.update();
    this.focusContent(focusSolutionTitle);

    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: this.ctx,
        page: PAGE_NAME[this.ctx.routePath],
        data: data
      }
    });
  },

  renderPopularArticles: function(data) {
    $('#solutions-content-container').html(
      PAGES_TEMPLATES.solutions_popular_articles(data.articles.popular));
  },

  renderFoldersList: function(data) {
    var container = document.getElementById('solutions-content-container');
    var categoryList = document.getElementById('solutions-category-list');
    data.category_name = categoryList.getAttribute('data-selected-category-name');
    $(container).html(PAGES_TEMPLATES.solutions_folder_list(data));
    if (data.meta.total_pages !== 1) {
      new FsPageless({
        container: document.getElementById('solutions-folder-list'),
        scrollContainer: document,
        ajaxURL: this.url,
        ajaxParams: {
          exclude: 'categories'
        },
        templateName: 'solutions_folder_list_item',
        meta: data.meta,
        processResults: this.updateDataForFolderHierarchy.bind(this),
        onComplete: this.update.bind(this)
      });
    }
  },

  update: function() {
    this.grid = new Minigrid({
      container: '.solutions-content-list',
      item: '.solutions-content-list-item',
      gutter: 16,
      rtl: this.isRTL
    }, this.grid);
    this.solutionsContentContainer.sticky.update();
    // Adding setTimeout to avoid possible render blocking
    if (this.isSpaceAvailable()) { //if there is space in the parent container, force scroll
      setTimeout(function() {
        window.scrollBy(0, 1);
      }, 0);
    }
  },

  /**
   * Determines if there is empty vertical space available at the bottom of the solutions folder list.
   * This checks if the last child element in the folder list has reached the bottom boundary of its parent container.
   * Used to help determine when to trigger additional scrolling behavior in the update method.
   * @returns {boolean} - True if there is space available below the last child element, false otherwise
  */
  isSpaceAvailable: function() {
    const parent = document.querySelector('#solutions-folder-list')
    if(parent && parent.children && parent.children.length) {
      const lastChild = parent.children[parent.children.length - 1];
      const parentRect = parent.getBoundingClientRect();
      const childRect = lastChild.getBoundingClientRect();
      return (parentRect.bottom - childRect.bottom) > 0;
    }
    return false;
  },

  focusContent: function(focusSolutionTitle) {
    if (focusSolutionTitle) {
      document.getElementById('solutions-summary-title').focus();
      return;
    }
    var emptyContentEl = document.getElementById('solutions-empty-content-text');
    if (emptyContentEl) {
      emptyContentEl.focus();
    }
    else {
      document.getElementById('solutions-category-title').focus();
    }
  },

  updateDataForFolderHierarchy: function(data) {
    if(this.isFolderHierarchySupported && data.folders) {
      var MIN_LENGTH_FOR_LIST = 4;

      data.folders.forEach(function(folder) {
        if(folder.subfolders) {
          if(folder.subfolders.length > MIN_LENGTH_FOR_LIST) {
            folder.subfolders = folder.subfolders.slice(0, MIN_LENGTH_FOR_LIST);
            folder.articles = [];
          }
          else if((folder.subfolders.length + folder.articles.length) > MIN_LENGTH_FOR_LIST) {
            folder.articles = folder.articles.slice(0, MIN_LENGTH_FOR_LIST - folder.subfolders.length);
          }
        }
        folder.entity_count = folder.sub_folders_count + folder.articles_count;
      });
    }

    return data;
  },

  postRender: function() {
    var selectedCategoryItem = this.categoryId ? (
      document.getElementById('solutions-category-item-' + this.categoryId)
    ) : (
      document.getElementById('solutions-category-popular-articles')
    );
    var categoryList = document.getElementById('solutions-category-list');
    var categoryLinks = categoryList.getElementsByTagName('a');
    for (var i = 0; i < categoryLinks.length; ++i) {
      categoryLinks[i].classList.remove('selected');
      categoryLinks[i].removeAttribute('aria-current');
    }
    if (!selectedCategoryItem) {
      categoryList.setAttribute('data-selected-category-name', '');
      document.title = I18n.t("portal.page_title.solutions_home", {
        portal_name: PORTAL.name
      });
      return;
    }
    selectedCategoryItem.classList.add('selected');
    selectedCategoryItem.setAttribute('aria-current', 'page');
    var selectedCategoryName = selectedCategoryItem.getAttribute('data-name');
    categoryList.setAttribute('data-selected-category-name', selectedCategoryName);
    document.title = this.categoryId != null ? (
      I18n.t("portal.page_title.solution_category", {
        portal_name: PORTAL.name,
        category_name: selectedCategoryName
      })
    ) : (
      I18n.t("portal.page_title.solutions_home", {
        portal_name: PORTAL.name
      })
    );
  }
}

function destroySolutionHome(ctx, next) {
  var currentPage = page.current;
  if (!(currentPage.indexOf('/support/solutions') === 0) ||
    currentPage.indexOf('/support/solutions/articles') === 0 ||
    currentPage.indexOf('/support/solutions/folders') === 0) {
    var stickyContainer = document.getElementById('solutions-content-container');
    if (stickyContainer) {
      stickyContainer.sticky.destroy();
    }
  }
  next();
}