var FchatIntegrationUtils = {
    doms: {
        fcHeadNavigationBar: ".fchat-head-navigation",
        fcCreateNewAccountContainer: "#fc-create-new-account",
        fcLandingPageContainer: ".fchat-landing-page-container",
        fcExistingAccountContainer: "#existing-account",
        fcLandingPageContent: "#chat-landing-page",
        fcControlBtns: ".fc-controls-buttons",
        fcFormBlock: "#form_block",
        fcSupport: "#fr-support",
        fcToggle: "#widget-toggle",
        fcPortalEnable: "#portals-enable-box",
        fcPortalCheckbox: "#portals-checkbox",
    },
    article_url: "https://support.freshservice.com/en/support/solutions/articles/50000005989",
    url: API_V2_PATH + "/channel/chat/settings",
    onsignup: "",
    widget_image: "",
    portaldomain: "",
    purposes: {
        link: "link-account",
        get: "get-info",
        unlink: "unlink-account",
        toggle: "toggle",
        portal: "portal_check",
        select_portals: "select portals",
        signup: "signup"
    }
};
var asyncSignup = {};
FchatIntegrationUtils.init = function (config) {
    var isFcExist = config.isFcExist;
    var widget_image = config.widget_image;
    var integration_image = config.integration_image;
    var signup_inprogress = config.signup_inprogress;
    this.portaldomain = config.portaldomain;
    FchatIntegrationUtils.renderFCTemplate(isFcExist, widget_image, integration_image, signup_inprogress);
};
FchatIntegrationUtils.signup_loader = function(issignup){
    jQuery(this.doms.fcCreateNewAccountContainer).toggleClass('hide',!issignup);
    jQuery(this.doms.fcLandingPageContainer).toggleClass('hide',issignup);
}
FchatIntegrationUtils.renderFCTemplate = function (isFcExist, widget_image, integration_image, signup_inprogress) {
    var templates = HBSUtils.getTemplates("freshchat/");
    var fc_header_navigation = templates["sticky_navigation"];
    var fc_landing_buttons_template = templates["landing_buttons"];
    var fc_connect_exisiting_template = templates["connect_existing"];
    this.callRenderTemplate(fc_header_navigation, this.doms.fcHeadNavigationBar, { hasAdminNewUxChanges: window.hasAdminNewUxChanges });
    this.widget_image = widget_image;
    var data = {}
    data.widget_image = widget_image;
    data.article_url = this.article_url;
    this.callRenderTemplate(fc_landing_buttons_template, this.doms.fcLandingPageContainer, {integration_image: integration_image});
    this.callRenderTemplate(fc_connect_exisiting_template, this.doms.fcExistingAccountContainer, data);
    this.onsignup = signup_inprogress
    if (isFcExist !== "true") {
        jQuery(this.doms.fcFormBlock + "," + this.doms.fcControlBtns + "," + this.doms.fcLandingPageContainer).hide();
        FchatIntegrationUtils.genericAjaxHandler(
            this.url + "/config_data",
            "GET", {},
            this.purposes.get
        );
    } else {
        jQuery(this.doms.fcControlBtns + "," + this.doms.fcFormBlock).hide();
        if (this.onsignup === "true") {
            this.signup_loader(true);
        } else {
            this.signup_loader(false);
        }
        FchatIntegrationUtils.bindActions();
    }
};
FchatIntegrationUtils.bindActions = function (data) {
    var self = this;
    jQuery(".create-new-fc").on("click", function () {
        jQuery(self.doms.fcLandingPageContent + "," + self.doms.fcSupport).hide();
        jQuery(self.doms.fcCreateNewAccountContainer).show();
        self.genericAjaxHandler(
            self.url + "/signup",
            "GET", {},
            self.purposes.signup
        )
    });
    jQuery(".link_btn").on("click", function () {
        jQuery(self.doms.fcLandingPageContent + "," + self.doms.fcSupport + "," + self.doms.fcCreateNewAccountContainer).hide();
        jQuery(self.doms.fcControlBtns + "," + self.doms.fcFormBlock).show();
        jQuery("[name=app_id], [name=widget_token]").data('regex-pattern', "/^[a-z0-9]{8}-[a-z0-9]{4}-[a-z0-9]{4}-[a-z0-9]{4}-[a-z0-9]{12}$/");
    });
    
    jQuery(".submitbtn").on("click", function () {
        var form = jQuery(self.doms.fcExistingAccountContainer);
        if (form.valid()) {
            var linkdata = {
                freshchat_account: {
                    app_id: jQuery("[name=app_id]").val(),
                    token: jQuery("[name=widget_token]").val()
                }
            };
            FchatIntegrationUtils.genericAjaxHandler(
                self.url,
                "POST",
                ItilUtil.protoJSONStringify(linkdata),
                self.purposes.link
            );
        } else {
            toastr.warning(I18n.t("js_translations.freshchat.req_fields_error"));
        }
    });
    jQuery(self.doms.fcExistingAccountContainer).validate({
        onkeyup: false,
        focusCleanup: false,
        focusInvalid: true,
        rules: {
            app_id: {
                regex_validity: ""
            },
            widget_token: {
                regex_validity: ""
            }
        },
        messages: {
            app_id: {
                regex_validity: I18n.t("js_translations.freshchat.validity_id_error")
            },
            widget_token: {
                regex_validity: I18n.t("js_translations.freshchat.validity_key_error")
            }
        },
        errorPlacement: function (error, element) {
            error.insertAfter(element);
        }
    });
    jQuery(".fchat-cancel").on("click", function () {
        jQuery(self.doms.fcLandingPageContent + "," + self.doms.fcSupport).show();
        jQuery(self.doms.fcControlBtns + "," + self.doms.fcFormBlock).hide();
    });
    jQuery(".unlink_btn").on("click", function () {
        var fc_modal_template_options = {
            modal_id: "fc_delete_modal",
            modal_title: I18n.t("js_translations.freshchat.modal_title"),
            classes: "auto-height",
            cancel_button_class: "btn",
            submit_button_class: "btn btn-primary",
            cancel_button_id: "fc_unlink_cancel",
            submit_button_id: "fc_unlink_confirm",
            cancel_text: I18n.t("js_translations.cancel"),
            submit_text: I18n.t("js_translations.unlink"),
            modal_body_content: I18n.t("js_translations.freshchat.modal_body_content"),
            submit_url: "javascript:void(0);"
        };
        var fc_modal_template = HBSUtils.getTemplate("components/hbs_modal");

        jQuery("body").append(fc_modal_template(fc_modal_template_options));
        jQuery("#fc_unlink_confirm").off("click").on("click", function () {
            FchatIntegrationUtils.genericAjaxHandler(
                self.url,
                "DELETE", {},
                self.purposes.unlink
            );
        });
    });

    jQuery(".widget-toggle").on("change", 'input[name="widget_enabled"]', function () {
        var value = jQuery("[name=widget_enabled]").is(":checked") ? 1 : 0;
        var data = {
            freshchat_account: {
                portal_widget_enabled: value,
                portal_check: "all"
            }
        };
        FchatIntegrationUtils.genericAjaxHandler(
            self.url,
            "PUT",
            ItilUtil.protoJSONStringify(data),
            self.purposes.toggle
        );
    });
    jQuery('input[name="All-Portals"]').on("change", function () {
        var data = {
            freshchat_account: {
                portal_check: jQuery("[name='All-Portals']:checked").val()
            }
        };
        FchatIntegrationUtils.genericAjaxHandler(
            self.url,
            "PUT",
            ItilUtil.protoJSONStringify(data),
            self.purposes.portal
        );
    });
    jQuery(self.doms.fcPortalCheckbox).change(function () {
        var status = [];
        jQuery(self.doms.fcPortalCheckbox + " input[type='checkbox']").each(function () {
            if (this.checked) {
                status.push(this.name);
            }
        });
        var data = {
            freshchat_account: {
                selected_portals: status
            }
        };
        FchatIntegrationUtils.genericAjaxHandler(
            self.url,
            "PUT",
            ItilUtil.protoJSONStringify(data),
            self.purposes.select_portals
        );
    });
};

FchatIntegrationUtils.renderBycurrent = function (purpose, data) {
    var self = this;
    var templates = HBSUtils.getTemplates("freshchat/");
    var fc_support_template = templates["support"];
    var fc_checkbox_template = templates["checkbox_list"];
    if (purpose === self.purposes.link) {
        location.reload();
        toastr.success(I18n.t("js_translations.freshchat.link_success"))
    } else if (purpose == self.purposes.signup) {
        FchatIntegrationUtils.signupAsyncHandler();
    } else if (purpose === self.purposes.unlink) {
        location.reload();
        jQuery(self.doms.fcSupport + "," + "#fc_delete_modal").hide();
        jQuery(self.doms.fcLandingPageContent).show();
        toastr.success(I18n.t("js_translations.freshchat.unlink_success"))

    } else if (purpose === self.purposes.toggle) {
        value = jQuery("[name=widget_enabled]").is(":checked");
        if (value) {
            toastr.success(I18n.t("js_translations.freshchat.widget_enabled"));
            if (data.msp_enabled) {
                jQuery(self.doms.fcPortalEnable).show();
            }
        } else {
            jQuery(self.doms.fcPortalEnable).hide();
            toastr.success(I18n.t("js_translations.freshchat.widget_disabled"));
        }
    } else if (purpose === self.purposes.get) {
        data.widget_url = self.widget_image;
        data.domainUrl = self.portaldomain;
        self.callRenderTemplate(fc_support_template, self.doms.fcSupport, data);
        jQuery(self.doms.fcPortalCheckbox).hide();
        jQuery(self.doms.fcCreateNewAccountContainer).hide();
        if (data.portal_widget_enabled === 1 && data.msp_enabled) {
            jQuery(self.doms.fcPortalEnable).show();
            if (data.portal_check === "selected") {
                jQuery('input[value="selected"]').prop("checked", true);
                self.callRenderTemplate(fc_checkbox_template, self.doms.fcPortalCheckbox, data);
                jQuery(self.doms.fcPortalCheckbox + " input[type='checkbox']").each(function () {
                    if (data.selected_portals && data.selected_portals.include(this.name)) {
                        jQuery(this).prop("checked", true);
                    }
                });
                jQuery(self.doms.fcPortalCheckbox).show();
            }
        } else {
            jQuery(self.doms.fcPortalEnable).hide();
        }
        FchatIntegrationUtils.bindActions();
    } else if (purpose === self.purposes.portal) {
        if (jQuery("[name='All-Portals']:checked").val() === "selected") {
            self.callRenderTemplate(fc_checkbox_template, self.doms.fcPortalCheckbox, data);
            jQuery(self.doms.fcPortalCheckbox).show();
        } else {
            jQuery(self.doms.fcPortalCheckbox).hide();
        }
    }
};
FchatIntegrationUtils.callRenderTemplate = function (template, container, data) {
    new HBSComponent({
        el: container,
        compiledTemplateFn: template,
        data: data
    });
};
FchatIntegrationUtils.genericAjaxHandler = function (url, type, dataObj, purpose) {
    var self = this;
    privateApiAjax({
        type: type,
        contentType: "application/json",
        data: dataObj,
        url: url,
        success: function (data, status, xhr) {
            FchatIntegrationUtils.renderBycurrent(purpose, data);
        },
        error: function (error) {
            if (purpose === self.purposes.link) {
                if(error.status == 422 && error.responseText && error.responseText.length)
                    toastr.error(JSON.parse(error.responseText)['message']);
                else 
                    toastr.error(I18n.t("js_translations.freshchat.link_error"));
            }
            else if (purpose === self.purposes.signup) {
                location.reload();
                if (error.status == 404) {
                    toastr.error(I18n.t("js_translations.freshchat.signup_data_missing_error"));
                } else {
                    toastr.error(I18n.t("js_translations.freshchat.signup_error"));
                }
            } else if (purpose === self.purposes.unlink) {
                toastr.error(I18n.t("js_translations.freshchat.unlink_error"));
            } else if (purpose === self.purposes.get) {
                toastr.error(I18n.t("js_translations.freshchat.load_data_error"));
            }
        }
    });
};

FchatIntegrationUtils.signupAsyncHandler = function(){
    var intervalCounter = 0;
    asyncSignup.previewCall = setInterval(function() {
        intervalCounter++;
        if (intervalCounter >= 10) {
            clearInterval(asyncSignup.previewCall);
        }
        privateApiAjax({
            type: "GET",
            url: FchatIntegrationUtils.url + "/signup-status",
            success: function(res) {
                if (res.signup_completed) {
                    toastr.success(I18n.t("js_translations.freshchat.link_success"));
                    clearInterval(asyncSignup.previewCall);
                    location.reload();
                }
            },
            error: function(err) {
                clearInterval(asyncSignup.previewCall);
                toastr.error(I18n.t("js_translations.common.something_went_wrong"));
            }
        });
    }, 20000);
};
