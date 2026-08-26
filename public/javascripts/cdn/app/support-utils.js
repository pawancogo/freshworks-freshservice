//= require support/kbase-urls.js
//= require support/kbase-api.js


/**
 * Usage
 * Support.url() ==> "support_url"
 * Support.email() ==> "support_email"
 */
(function() {
    const Support = {
        email: () => {
            return window.account_attributes.support.email;
        },

        url: () => {
            return window.account_attributes.support.url;
        },
    };

    window.Support = Support;
})();
