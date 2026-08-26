var MarketplaceBrowser  = ProtoClass.create({
	initialize: function(settingsLinks, customMsgs ) {
    var self = this;
		this.settingsLinks = settingsLinks;
    this.customMessages = customMsgs;
		this.isMouseInside = false; //flag for checking whether mouse is in app-browser
		this.viewportHeight = jQuery(window).height();
    this.deletablePlug = {};
    this.pollRetryLimit = settingsLinks.accApiPollRetryLimit;
    this.accApiPollInterval = settingsLinks.accApiPollInterval;

		jQuery(document).on("click.nc_apps_evt", this.settingsLinks.browseBtn , this.openAppBrowser.fs_bindAsEventListener(this))
         						.on("click.nc_apps_evt", this.settingsLinks.appBrowserClose, this.onCloseBtnClick.fs_bindAsEventListener(this))
                    .on("click.nc_apps_evt", this.settingsLinks.deleteBtn, this.onDeleteApp.fs_bindAsEventListener(this));

		//for closing app browser upon clicking outside on body and other than the app browser box
		jQuery(document).on("mouseover.nc_apps_evt", this.settingsLinks.appBrowser, this.onAppBrowserHover.fs_bindAsEventListener(this))
		 			   				.on("mouseleave.nc_apps_evt", this.settingsLinks.appBrowser, this.onAppBrowserMouseLeave.fs_bindAsEventListener(this));

 		jQuery('body').on("mouseup.nc_apps_evt", this.onBodyClick.fs_bindAsEventListener(this));

    this.pageURL = document.location.toString();
    this.setupSelectedTabs();
    jQuery(document).ready(function(){
      self.deleteInProgressExt();
    });
	},

  deleteInProgressExt: function() {
    var inProgressExt = jQuery('.list-box.mkp-uninstall_in_progress .plug-actions .delete-btn');
    var installedExtensionId = inProgressExt.attr('data-installed-extn-id');
    var initialCount = 0;
    if (inProgressExt.length > 0) {
      var plug = {
        element: inProgressExt,
        url: inProgressExt.attr("data-url"),
        mkpRoute: inProgressExt.attr("data-mkp-route"),
        extensionId: inProgressExt.attr("data-extn-id"),
        installedExtnId: installedExtensionId,
        versionId: inProgressExt.attr("data-version-id")
      };
      var el = jQuery("#delete_prog_" + installedExtensionId);
      el.siblings('.plug-actions').hide();
      jQuery("#delete_prog_"+ installedExtensionId +" .mkp-prog-spinner").addClass('sloading loading-tiny');
      el.show();
      this.pollAccountApi(plug, initialCount, this.pollRetryLimit, installedExtensionId);
    }
  },

  setupSelectedTabs: function(){
    var tabSelected = this.pageURL.split('#')[1];
    jQuery('.nav-tabs a[href="#'+tabSelected+'"]').tab('show');
    jQuery('body,html').animate({scrollTop: 0}, 800);
  },
	openAppBrowser: function(e){
    jQuery('body').addClass('b-OH');
    this.isMouseInside = true;
    jQuery(this.settingsLinks.appBrowser).addClass("a-B");

    var appBrowser = jQuery('#appBrowser');
		appBrowser.height = this.viewportHeight;
    var app_browser = jQuery(this.settingsLinks.appBrowser);
   	
    if (app_browser.hasClass('slide-activate')){
      jQuery(this.settingsLinks.appBrowser).css('height', this.viewportHeight);
    }
    else {
      jQuery(app_browser).addClass("slide-activate");
    }
	},
  onDeleteApp: function(e){
    e.preventDefault();
    this.deletablePlug =  { 
                            element: jQuery(e.currentTarget),
                            url: jQuery(e.currentTarget).attr("data-url"),
                            deleteUrl: jQuery(e.currentTarget).attr("data-delete-url"),
                            mkpRoute: jQuery(e.currentTarget).attr("data-mkp-route"),
                            extensionId: jQuery(e.currentTarget).attr("data-extn-id"),
                            installedExtnId: jQuery(e.currentTarget).attr('data-installed-extn-id'),
                            versionId: jQuery(e.currentTarget).attr("data-version-id")
                          };
  },

  onAppBrowserHover: function(e){ //used
    this.isMouseInside=true;
  },
  onAppBrowserMouseLeave: function(e){ //used
    this.isMouseInside=false;
  },
	onBodyClick: function(e){  
    var ele = jQuery(e.originalEvent.target);
    var clickedSuggestions = jQuery(ele).hasClass("ui-autocomplete") || jQuery(ele).hasClass("suggested-term") || jQuery(ele).hasClass("fa-autocomplete") 

	  if(!this.isMouseInside && !jQuery(ele).hasClass("select2-drop-mask") && !clickedSuggestions ){
    	if(jQuery(this.settingsLinks.appBrowser).hasClass('slide-activate')){
        this.closeSlideOutDiv();
    	}
    }
	},
	onCloseBtnClick: function(e){
		this.closeSlideOutDiv();
	},
	closeSlideOutDiv: function(){
		jQuery('body').removeClass("b-OH");
		jQuery(this.settingsLinks.appBrowser).removeClass("slide-activate a-B");
	},
	destroy: function(){
		jQuery("document,body").off(".nc_apps_evt");
	}
});