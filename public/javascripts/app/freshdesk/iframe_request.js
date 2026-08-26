function iFrameRequest() {}

iFrameRequest.prototype = {
    postErrMessage: function(res) {
        var isIframe = portal.page_type && portal.page_type === 'freshdesk';
        if (isIframe && res.access_denied) {
            parent.postMessage(jQuery.extend({
                "success": "false"
            }, res), document.referrer);
            $('main').html(PAGES_TEMPLATES.iframe_timeout({
                reload_btn: '<a id="reload-iframe">' + I18n.t("portal.catalog_item.iframe_timeout.reload") + '</a>'
            }));
            return true;
        } else if (isIframe && res.duplicate_entity) {
            parent.postMessage(jQuery.extend({
                "success": "false"
            }, res), document.referrer);
            return true;
        } else {
            return false;
        }
    },

    postSuccessMessage: function(res) {
        if (portal.page_type && portal.page_type === 'freshdesk' && !res.access_denied) {
            parent.postMessage(jQuery.extend({
                "success": "true"
            }, res), document.referrer);
            return false;
        } else if (res.access_denied) {
            this.postErrMessage(res);
        }
    }
};
