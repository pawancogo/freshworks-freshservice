var SolutionUtils = {
  scrollToFragment: function(hash) {
    var target = $(hash);
    $('html').animate({
      scrollTop: target.offset().top
    });
  },

  renderBreadCrumb: function(options) {
    SolutionUtils.getBreadCrumbs(options, function(breadcrumbList) {
      options.addLastLink && (breadcrumbList[breadcrumbList.length - 1].lastLink = true);

      var bcSelector = options.renderSelector || '[data-bc-fn-id="article-view-bc-' + options.folderId + '"]';
      var bcContainer = document.querySelector(bcSelector);

      bcContainer.innerHTML = PARTIALS.breadcrumbs({ breadcrumbs: { list: breadcrumbList}});
      new AppMenuActions(bcSelector + ' .menu-trigger');
    });

    if(!options.renderSelector) {
      return 'article-view-bc-' + options.folderId;
    }
  },

   // NOTE:  Will be called from the breadcrumb handlebars partial
  getBreadCrumbs: function(options, callback) {
    var folderId = options.folderId;
    var category = options.category;

    performServerCall({
      url: API_URLS.solution.breadcrumbs.replace('[folder_id]', folderId),
      type: 'GET'
    }).then(function(data) {
      
      var breadcrumbList = SolutionUtils.getDefaultList(category);

      // Add the parent folders in the breadcrumb list
      data.folders.forEach(function(folder) {
        breadcrumbList.push({
          url: PAGE_URLS.solutions_folder + folder.id,
          content: folder.name
        });
      });

      callback(breadcrumbList);
    }).catch(function(err) {
      console.error(err);
      callback([]);
    });
  },

  getDefaultList(category) {
    return [
      {
        url: PAGE_URLS.home,
        content: I18n.t('portal.nav.home')
      },
      {
        url: PAGE_URLS.solutions,
        content: I18n.t('portal.nav.solutions')
      },
      {
        url: PAGE_URLS.solutions + '/' + category.id,
        content: category.name
      }
    ];
  }
};