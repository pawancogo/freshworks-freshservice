# frozen_string_literal: true

module Admin
  class FreshplugDeprecationConfigurationsValidation < FilterValidation
    attr_reader :support_help_needed, :custom_ssl
    validates :support_help_needed, inclusion: { in: [true, false] }
    validates :custom_ssl, inclusion: { in: [true, false] }
  end
end
