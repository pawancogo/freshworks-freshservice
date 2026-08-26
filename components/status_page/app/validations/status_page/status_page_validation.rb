# frozen_string_literal: true

module StatusPage
  class StatusPageValidation < ApiValidation
    attr_accessor :name, :domain, :custom_domain, :private

    DOMAIN_REGEX = /^(?!-)[A-Za-z0-9-]+\.status\.#{AppConfig['base_domain'][Rails.env].gsub('.', '\.')}$/
    CUSTOM_DOMAIN_REGEX = /^(?!-)[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]{2,})*(\.[a-zA-Z]{2,8})$/

    validates :name, data_type: { rules: String }
    validates :private, data_type: { rules: 'Boolean' }
    validates :domain, data_type: { rules: String }, custom_format: { with: DOMAIN_REGEX, multiline: true, accepted: 'URL' }
    validates :custom_domain, custom_format: { with: CUSTOM_DOMAIN_REGEX, multiline: true, allow_nil: true, accepted: 'URL' }
    validates :name, :domain, required: true, on: :create
  end
end
