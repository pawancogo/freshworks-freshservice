# frozen_string_literal: true
module Itil
  class CredentialsFilterValidation < ApiValidation
    attr_accessor :credential_type, :app_name
    validates :credential_type, custom_numericality: { only_integer: true, greater_than: 0, force_allow_string: true }, custom_inclusion: { in: Itil::CredentialsConstants::TYPES.keys, force_allow_string: true }
    validates :app_name, data_type: { rules: String, allow_nil: false }, custom_inclusion: { in: Itil::CredentialsConstants::DEVOPS_APP_NAME }
  end
end
