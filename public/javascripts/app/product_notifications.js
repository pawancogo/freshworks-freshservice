/*jslint browser: true, devel: true */
/*global  App, FreshWidget, escapeHtml */

window.App = window.App || {};

(function ($) {
    "use strict";
    
    App.ProductNotification = {
        suggestDelay : null,
        url : "https://support.freshservice.com",

        articles: [{title : "Getting started with Freshservice", url : "/support/solutions/articles/154123-setting-up-your-support-email-address"},
                   {title : "Viewing and accessing information about tickets", url : "/support/solutions/articles/154815-viewing-and-accessing-information-about-tickets"},
                   {title : "Replying to tickets", url : "/support/solutions/articles/154906-replying-to-tickets"},
                   {title : "Configuring the Service Catalog [Agent Guide]", url : "/support/solutions/articles/199643-configuring-the-service-catalog-agent-guide-"},
                   {title : "How to customize the Service Catalog based on User Groups", url : "/support/solutions/articles/200987-how-to-customize-the-service-catalog-based-on-user-groups"},
                   {title : "Helping users to your documentation", url : "/support/solutions/articles/156518-helping-users-to-your-documentation"},
                   {title : "Controlling the visibility of your solutions and folders", url : "/support/solutions/articles/156540-controlling-the-visibility-of-your-solutions-and-folders"},
                   {title : "Password Reset by Self Service", url : "/support/solutions/articles/203933-self-service-password-reset-using-azure-ad"},
                   {title : "Extending Freshservice with Integrations", url : "/support/solutions/folders/266547"},
                   {title : "Improving IT performance using Freshservice Arcade", url : "/support/solutions/articles/183566-improving-it-performance-using-freshservice-arcade"}],

        contacts: [{country : "USA & Canada", phone : "+1 866 832-3090"},
                   {country : "UK", phone : "+44 800 808-5790"},
                   {country : "Australia", phone : "+61 894 687-228"}], 

        initialize: function () {
            this.bindDocumentClick();
            this.bindNotification();
            this.bindSearchField();
            this.bindFeedbackLink();
            this.bindSeeAllOnSearch();
            this.renderArticleTemplate(this.articles);
        },
        searchArticles: function (searchInput) {
            var searchString = searchInput.replace(/^\s+|\s+$/g, "");

            if (searchString !== '' && searchString.length > 2) {
                this.searchCallback(searchString);
            } else {
                $("#notify-result").empty();
                this.renderArticleTemplate(this.articles);
                $("#search-clear").addClass("hide");
                this.appendSearchHeader(0, "hide");
                $("#fra-result").removeClass("hide");
            }
        },
        searchCallback: function (string) {
            $("#notification-article").addClass("loading-right");
            $("#search-clear").addClass("hide");

            var term = string.trim(),
                suggest_url = this.url + "/support/search/solutions.json",
                request = { term: term };
            $.ajax({
                type: 'get',
                url: suggest_url,
                dataType: 'jsonp',
                data: request,
                success: $.proxy(function (data) {
                    this.suggestResponse(data, term);
                }, this)
            });
        },
        suggestResponse: function (data, term) {
            $("#fra-result").addClass("hide");

            if (data.length > 0) {
                this.appendSearchHeader(data.length, "show");
                $("#notify-result").html($.tmpl($("#article-tmpl").template(), data));
            } else {
                this.appendSearchHeader(0, "show");
                $("#notify-result").html("<p class='no_result'>" + I18n.t("js_translations.notification.no_results_for", {search_term: escapeHtml(term)}) + "</p>");
            }

            $("#notification-article").removeClass("loading-right");
            $("#search-clear").removeClass("hide");
        },
        appendSearchHeader: function (length, type) {
            var reverse_type = (type === "show") ? "hide" : "show";
            $("#search-result-header").html("")
                            .html("<span>" + I18n.t("js_translations.notification.matching_results",{count: length}) + " </span><a target='_blank' id='seeAll' href='#'>" + I18n.t("js_translations.notification.see_all") + "</a>")
                            .removeClass(reverse_type).addClass(type);
        },
        addHref: function (ev, link) {
            $(ev.currentTarget).attr("href", this.url + link);
        },
        renderArticleTemplate: function (data) {
            $("#notify-result").html($.tmpl($("#article-tmpl").template(), data));
        },
        bindDocumentClick: function () {
            $(document).on("click.productnotification", function (ev) {
                var parent_check = $(ev.target).parents(".tabbable");
                if (!parent_check.get(0)) {
                    $("#popoverContent").addClass("hide");
                    $("#notification-icon").removeClass("active");
                }
            });
        },
        bindNotification: function () {
            var self = this;
            $(document).on("click.productnotification","#notification-icon",function(ev){
                ev.stopPropagation();
                $("#popoverContent").toggleClass('hide');
                if ($(ev.currentTarget).hasClass("notification_present")) {
                    $.ajax({
                        type: "POST",
                        data: { "_method" : "put" },
                        url: "/profiles/notification_read",
                        success: function () {
                            $("#quick_help_icon").removeClass("notification_present");
                        }
                    });
                }
                $(".wrapper-shadow .notification-popup").css("display","none");
                self.checkStatusView();
            })
        },
        bindFeedbackLink: function () {
            $(document).on("click.productnotification", "#notify-feedback", function () {
                $("#popoverContent").addClass("hide");
                $("#notification-icon").removeClass("active");
                FreshWidget.show();
            });
        },
        bindSearchField: function () {
            $(document).on("keydown.productnotification change.productnotification paste.productnotification", "#notification-article" ,$.proxy(function(ev){
                var $this = jQuery(ev.currentTarget);
                clearTimeout(this.suggestDelay);
                this.suggestDelay = setTimeout($.proxy(function() {
                    this.searchArticles($this.val())
                },this), 500)

                if(ev.keyCode == 13){
                    ev.preventDefault();
                    return false;
                }
            },this));

            $(document).on("click.productnotification", "#search-clear", function (ev) {
                ev.preventDefault();
                ev.stopPropagation();
                $("#notification-article").val("");
                $(this).addClass("hide");
                $("#notification-article").trigger('change');
            });
        },
        bindSeeAllOnSearch: function () {
            $(document).on("click.productnotification", "#seeAll", $.proxy(function (ev) {
                var link = "/support/search/solutions?term=" + $("#notification-article").val();
                this.addHref(ev, link);
            }, this));
        },
        checkStatusView: function() {
            if(localStorage.getItem('isFsStatusVisited')) {
                $('.status-link-help').hide();
            } else {
                $('.status-help-text-close').click(function(){
                    $('.status-link-help').hide();
                });
                localStorage.setItem('isFsStatusVisited', true);
            }
        },
        destroy: function () {
            $(document).off(".productnotification");
        }
    };
}(window.jQuery));