# frozen_string_literal: true
module Admin
  module DkimConfigConstants
    SUB_DOMAIN = 'fsdkim'
    DEFAULT_SELECTOR = 'fs'

    INVALID_DOMAINS = Array(AppConfig['base_domain'][Rails.env]) + EMAIL_SERVICE_CONFIG[:dkim][:exclude_domain]

    # when dkim records removed and generated again, selector value will be incremented by 3.
    SELECTOR_INCREMENT_VALUE = 3

    # default dkim selector is fs, fs2 and fs3. Next available selector should be used fs4.
    DEFAULT_SELECTOR_VALUE = 4

    MAX_SELECTOR_LIMIT = 255

    DEFAULT_ORDER_BY = :created_at
  end
end
