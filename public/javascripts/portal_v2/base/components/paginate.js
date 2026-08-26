
var FsPagination = function(options) {
  for(var opt in options)
    this[opt] = options[opt];

  this.filterOpts.per_page = this.perPage;
  
  this.getPageListData();
}


/* 
  TODO: Handle Errors
*/ 
FsPagination.prototype = {

  MAX_CONCURRENT_REQUESTS: 3,

  getPageListData: function(getPageData) {

    var params = Object.assign({
      page: this.pageno,
      per_page: this.perPage
    }, this.filterOpts);

    var ajaxUrl = eval("API_URLS." + this.urlKey)+'';
    for (var key in this.urlConst){
      ajaxUrl = ajaxUrl.replace('['+key+']', this.urlConst[key]);
    }

    performServerCall({
      url: (ajaxUrl+ '?' + getQueryString(params)),
      method: 'GET',
      getPageData: getPageData === undefined
    }).then(this.verifyPageData.bind(this));
  },

  renderPageData: function(resp) {
    var accessKeys = API_DATA_KEYS[this.urlKey];
    var listData;
    if(accessKeys){
      if(!Array.isArray(accessKeys)){
        listData = (resp[accessKeys] || resp);
      }
      else{
        listData = accessKeys.reduce(function(obj,ele){
          return obj && obj[ele] || null;
        }, resp) || [];
      }
    }else{
      listData = resp;
    }
    var tmpl = this.tmpl;
    var liClass = this.liClass || '';
    var result = listData.map(function(data) {
      return '<li class="' + liClass + '">' + tmpl(data) + '</li>';
    });

    document.getElementById(this.ulId).parentElement.classList.remove('loading');

    document.getElementById(this.ulId).innerHTML = result.join('');
    if(listData && listData.length > 0){
      document.getElementById(this.ulId).parentElement.classList.remove('no-result');
      if(!this.PageMetaRendered)
        this.renderPageMeta(parseInt(resp.meta.total_pages));
    }
    else {
      document.getElementById(this.ulId).parentElement.classList.remove('loading');
      document.getElementById(this.ulId).parentElement.classList.add('no-result');
    }

    var callback = PAGINATE_CALLBACKS[this.urlKey];
    if(callback)  callback(resp);

    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      type: 'pagination',
      detail: {
        ctx: CURR_PAGE_CONTEXT.ctx,
        page: PAGE_NAME[CURR_PAGE_CONTEXT.ctx.routePath],
        data: resp
      }
    });
  },

  verifyPageData: function(resp) {
    
    // --- Preventing multiple calls when the per_page data is not available or invalid from the API || STARTS ---
    // Happens when the perPage limit is increased to a higher value than the max limit in the backend
    // When there was three calls to the API were made within one second, we will force render the available data in the UI and stop further calls
    this.verifyPageDataTimeout && clearTimeout(this.verifyPageDataTimeout);
    this.verifyPageDataCalledCount = (typeof this.verifyPageDataCalledCount === 'number') ? (++this.verifyPageDataCalledCount) : 1;
    this.verifyPageDataTimeout = setTimeout(function() {
      this.verifyPageDataTimeout = 0;
    }.bind(this), 1000);

    if(this.verifyPageDataCalledCount >= this.MAX_CONCURRENT_REQUESTS) {
      console.warn('MAX_CONCURRENT_REQUESTS reached for ' + this.urlKey);
      this.renderPageData(resp);
      return;
    }
    // ---  Preventing multiple calls when the perPage data is not available from the API || ENDS ---

    resp.meta.per_page === this.perPage ? this.renderPageData(resp) : this.getPageListData(false);
  },

  renderPageMeta: function(total_pages) {
    this.total_pages = total_pages;
    var pages = this.getVisibilePages(total_pages);
    var $pageNavEle = document.getElementById(this.navId);
    var filterOpts = Object.assign({}, this.filterOpts);
    if(filterOpts.page !== null) delete filterOpts.page;

    if(total_pages > 1){
        $pageNavEle.innerHTML = PARTIALS.pagination({
        prevLink: (this.pageno === 1) ? null : this.pageno - 1,
        nextLink: (this.pageno < total_pages) ? this.pageno + 1 : null,
        pages: pages,
        filterOpts: getQueryString(filterOpts),
        showPreDots: this.showPrevDots ? 'show' : 'hide',
        showPostDots: this.showNextDots ? 'show' : 'hide',
        preDotsData: this.prevDotsData,
        postDotsData: this.postDotsData
      });
      $pageNavEle.classList.remove("hide");
  }
  else {
    $pageNavEle.classList.add("hide");
  }

    this.PageMetaRendered = true;
  },

  // Sets Dots after Previous should be displayed or not
  setPrevDots: function(calWindowTo) {
    if ( this.windowFrom < 5 ) {
      this.windowFrom = 1;
      this.showPrevDots = false;
      if(calWindowTo) this.windowTo = 10;
    }
  },

  // Sets Dots before Next should be displayed or not
  setNextDots: function() {
    if ( this.windowTo > (this.total_pages - 4) ) {
      this.windowTo = this.total_pages;
      this.showNextDots = false;
      this.windowFrom = this.total_pages - 10;
      this.setPrevDots(false);
    }
  },

  setPageMetaInfo: function() {
    var pageWindow = 3;

    this.windowFrom = this.pageno - pageWindow;
    this.windowTo = this.pageno + pageWindow;
    this.showPrevDots = true;
    this.showNextDots = true;

    this.prevDotsData = [
      { 
        pageno: 1,
        current: this.pageno === 1,
        windowClass: "predots"
      },
      { 
        pageno: 2,
        current: this.pageno === 2,
        windowClass: "predots"
      }
    ];

    this.postDotsData = [
      { 
        pageno: this.total_pages - 1,
        current: this.pageno === (this.total_pages - 1),
        windowClass: "postdots"
      },
      { 
        pageno: this.total_pages,
        current: this.pageno === this.total_pages,
        windowClass: "postdots"
      }
    ]

    this.setPrevDots(true);
    this.setNextDots();
  },

  // Maintain minimum and maximum page window from 11 to 14
  getVisibilePages: function(total_pages) {
    
    var visible = []
    this.setPageMetaInfo();
    
    for(var i=this.windowFrom; i<=this.windowTo; i++) {
      visible.push({
        pageno: i,
        current: this.pageno === i,
        windowClass: 'window-'+ Math.abs(this.pageno - i)
      });
    }
    
    return visible;
  }
}