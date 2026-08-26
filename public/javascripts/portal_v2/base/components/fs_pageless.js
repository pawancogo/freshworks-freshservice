
/**
 * MODULE : FS PAGELESS (without jQuery)
 * 
 * @author: Aseem Aishwarya <aseem.aishwarya@freshworks.com>
 */

/**
 * Class: FsPageless
 * This Class can be used to implement pageless behaviour for any container
 * 
 * @param {*} options 
 *      container:          (DOM Node)  Parent Container for Pageless component.
 *      scrollContainer:    (DOM Node)  Scroll Container for Pageless Conponent, if not given, "container" will be used. Use "document" for adding pageless to entire page.
 *      ajaxURL:            (String)    AJAX URL to fetch pageless data.
 *      ajaxParams:         (Object)    AJAX Params for pageless data.
 *      preLoad:            (Boolean)   Set true to preFetch next page data.
 *      templateName        (String)    Template Partial name to render next page.
 *      onComplete:         (Function)  Callback function once the page is loaded.
 *      resultKey:          (String)    Key Name to filter from response. This will be used to get certain key from the ajax response to be sent to the template.
 *      distance:           (Number)    Pixels from bottom to load the next page. Default is the height of child element.
 *      meta:               (Object)    Pagination Meta Object. Will require current_page and total_pages from this.
 *      loaded_msg:         (String)    Aria Message for screen readers once the data is loaded.
 *      loading_msg         (String)    Display Message when the server data is loading
 *      processResults:     (Function)  Callback function to process the results before rendering the template.
 * 
 * Assumptions: 
 *      1. API Call for fetching the page Data will be of type "GET".
 *      2. Meta Information will be part of the response of the API.
 * 
 * Example:
 *      new FsPageless({
 *          container: document.getElementById("myID"),
 *          scrollContainer: document,
 *          ajaxURL: "myGETApiURL",
 *          preLoad: true
 *          templateName: "myTemplateName",
 *          resultKey: "items",
 *          meta: {
 *              current_page: 1,
 *              total_pages : 10
 *          }
 *      });
 * 
*/

var FsPageless = function(options) {
  this.container = options.container;
  this.scrollContainer = options.scrollContainer || options.container;
  this.ajaxURL = options.ajaxURL;
  this.ajaxParams = options.ajaxParams || {};
  this.ajaxHeaders = options.ajaxHeaders || {};
  this.preLoad = options.preLoad || false;
  this.templateName = options.templateName;
  this.onComplete = options.onComplete;
  this.resultKey = options.resultKey;
  this.distance = options.distance || this.container.children[0].offsetHeight;
  this.current_page = options.meta.current_page || 1;
  this.total_pages = options.meta.total_pages; 
  this.loaded_msg = options.loaded_msg || I18n.t("portal.aria.pageless_loaded");
  this.loading_msg = options.loading_msg || I18n.t("portal.loading");
  this.loading = false;
  this.templateParams = options.templateParams;
  this.processResults = options.processResults;
  this.init();
}
FsPageless.prototype = {
  constructor: FsPageless,

  init: function(){
      this.active = true;
      this.container.classList.add("pageless-container");
      this.setScrollerHeight();
      this.attachScrollEvent();
      this.addLoader();
      if(this.preLoad){
          this.loadMoreResults();
      }
  },
  addLoader: function(){
      var firstChild = this.container.childNodes[0];
      this.ariaLabel = document.createElement("div");
      this.ariaLabel.setAttribute("aria-live", "polite");
      this.ariaLabel.classList.add("pageless-loader-live-msg");
      this.container.insertBefore(this.ariaLabel, firstChild);
      this.loader = document.createElement("div");
      this.loader.classList.add("pageless-loader", "hide");
      this.loader.innerHTML = "<div>"+this.loading_msg+"</div><img alt='' src='"+ASSET_PATH["loading.svg"]+"'/>";
      this.container.insertBefore(this.loader, firstChild);
  },
  attachScrollEvent: function(){
      this.scrollFunction = this.handleScroll.bind(this);
      this.resizeFunction = this.setScrollerHeight.bind(this);
      this.scrollContainer.addEventListener("scroll", this.scrollFunction);
      window.addEventListener('resize',this.resizeFunction);
  },
  detachScrollEvent: function(){
      this.scrollContainer.removeEventListener("scroll", this.scrollFunction);
      window.removeEventListener('resize',this.setScrollerHeight);
  },
  setScrollerHeight: function(){
      if(this.scrollContainer.nodeType == 9){
          this.scrollerHeight = Math.max(
              this.scrollContainer.body.scrollHeight ,this.scrollContainer.body.offsetHeight
          );
      }else{
          this.scrollerHeight = this.scrollContainer.scrollHeight
      }
      this.windowHeight = window.outerHeight;
  },
  handleScroll: function(e){
    this.scrollElementTop = (e.target == document) ? (document.documentElement.scrollTop || document.body.scrollTop)  : e.target.scrollTop;
    //(this.scrollerHeight + this.scrollElementTop) calculates the total height from the top of the scrollable container to the current scroll position.
    //then we will compare (this.scrollerHeight + this.scrollElementTop) with the calculated height of the this.distance
    if(this.active && (this.scrollerHeight + this.scrollElementTop)  > this.distance){
        if(!this.loading){
            this.loadMoreResults();
        }else{
            this.loadNext = true;
        }
    }       
},
  loadMoreResults: function(){
      this.loading = true;
      this.container.classList.add("pageless-loading");
      this.ariaLabel.innerHTML = "";
      if(this.preLoad && this.resultsData){
          this.postFetch(this.resultsData, true)
      }
      if(this.active && this.current_page < this.total_pages){
          this.container.setAttribute("aria-busy", true);
          var ajaxOptions = {
              url: this.ajaxURL,
              type: "GET",
              data: Object.assign({}, {page: this.current_page+1}, this.ajaxParams),
              headers: Object.assign({}, this.ajaxHeaders)
          }
          var remoteCall = performServerCall(ajaxOptions);
          remoteCall.then(this.postFetch.bind(this));
      }else{
          this.destroy();
      }
  },
  postFetch: function(data, renderPreLoaded){  
      this.resultsData = data;
      if(this.active && (!this.preLoad || renderPreLoaded)){
          if(this.templateName){
              var results = this.resultKey ? data[this.resultKey] : data;
              (typeof this.processResults === 'function') && (results = this.processResults(results));
              this.current_page = results.meta.current_page;
              this.total_pages = results.meta.total_pages
              if (this.templateParams){
                results = Object.assign({}, results, this.templateParams);
              }
              this.container.insertAdjacentHTML('beforeend',PARTIALS[this.templateName](results));
              this.setScrollerHeight();
          }
          if(this.onComplete){
              this.onComplete.call(this, data);
          }
          this.ariaLabel.innerHTML = this.loaded_msg;
          this.container.setAttribute("aria-busy", false);

          triggerFSEvent({
            event: FSEVENTS.PAGELESSUPDATE,
            element: this.container,
            detail: data
          });
      }
      if(!renderPreLoaded){
          this.loading = false;
          this.container.classList.remove("pageless-loading");
          if(this.loadNext){
              this.loadMoreResults();
              this.loadNext = false;
          }
      }
  },
  destroy: function(){
      this.resultsData = null;
      this.loading = false;
      this.container.classList.remove("pageless-container");
      this.detachScrollEvent();
      this.ariaLabel.remove();
      this.loader.remove();
      this.active = false;
  }
}