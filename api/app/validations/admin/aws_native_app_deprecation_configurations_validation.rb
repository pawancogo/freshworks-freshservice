# frozen_string_literal: true

module Admin
  class AwsNativeAppDeprecationConfigurationsValidation < FilterValidation
    attr_reader :support_help_needed
    validates :support_help_needed, inclusion: { in: [true, false] }
  end
end
