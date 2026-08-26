(function ($) {
    var devopsPanel;
	var devopsListComponentLoaded = false;
	var devopsTabSelected = false;
	var sideModalLoaded = false;
    var DevopsPanel = function () {
        this.devopsListIframeManager;
        this.sideModalIframeManager;
        
        var pathnameArr = window.location.pathname.split('/');
        var changeId = pathnameArr[pathnameArr.length - 1];

        this.constant = {
            list: {
                URL:
                    window.location.origin +
                    "/a/change-details-devops/list?iframe=true&changeId=" + changeId,
                eventChannel: "devopsList"
            },
            sideModal: {
                URL:
                    window.location.origin +
                    "/a/change-details-devops/new-and-more-modal?iframe=true&changeId=" + changeId,
                eventChannel: "devopsNewAndMore"
            },
            eventActions: {
                COMPONENT_LOADED: "component-loaded",
                CLOSE: "close",
                OPEN: "open",
                TOASTER_MSG: "toaster-msg",
				ENABLE_ACTIONS: "enable-actions",
				SHOW_COMPONENT: 'show-component'
            }
        };
        this.initDevopsListIframe();
    };

    DevopsPanel.prototype = {
        initDevopsListIframe() {
            this.devopsListIframeManager = new IframeManager({
                iframeId: "devops-list",
		iframeClass: "fservice-app-in-iframe",
                appendToCont: $(".devops-container"),
                url: this.constant.list.URL,
                eagerLoad: true,
                eventChannel: this.constant.list.eventChannel,
                eventActions: {
                    [this.constant.eventActions.COMPONENT_LOADED]:
                        this.devopsListLoaded.bind(this),
                    [this.constant.eventActions.OPEN]:
                        this.showSideModal.bind(this),
                    [this.constant.eventActions.TOASTER_MSG]: this.showToasterMsg.bind(this)
                }
            });
        },
	
		initSideModalIframe() {
			this.sideModalIframeManager = new IframeManager({
				iframeId: "devops_new_and_more_modal",
				iframeClass: "fservice-app-in-iframe",
				appendToCont: $(".devops-container"),
				url: this.constant.sideModal.URL,
				eagerLoad: true,
				eventChannel: this.constant.sideModal.eventChannel,
				eventActions: {
					[this.constant.eventActions.CLOSE]:
						this.onSideModalClose.bind(this),
					[this.constant.eventActions.TOASTER_MSG]:
						this.showToasterMsg.bind(this),
					[this.constant.eventActions.COMPONENT_LOADED]:
							this.onSideModalLoad.bind(this),
				}
			});
		},
			
		onSideModalLoad: function() {
			this.devopsListIframeManager.triggerIframeEvent(this.constant.eventActions.ENABLE_ACTIONS);
			sideModalLoaded = true;
		},
		
		showSideModal: function({ mode , entityType }) {
			this.sideModalIframeManager.toggleIframe(true);
			$("body").addClass('modal-in-iframe');
			this.sideModalIframeManager.triggerIframeEvent(this.constant.eventActions.OPEN, { mode, entityType });
		},
				
		onSideModalClose: function() {
			this.sideModalIframeManager.toggleIframe(false);
			$("body").removeClass('modal-in-iframe');
		},
		
		devopsListLoaded: function() {
			$("#devops .loading-box").addClass('hide');
			$("#devops .devops-container").removeClass('hide');
			if(devopsTabSelected) {
				this.devopsListIframeManager.triggerIframeEvent(this.constant.eventActions.SHOW_COMPONENT);
			}
			else {
				devopsListComponentLoaded = true;
			}
			if(sideModalLoaded)
 				this.devopsListIframeManager.triggerIframeEvent(this.constant.eventActions.ENABLE_ACTIONS);
		},


		showIframePanel: function () {
			this.devopsListIframeManager.toggleIframe(true);
		},
		
		showToasterMsg: function(config) {
			ItilUtil.showToastr(config.msg, config.type);
		}
    };

    $LAB.script(LAB_URL_LIST.iframe_manager).wait(function () {
        devopsPanel = new DevopsPanel();
        devopsPanel.showIframePanel.call(devopsPanel);
	
	function showComponent() {
		if(devopsListComponentLoaded) {
			devopsPanel.devopsListIframeManager.triggerIframeEvent(devopsPanel.constant.eventActions.SHOW_COMPONENT);
		}
		else {
			devopsTabSelected = true;
		}
		devopsPanel.initSideModalIframe.call(devopsPanel);

	}

	if(window.location.hash === '#devops') {
		showComponent();
	}
	else {
		$("#devopsTab").on("click", showComponent);
	}
         
    });
})(jQuery);
