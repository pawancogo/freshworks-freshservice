# frozen_string_literal: true
class AppCredentialsValidation < ApiValidation
  attr_accessor :credential_id, :app_name, :domain
  DOMAIN_REGEX = /^(?!-)[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]{2,})*(\.[a-zA-Z]{2,6})$/

  validates :app_name, required: true, custom_inclusion: { in: %w(TANIUM) }
  validates :credential_id, required: true, custom_numericality: { allow_nil: false, only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validates :domain, required: true, custom_format: { with: DOMAIN_REGEX, multiline: false, accepted: 'URL' }

  def initialize(request_params)
    super(request_params, nil, true)
  end
end
