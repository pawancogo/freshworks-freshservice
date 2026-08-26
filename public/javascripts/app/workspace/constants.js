var accountPlanIds = {
    starter: [1, 11],
    growth: [2, 5, 7, 3, 12, 8, 17], // essentials in growth plan TODO: @narendran -  Make necessary changes when opening up the BusinessTeamPro Plan.
    pro: [4, 13, 9],
    enterprise: [14, 6, 10]
}

var isStarterPlan = accountPlanIds.starter.includes(window.accountPlanId);
var isGrowthPlan = accountPlanIds.growth.includes(window.accountPlanId);
var isProPlan = accountPlanIds.pro.includes(window.accountPlanId);
var isEnterprisePlan = accountPlanIds.enterprise.includes(window.accountPlanId);
var isESMPlan = window.accountPlanId === 17;

var starterPlanPreviewTabs = [
    I18n.t('js_translations.workspace.workspace_preview.tabs.tab_1'),
    I18n.t('js_translations.workspace.workspace_preview.tabs.tab_2'),
    I18n.t('js_translations.workspace.workspace_preview.tabs.tab_3')
];

var otherPlansCommonPreviewTabs = [
    I18n.t('js_translations.workspace.workspace_preview.tabs.tab_4'),
    I18n.t('js_translations.workspace.workspace_preview.tabs.tab_1'),
    I18n.t('js_translations.workspace.workspace_preview.tabs.tab_2'),
    I18n.t('js_translations.workspace.workspace_preview.tabs.tab_3')
];

var starterPlanPreviewImages = function(templateType) {
    return [
        templateType+'/self_service',
        templateType+'/automate_processes',
        templateType+'/insights'
    ];
}

var otherPlansCommonPreviewImages = function(templateType) {
    return [
        templateType+'/catalog_services',
        templateType+'/self_service',
        templateType+'/automate_processes',
        templateType+'/insights'
    ];
}

var workspaceDetails = {
    exploreWorkspaces: {
        it: {
            template_type: 'it',
            logo_id: 1,
            logo_icon: 'ws-icon-2',
            tabs: isStarterPlan ? starterPlanPreviewTabs : isGrowthPlan ? [
                I18n.t('js_translations.workspace.workspace_preview.tabs.tab_4'),
                I18n.t('js_translations.workspace.workspace_preview.tabs.tab_1'),
                I18n.t('js_translations.workspace.workspace_preview.tabs.tab_2'),
                I18n.t('js_translations.workspace.workspace_preview.tabs.tab_6'),
                I18n.t('js_translations.workspace.workspace_preview.tabs.tab_3'),
            ] : [
                I18n.t('js_translations.workspace.workspace_preview.tabs.tab_4'),
                I18n.t('js_translations.workspace.workspace_preview.tabs.tab_1'),
                I18n.t('js_translations.workspace.workspace_preview.tabs.tab_2'),
                I18n.t('js_translations.workspace.workspace_preview.tabs.tab_7'),
                I18n.t('js_translations.workspace.workspace_preview.tabs.tab_6'),
            ],
            images: isStarterPlan ?  starterPlanPreviewImages('it') : isGrowthPlan ? [
                'it/catalog_services',
                'it/self_service',
                'it/automate_processes',
                'it/manage_assets',
                'it/insights'
            ] : [
                'it/catalog_services',
                'it/self_service',
                'it/automate_processes',
                'it/manage_changes',
                'it/manage_assets'
            ]
        },
        hr: {
            template_type: 'hr',
            logo_id: 2,
            logo_icon: 'ws-icon-7',
            tabs: isStarterPlan ? starterPlanPreviewTabs : [
                I18n.t('js_translations.workspace.workspace_preview.tabs.tab_4'),
                I18n.t('js_translations.workspace.workspace_preview.tabs.tab_1'),
                I18n.t('js_translations.workspace.workspace_preview.tabs.tab_5'),
                I18n.t('js_translations.workspace.workspace_preview.tabs.tab_2'),
                I18n.t('js_translations.workspace.workspace_preview.tabs.tab_3')
            ],
            images: isStarterPlan ? starterPlanPreviewImages('hr') : (isGrowthPlan && !isESMPlan) ? [
                'hr/catalog_services',
                'hr/self_service',
                'hr/automate_processes',
                'hr/insights'
            ] : [
                'hr/catalog_services',
                'hr/self_service',
                'hr/onboard_new_hires',
                'hr/automate_processes',
                'hr/insights'
            ]
        },
        facilities: {
            template_type: 'facilities',
            logo_id: 3,
            logo_icon: 'ws-icon-3',
            tabs: isStarterPlan ? starterPlanPreviewTabs : otherPlansCommonPreviewTabs,
            images: isStarterPlan ? starterPlanPreviewImages('facilities') : otherPlansCommonPreviewImages('facilities')
        },
        legal: {
            template_type: 'legal',
            logo_id: 4,
            logo_icon: 'ws-icon-8',
            tabs: isStarterPlan ? starterPlanPreviewTabs : otherPlansCommonPreviewTabs,
            images: isStarterPlan ? starterPlanPreviewImages('legal') : otherPlansCommonPreviewImages('legal')
        },
        finance: {
            template_type: 'finance',
            logo_id: 5,
            logo_icon: 'ws-icon-4',
            tabs: isStarterPlan ? starterPlanPreviewTabs : otherPlansCommonPreviewTabs,
            images: isStarterPlan ? starterPlanPreviewImages('finance') : otherPlansCommonPreviewImages('finance')
        },
        all_purpose: {
            template_type: 'all_purpose',
            logo_id: 6,
            logo_icon: 'ws-icon-1',
            tabs: isStarterPlan ? starterPlanPreviewTabs : otherPlansCommonPreviewTabs,
            images: isStarterPlan ? starterPlanPreviewImages('all_purpose') : otherPlansCommonPreviewImages('all_purpose')
        }
    },
    switcherIntroduction: {
        header: I18n.t('js_translations.workspace.switcher_intro_popup.header'),
        details: [
            {
                image: 'intro-1',
                title: I18n.t('js_translations.workspace.switcher_intro_popup.title_0'),
                description: [
                    I18n.t('js_translations.workspace.switcher_intro_popup.description_0.info_0'),
                    I18n.t('js_translations.workspace.switcher_intro_popup.description_0.info_1')
                ]
            },
            {
                image: 'intro-2',
                title: I18n.t('js_translations.workspace.switcher_intro_popup.title_1'),
                description: I18n.t('js_translations.workspace.switcher_intro_popup.description_1')
            },
            {
                image: 'intro-3',
                title: I18n.t('js_translations.workspace.switcher_intro_popup.title_2'),
                description: I18n.t('js_translations.workspace.switcher_intro_popup.description_2')
            },
            {
                image: 'intro-4',
                title: I18n.t('js_translations.workspace.switcher_intro_popup.title_3'),
                description: I18n.t('js_translations.workspace.switcher_intro_popup.description_3')
            },
            {
                image: 'intro-5',
                title: I18n.t('js_translations.workspace.switcher_intro_popup.title_4'),
                description: I18n.t('js_translations.workspace.switcher_intro_popup.description_4')
            }
        ]
    }
};


var introPopupWidth = 505;
var primarWSInfoPopupWidth = 500;
var exploreWSInfoPopupWidth = 346;
var createBtnDisabledInfoWidth = 362;
var nudgePopupWidth = 378;
var switcherBtnPopupWidth = 318;
var feedbackContainerWidth = 512;

var licenseTypes = {
    business_agent: 'business_agent',
    it_agent: 'it_agent',
    occasional: 'occasional'
};

var BUSINESS_FULLTIME = { 
    id: 'business_fulltime', 
    name: 'business_agent', 
    display_name: 'js_translations.license.business_fulltime', 
    occasional: false,
    typeText: 'seat'
};

var IT_FULLTIME = { 
    id: 'it_fulltime', 
    name: 'it_agent', 
    display_name: 'js_translations.license.it_fulltime',
    display_name_unless_biz_addon: 'js_translations.license.fulltime_agent',
    occasional: false,
    typeText: 'seat'
};

var IT_OCCASIONAL = { 
    id: 'it_occasional', 
    name: 'it_agent', 
    display_name: 'js_translations.license.it_occasional',
    display_name_unless_biz_addon: 'js_translations.license.occasional_agent',
    occasional: true,
    typeText: 'daypass'
};
