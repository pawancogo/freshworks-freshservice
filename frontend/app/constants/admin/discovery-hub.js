const PLAN_TYPE = {
    BASIC: 'basic',
    ADVANCED: 'advanced'
}

const PLAN_FEATURES = {
    [PLAN_TYPE.BASIC]: [
        'fs.discovery_hub.basic.features.agent_discovery',
        'fs.discovery_hub.basic.features.agent_less_discovery',
        'fs.discovery_hub.basic.features.cloud_discovery'
    ],
    [PLAN_TYPE.ADVANCED]: [
        'fs.discovery_hub.advanced.features.application_dependency_mapping',
        'fs.discovery_hub.advanced.features.rec_normalization',
        'fs.discovery_hub.advanced.features.automated_recon',
        'fs.discovery_hub.advanced.features.data_center',
        'fs.discovery_hub.advanced.features.resource_utilization',
        'fs.discovery_hub.advanced.features.cloud_recommendation',
        'fs.discovery_hub.advanced.features.storage_discovery',
        'fs.discovery_hub.advanced.features.ip_address_management'
    ]
};

const PARA_MAX_CHAR = 3000;

const DISC_CUSTOMER_TYPES = {
    ITAM_NEW_USER: 1,
    EXIS_BASIC_USER: 2,
    EXIS_ADVAN_USER: 3,
    HYBRID_USER: 4
}

const DISCOVERY_HUB_SOLUTION_ARTICLE = 'https://support.freshservice.com/en/support/solutions/articles/50000010238-discovery-hub';

const DISCOVERY_HUB_PAGE = 'discoveryHubAdmin';

const DESC_LIMIT = 45; // contains within 2 lines

const MKP_APP_CATEGORIES = {
	integrations: {
        title: 'fs.discovery_hub.integrations',
        desc: 'fs.discovery_hub.integrations_desc',
        collectionList: ['integrations']
    },
	cloudDiscovery: {
        title: 'fs.cloud_management.integration.cloud_discovery_title',
        desc: 'fs.cloud_management.integration.subtitle',
        collectionList: ['cloud_discovery']
    },
	sassDiscovery: {
        title: 'fs.discovery_hub.saas_discovery',
        collectionList: ['saas_management_idm_apps', 'saas_management_direct_integration_apps'],
        saas_management_idm_apps: 'fs.discovery_hub.saas_management_idm_apps_desc',
        saas_management_direct_integration_apps: 'fs.discovery_hub.saas_management_direct_integration_apps_desc',
    }
};

const PLAN_BADGE = {
    BASIC: {
        id: 1,
        type: 'white',
        labelKey: 'fs.discovery_hub.current_plan'       
    },
    ADVANCED: {
        id: 2,
        type: 'blue-inverse',
        labelKey: 'fs.common.recommended'
    },
    ADVANCED_CURRENT: {
        id: 3,
        type: 'white',
        labelKey: 'fs.discovery_hub.current_plan'
    }
}

// platform options for main appliance
const PLATFORM_OPTIONS_MA = [{
    id: 'ovf', label: 'fs.discovery_hub.platform.vmware_oracle'
}, {
    id: 'qcow2', label: 'fs.discovery_hub.platform.xen_openstack'
}, {
    id: 'vhd', label: 'fs.discovery_hub.platform.microsoft_hyperv'
}, {
    id: 'xva', label: 'fs.discovery_hub.platform.citrix_xenserver'
}];

// platform options for remote collector
const PLATFORM_OPTIONS_RC = [{
    id: 'ovf_rc', label: 'fs.discovery_hub.platform.vmware_oracle_rc'
}, {
    id: 'qcow2_rc', label: 'fs.discovery_hub.platform.xen_openstack_rc'
}, {
    id: 'vhd_rc', label: 'fs.discovery_hub.platform.microsoft_hyperv_rc'
}];


const STEPS_CONFIGURE = [{
    id: 'd42_ma',
    icon: 'download',
    title: 'fs.discovery_hub.steps_configure.setup_d42_appliance.title',
    name: 'fs.discovery_hub.steps_configure.setup_d42_appliance.name',
    desc: 'fs.discovery_hub.steps_configure.setup_d42_appliance.desc',
    platformRequired: true,
    platformOptions: PLATFORM_OPTIONS_MA,
    videoTitle: 'fs.discovery_hub.steps_configure.setup_d42_appliance.video_title',
    videoLink: 'https://fast.wistia.com/embed/iframe/tr8uuhjq1q'
}, {
    id: 'd42_lic',
    icon: 'password_key',
    title: 'fs.discovery_hub.steps_configure.get_license.title',
    name: 'fs.discovery_hub.steps_configure.get_license.name',
    desc: 'fs.discovery_hub.steps_configure.get_license.desc',
    platformRequired: false,
    videoTitle: 'fs.discovery_hub.steps_configure.get_license.video_title',
    videoLink: 'https://fast.wistia.com/embed/iframe/f07uh6huik'
}, {
    id: 'd42_rc',
    icon: 'antenna',
    title: 'fs.discovery_hub.steps_configure.deploy_collectors.title',
    name: 'fs.discovery_hub.steps_configure.deploy_collectors.name',
    desc: 'fs.discovery_hub.steps_configure.deploy_collectors.desc',
    platformOptions: PLATFORM_OPTIONS_RC,
    platformRequired: true,
    videoTitle: 'fs.discovery_hub.steps_configure.deploy_collectors.video_title',
    videoLink: 'https://fast.wistia.com/embed/iframe/8inh4f71am'
}, {
    title: 'fs.discovery_hub.steps_configure.install_d42.title'
}];

const D42_APP_CONFIG = {
    name: 'device42',
    aws: 'https://aws.amazon.com/marketplace/seller-profile?id=743f843d-704e-4cbf-9400-70181a27cc3b',
    azure: 'https://azuremarketplace.microsoft.com/en-us/marketplace/apps/device42inc.device42?tab=overview',
    MKP_APP_ID: {
        production: 28153,
        staging: 200264
    },
    getting_started: 'https://www.device42.com/getting-started/',
    guide_book: 'https://static.ziftsolutions.com/files/8a9983c78163203a018168af945d2d26/Deployment_Guide.pdf'
}

export {
    STEPS_CONFIGURE,
    PLATFORM_OPTIONS_MA,
    PLATFORM_OPTIONS_RC,
    PLAN_FEATURES,
    PLAN_TYPE,
    DISCOVERY_HUB_SOLUTION_ARTICLE,
    DESC_LIMIT,
    PLAN_BADGE,
    D42_APP_CONFIG,
    MKP_APP_CATEGORIES,
    DISCOVERY_HUB_PAGE,
    PARA_MAX_CHAR,
    DISC_CUSTOMER_TYPES
}
