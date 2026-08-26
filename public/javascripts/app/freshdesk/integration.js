var FreshdeskIntegrationUtils = {
    doms: {
        fdHeadNavigationBar: ".desk-head-navigation",
        loaderContainer: "#desk-loader",
        fdLandingPageContainer: ".desk-landing-page-container",
        fdIntgLanding: '#intg-landing-page',
        existingAccount: '.existing-account'
    }
};

FreshdeskIntegrationUtils.init = function(isFdExist, intg_images, fd_domain_name, is_esm_cloud_type) {
    FreshdeskIntegrationUtils.initTemplates();
    FreshdeskIntegrationUtils.fdImage = intg_images.widget_image;
    FreshdeskIntegrationUtils.fsFDImage = intg_images.fs_fd_image;
    FreshdeskIntegrationUtils.isEsmCloudType = is_esm_cloud_type;
    FreshdeskIntegrationUtils.renderFDTemplate(isFdExist, fd_domain_name);
};

FreshdeskIntegrationUtils.initTemplates = function() {
    var fdTemplates = HBSUtils.getTemplates('freshdesk/');
    FreshdeskIntegrationUtils.fd_header_navigation = fdTemplates["sticky_navigation"];
    FreshdeskIntegrationUtils.fd_landing_buttons_template = fdTemplates["landing_buttons"];
    FreshdeskIntegrationUtils.fd_connect_exisiting_template = fdTemplates["connect_existing"];
    FreshdeskIntegrationUtils.fd_integ_landing_template = fdTemplates["integration_landing"];
    FreshdeskIntegrationUtils.fd_field_mapping_template = fdTemplates["field_mapping"];
}

FreshdeskIntegrationUtils.renderFDTemplate = function(isFdExist, fd_domain_name) {
    var data = {
        freshdeskLogo: FreshdeskIntegrationUtils.fdImage
    };
    jQuery(this.doms.loaderContainer).hide();
    jQuery(this.doms.fdHeadNavigationBar).html(FreshdeskIntegrationUtils.fd_header_navigation({}));
    jQuery('.desk-controls-buttons').hide();
    if (isFdExist == "true") {
        data.fd_domain_name = fd_domain_name;
        jQuery(this.doms.fdLandingPageContainer).html(FreshdeskIntegrationUtils.fd_integ_landing_template({
            data: data
        }));
        FreshdeskIntegrationUtils.fetchFieldMapping()
    } else {
        jQuery(this.doms.fdLandingPageContainer).html(FreshdeskIntegrationUtils.fd_landing_buttons_template({
            fs_fd_image: FreshdeskIntegrationUtils.fsFDImage,
            trial_days: window.trialDaysCount,
            is_esm_cloud_type: FreshdeskIntegrationUtils.isEsmCloudType
        }));
    }
    FreshdeskIntegrationUtils.bindActions();
};
FreshdeskIntegrationUtils.fetchFieldMapping = function() {
    privateApiAjax({
        type: "GET",
        contentType: "application/json",
        url: FD_CONSTANTS.API_URL_LIST.FIELD_MAPPING,
        success: function(res) {
            if (res && res.field_mapping && res.field_mapping.product_integration && res.field_mapping.product_integration.mappings !== undefined && res.field_mapping.product_integration.mappings[0].field_mappings.length !== 0) {
                jQuery('#field_mapping_list').html(FreshdeskIntegrationUtils.fd_field_mapping_template({
                    data: res,
                    flow_direction: FD_CONSTANTS.FLOW_DIRECTION
                }));
            }
        },
        error: function(err) {
            toastr.error(I18n.t('js_translations.common.something_went_wrong'));
        }
    });
};

FreshdeskIntegrationUtils.unlinkAccount = function(self) {
    jQuery(self.doms.fdLandingPageContainer).hide();
    jQuery(self.doms.loaderContainer).show();
    privateApiAjax({
        type: "DELETE",
        contentType: "application/json",
        url: FD_CONSTANTS.API_URL_LIST.UNLINK_FRESHDESK,
        success: function(res) {
            jQuery(self.doms.loaderContainer).hide();
            FreshdeskIntegrationUtils.renderFDTemplate(false);
            jQuery(self.doms.fdLandingPageContainer).show();
        },
        error: function(err) {
            jQuery(self.doms.loaderContainer).hide();
            jQuery(self.doms.fdLandingPageContainer).show();
            toastr.error(I18n.t('js_translations.common.something_went_wrong'));
        }
    });
};

FreshdeskIntegrationUtils.bindActions = function(data) {
    var self = this;

    jQuery('.link_btn').on("click", function() {
        jQuery('.desk-controls-buttons').show();
        var data = {
            freshdeskLogo: FreshdeskIntegrationUtils.fdImage
        };
        jQuery(self.doms.fdLandingPageContainer).html(FreshdeskIntegrationUtils.fd_connect_exisiting_template({
            data: data
        }));
    });

    jQuery(".fd-cancel").on('click', function() {
        FreshdeskIntegrationUtils.renderFDTemplate(false);
    });

    jQuery(".submitbtn").on("click", function() {
        jQuery(self.doms.existingAccount).hide();
        jQuery(self.doms.loaderContainer).show();
        var form = jQuery(self.doms.existingAccount);
        if (form.valid()) {
            var fdDomain = jQuery("[name=domain]").val();
            privateApiAjax({
                type: "POST",
                contentType: "application/json",
                url: FD_CONSTANTS.API_URL_LIST.LINK_FRESHDESK,
                data: ItilUtil.protoJSONStringify({
                    fd_domain: fdDomain,
                    api_key: jQuery("[name=api_key]").val()
                }),
                success: function(res) {
                    FreshdeskIntegrationUtils.renderFDTemplate("true", fdDomain);
                },
                error: function(err) {
                    jQuery(self.doms.loaderContainer).hide();
                    jQuery(self.doms.existingAccount).show();
                    var error_response = JSON.parse(err.responseText);
                    if (error_response && error_response.error_message !== '' && error_response.error_message !== undefined) {
                        toastr.error(I18n.t("js_translations.freshdesk." + error_response.error_message));
                    } else {
                        toastr.error(I18n.t('js_translations.common.something_went_wrong'));
                    }
                }
            });
        } else {
            jQuery(self.doms.loaderContainer).hide();
            jQuery(self.doms.existingAccount).show();
        }
    });

    jQuery(".unlink_btn").on("click", function() {
        ItilUtil.createConfirmModal({
            title: I18n.t('js_translations.freshdesk.unlink_acc.title'),
            content: I18n.t('js_translations.freshdesk.unlink_acc.desc'),
            submitClass: 'btn btn-primary',
            confirmCallback: function() {
                return FreshdeskIntegrationUtils.unlinkAccount(self);
            },
            backdrop: "static",
            rel: 'freshdialog',
            submit_label: I18n.t('js_translations.downgrade_policy.proceed_with_edit'),
            close_label: I18n.t('js_translations.cancel')
        });
    });

};