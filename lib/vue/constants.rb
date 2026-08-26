# frozen_string_literal: true
module Vue
  module Constants
    include Vue::PathConstants

    URL_MAPPER = {

      # Admin
      '/itam/autodiscover' => :admin,
      '/itam/discoveryhub' => :admin,
      '/itam/rowmgmt/aws_role' => :admin,

      # TODO: url needs to be updated after conversion.
      '/itam/rackraj/tools/devicetree' => :admin,

      # To differentiate from device
      '/itam/core/device_name_profile' => :admin,
      '/itam/core/deviceignorerule' => :admin,

      # To differentiate from ip
      '/itam/core/ipam_setting' => :admin,

      # All URLs under Custom fields
      %r{^/itam/core/.*_custom_key$} => :admin,

      # Services
      '/itam/core/businessservice' => :business_services,
      '/itam/core/applicationgroup' => :application_groups,
      '/itam/core/appcomp' => :application_component,
      '/itam/core/appcomp_template' => :services,
      '/itam/core/service' => :services,
      '/itam/core/serviceinstance' => :services,
      '/itam/core/scheduledtask' => :services,
      '/itam/core/listener' => :services,
      '/itam/core/servicecommunication' => :services,
      '/itam/core/ignoredservice' => :services,
      '/itam/core/certificate' => :certificates,
      '/itam/core/certificateinstance' => :services,

      # Inventory
      '/itam/core/device' => :inventory,
      '/itam/core/hardware' => :inventory,
      '/itam/core/asset' => :inventory,
      '/itam/core/part' => :inventory,
      '/itam/core/partmodel' => :inventory,
      '/itam/core/rackassettemplate' => :inventory,
      '/itam/core/tap_module_model' => :inventory,
      '/itam/core/resource' => :inventory,
      '/itam/core/cloud_resource' => :inventory,
      '/itam/core/subnet' => :inventory,
      '/itam/rackraj/tools/subnettree' => :inventory,
      '/itam/core/vrfgroup' => :inventory,
      '/itam/core/vlan' => :inventory,
      '/itam/core/ip' => :inventory,
      '/itam/core/natip' => :inventory,
      '/itam/core/dns_records' => :inventory,
      '/itam/core/dns_zone' => :inventory,
      '/itam/core/onprem_db' => :inventory,
      '/itam/core/db_resource' => :inventory,
      '/itam/core/storage' => :inventory,
      '/itam/core/networkshare' => :inventory,
      '/itam/core/cloud_storage' => :inventory,
      '/itam/core/kubernetes' => :inventory,
      # Software
      '/itam/core/software' => :software,
      '/itam/core/software_in_use' => :software,
      '/itam/core/softwareeol' => :software,
      '/itam/core/software_licensing_model' => :software,
      '/itam/core/os' => :software,
      '/itam/core/os_in_use' => :software,
      '/itam/core/oseol' => :software,
      '/itam/core/os_licensing_model' => :software,

      # remaining core links - Admin
      '/itam/core' => :admin,

      '/itam/' => :vue
    }.deep_freeze

    # reverse mapping to get url from module name
    MODULE_URL_MAP = URL_MAPPER.invert.freeze

    ROUTES = {
      business_services: {
        name: '/itam/core/businessservice'
      },
      application_groups: {
        name: '/itam/core/applicationgroup'
      },
      application_component: {
        name: '/itam/core/appcomp'
      },
      certificates: {
        name: '/itam/core/certificate'
      },
      services: {
        name: '/itam/core/service'
      },
      inventory: {
        name: '/itam/core/device'
      },
      software: {
        name: '/itam/core/software'
      }
    }

    URL_PATH_CHECKER_FOR_FULL_PAGE = []
    ESM_LOCAL_MODULES = []
    ESM_LOCAL_MODULES_WITH_BO = []
    WS_URL_SUPPORTED_MODULES = []
  end
end
