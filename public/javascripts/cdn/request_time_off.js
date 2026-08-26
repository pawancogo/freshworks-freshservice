(function ($) {
    var requestTimeOff;

    var RequestTimeOff = function () {
        this.iframeManager;

        this.constant = {
            URL: window.location.origin + "/a/request-time-off",
            eventChannel: "requestTimeOff",
            eventActions: {
                CLOSE: "close",
                OPEN: "open",
                SHOW_COMPONENT: "show-component",
            },
        };

        this.initIframe();
    };

    RequestTimeOff.prototype = {
        initIframe() {
            this.iframeManager = new IframeManager({
                iframeId: "request-time-off-pane",
                iframeClass: "fservice-app-in-iframe",
                appendToCont: $("body"),
                triggerBtn: $(".profile-actions .request-time-off .request-time-off-btn"),
                url: this.constant.URL,
                eagerLoad: true,
                eventChannel: this.constant.eventChannel,
                eventActions: {
                    [this.constant.eventActions.CLOSE]:
                        this.onModalClose.bind(this),
                },
            });
        },

        onModalClose: function () {
            this.iframeManager.toggleIframe(false);
            $("body").removeClass("modal-in-iframe");
        },

        showIframePanel: function () {
            this.iframeManager.toggleIframe(true);
            $("body").addClass("modal-in-iframe");
            this.iframeManager.triggerIframeEvent(
                this.constant.eventActions.SHOW_COMPONENT
            );
        },
    };

    $LAB.script(LAB_URL_LIST.iframe_manager).wait(function () {
        $('#header-profile-avatar').on('click', function () {
            if (!requestTimeOff) {
                requestTimeOff = new RequestTimeOff();
            }
        });
        $(".request-time-off .request-time-off-btn").on("click", function () {
            requestTimeOff.showIframePanel.call(requestTimeOff);
        });
    });
})(jQuery);
