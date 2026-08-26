# frozen_string_literal: true

module ItamPathHelper
  FS_ITAM_URL_MAP = {
    device: '/cmdb/items',
    resource: '/a/cloud-assets',
    software: '/a/applications',
    businessservice: '/a/services'
  }.freeze

  D42_ITAM_URL_MAP = {
    device: { url: '/itam/core/device', feature_to_redirect: :ham_enabled? }.freeze,
    resource: { url: '/itam/core/resource', feature_to_redirect: :ham_enabled? }.freeze,
    software: { url: '/itam/core/software', feature_to_redirect: :sam_enabled? }.freeze,
    businessservice: { url: '/itam/core/businessservice', feature_to_redirect: :ham_enabled? }.freeze
  }.freeze
end
