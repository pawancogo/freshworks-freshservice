var workspaceUtils = {};

workspaceUtils.addWorkspaceAdminsField = function(fieldSelectorId, onChange, isOnboarding = false, currentUser = {}, extraParams = {}) {
    var optionsFormat = function(result, container, query) {
        return '<div class="ws-agents-selected"><span class="'+(result.is_agent ? 'ficon-agents' : 'ficon-requester-icon')+'"></span>'+result.value + ' (' + result.email +')</div>';
    }
    var resultFormat = function(result, container, query) {
        return '<div class="ws-agent-option"><div>' + result.value + '<span class="select2_list_detail"> (' + result.email + ')</span></div><div class="user-tag"><span class="user-icon '+(result.is_agent ? 'ficon-agents' : 'ficon-requester-icon')+'"></span>'+(I18n.t('js_translations.api_form_fields.change.'+(result.is_agent ? 'agent' : 'requester')))+'</div></div>';
    }

    const $select = jQuery(fieldSelectorId).select2({
        placeholder: I18n.t('js_translations.workspace.search_admins'),
        minimumInputLength: 2,
        multiple: true,
        allowClear: true,
        maximumSelectionSize: 5,
        dropdownOffset: true,
        ajax: {
            url: '/search/autocomplete/requesters',
            dataType: 'json',
            data: function (term) {
                return { q: term, exclude_system_user: true, exclude_business_agents: extraParams.isITtemplate };
            },
            results: function (data) {
                var results = [];
                jQuery.each(data.results, function(i, item){
                    if(!item.deleted) {
                        results.push({id: item.id, value: item.value, email: item.email, is_agent: item.helpdesk_agent});
                    }
                });
                return { results: results }
            }
        },
        specialFormatting: true,
        formatResult: resultFormat,
        formatSelection: optionsFormat,
        formatNoMatches: function () { return I18n.t("js_translations.select2.no_matches_found"); },
        formatInputTooShort: function (input, min) { 
            return isOnboarding ? I18n.t('js_translations.ws_workspace_admins_search') : I18n.t("js_translations.workspace.search_ws_admins");
        },
        formatSelectionTooBig: function (limit) { 
            return '<div class="fs-banner warning"><div class="banner-content">'+I18n.t("js_translations.workspace.max_user_warning", { max_value: limit })+'</div></div>';
        },
    }).on('change', onChange);

    // Preselecting current user
    if (currentUser && currentUser.id) {
        $select.select2('data', [currentUser]);
        $select.val([currentUser.id]).trigger('change');
    }
};


workspaceUtils.handleLicenseAddition = function(templateType, workspaceAdmins, availableLicensesData, businessAgentAddon) {
    var licenseTypes = {
        business_agent: 'business_agent',
        it_agent: 'it_agent',
        occasional: 'occasional'
    },
    isItTemplate = templateType == 'it',
    availableLicenses = Object.create(availableLicensesData),
    selectedRequestersAsAdmins = [];
    workspaceAdmins.forEach(function(user){
        if(!user.is_agent) {
            if(businessAgentAddon && !isItTemplate && availableLicenses.business_licenses) {
                --availableLicenses.business_licenses;
                user.license = {
                    id: licenseTypes.business_agent,
                    name: I18n.t('js_translations.license.business_fulltime')
                }
            } else if(availableLicenses.technical_licenses) {
                --availableLicenses.technical_licenses;
                user.license = {
                    id: licenseTypes.it_agent,
                    name: businessAgentAddon ? I18n.t('js_translations.license.it_fulltime') : I18n.t('js_translations.license.full_time')
                };
            } else {
                user.license = {
                    id: licenseTypes.occasional,
                    name: businessAgentAddon ? I18n.t('js_translations.license.it_occasional') : I18n.t('js_translations.license.occasional')
                };
            }
            selectedRequestersAsAdmins.push(user);
        }
    });
    return selectedRequestersAsAdmins;
}

workspaceUtils.addWorkspaceCreateBanners = function(templateType, businessAgentAddon, bannerSelectorId) {
    jQuery(bannerSelectorId).fsBanner({
        content: I18n.t('js_translations.workspace.'+((businessAgentAddon && templateType == 'it') ? 'it_requester_license_info' : 'non_it_requester_license_info')) + '<a href="https://support.freshservice.com/en/support/solutions/articles/50000005553" rel="noopener noreferrer" target="_blank">'+' '+I18n.t('js_translations.common.know_more')+'.</a>',
        canClose: false,
        type: 'info'
    });
}
