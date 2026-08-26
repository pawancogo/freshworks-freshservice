/*
  SOLUTION FOLDER - Articles list Page=
*/

function ArticlesList(ctx) {

  if(!(this instanceof ArticlesList))
    return new ArticlesList(ctx)

  setPageName(ctx, true);
  this.isFolderHierarchySupported = !!FEATURES.solution_folder_hierarchy;
  this.init(ctx);
}

ArticlesList.prototype = {

  constructor: ArticlesList,

  init: function(ctx) {
    this.ctx = ctx;
    var folderParams = {};
    this.isFolderHierarchySupported && (folderParams.includes = 'entities');
    this.paramObj = { 
      folder_params: folderParams,
      url_const: this.ctx.params
    }
    this.render();
  },

  render: function(){
    this.current_view_mode = 'view_more';
    PAGINATE_CALLBACKS['solution.list'] = this.postListRender.bind(this);
    $(PAGE_MAIN).html(PAGES_TEMPLATES.articles_list(this.paramObj));
  },

  postListRender: function (data) {
    document.title = data.folder.name + " : " + PORTAL.name;
    $("#list-article-ul").attr("aria-label", data.folder.name);
    var currCatgId = data.folder.category.id;
    var currOtherFolders = data.additional_meta.other_folders;

    var prevCatgId = this.catgId;
    var prevOtherFolders = this.otherFolders;
    if(prevCatgId && prevCatgId === currCatgId){
      if(!currOtherFolders)
        data.additional_meta.other_folders = prevOtherFolders;
    }
    else {
      this.catgId = data.folder.category.id;
      this.otherFolders = data.additional_meta.other_folders;
    }

    this.renderBreadCrumb(data);
    this.renderOtherFolders(data);
    this.renderHeaderContent(data);
    
    $('.related-folders').removeClass('loading');
    $('.ficon-folder-open-o, .ficon-folder-open-filled').removeClass('hide');
    this.alterPaginationLinks();
    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: this.ctx,
        page: PAGE_NAME[this.ctx.routePath],
        data: data
      }
    });
  },

  renderHeaderContent: function(data) {
    $('#list-article-title').text(data.folder.name);

    var descriptionEl = document.getElementById('list-article-description');
    if (data.folder.description) {
      descriptionEl.innerText = data.folder.description;
      descriptionEl.classList.remove('hide');
    }
    else {
      descriptionEl.innerText = '';
      descriptionEl.classList.add('hide');
    }
  },

  renderBreadCrumb: function(data){
    SolutionUtils.renderBreadCrumb({
      folderId: data.folder.id,
      category: data.folder.category,
      renderSelector: '#folder-breadcrumb',
      addLastLink: true
    });
  },

  // Alters the pagination links to remove the exculde=other-folders param 
  alterPaginationLinks: function() {
    var params;
    $('#list-article-pagination li a').each(function(){
      params = getParams(this.href);
      params = {
        page: params.page,
        per_page: params.per_page
      }
      this.href = location.pathname + '?' + getQueryString(params);
    });
  },

  // Renders the other folders in the same category
  renderOtherFolders: function(data){
    var currFolderId = parseInt(this.ctx.params.folder_id);
    var otherFolders = data.additional_meta.other_folders;

    if(otherFolders.length < 2) {
      $("#list_other_folder_empty").removeClass("hide");
      return;
    }

    var $ul = $("#list_article_other_folder");
    var htm = $ul.html();
    var compiled = Handlebars.compile(htm)({
      other_folders: otherFolders,
      folder_id: currFolderId,
      category_id: this.catgId
    });
    $ul.html(compiled).removeClass('hide');
    
    if($ul.find('li.on-view-more').length)
      this.showHideOtherFolders();

  },

  // Show or Hide the long other folders in the list
  showHideOtherFolders: function() {
    $('#list_other_folder_view_more').removeClass('hide');
    $('#view-more-folders').click(function() {
      $('#list_article_other_folder li.on-view-more').removeClass('hide');
      $('#list_other_folder_view_more').addClass('show-view-less');
      $('#list_article_other_folder li.on-view-more a')[0].focus();
    });

    $('#view-less-folders').click(function() {
      $('#list_article_other_folder li.on-view-more').addClass('hide');
      $('#list_other_folder_view_more').removeClass('show-view-less');
      $('#view-more-folders').focus();
    });
  },

  // Update the page moved to other pages in nav or other folders in the sidebar
  update: function(ctx) {
    setPageName(ctx, true);
    var folder_params = this.paramObj.folder_params;
    
    if((parseInt(getParams(ctx.path).cat_id) === parseInt(this.catgId)) || 
      (ctx.params.folder_id === this.ctx.params.folder_id))
        folder_params.exclude = 'other-folders'
    
    this.ctx = ctx;
    this.paramObj = { 
      folder_params: folder_params,
      url_const: this.ctx.params
    }
    this.render();
  }
}

function articlesList(ctx) {
  if(window.articlesListPage)
    window.articlesListPage.update(ctx);
  else
    window.articlesListPage = new ArticlesList(ctx);
}


// Exit function of the clear Articles List
function clearArticlesList(ctx, next) {
  var routePath = ctx.routePath
  next();
  if(routePath !== CURR_PAGE_CONTEXT.ctx.routePath) {
    window.articlesListPage = null;
    PAGINATE_CALLBACKS['solution.list'] = null;
  }
}