# frozen_string_literal: true
module AccountSignup
  class CloudTypeValidation < ApiValidation
    attr_accessor :name, :template_type, :msp

    WHITELISTED_CLOUD_TYPE_PARAMS = [:name, :template_type, :msp]

    validates :name, required: true, custom_inclusion: { in: Subscription::CLOUD_TYPES.values }
    validates :template_type, required: true, allow_blank: false, custom_inclusion: { in: ['it'] }, unless: :esm_cloud_type?
    validates :template_type, required: false, allow_blank: false, custom_inclusion: { in: Workspace::ALLOWED_TEMPLATE_TYPES.map(&:to_s) - ['it'] }, if: :esm_cloud_type?
    validates :msp, required: false, allow_blank: false, custom_inclusion: { in: proc { |x| x.esm_cloud_type? ? [] : [true] } }, data_type: { rules: 'Boolean' }

    def esm_cloud_type?
      name&.upcase == Subscription::CLOUD_TYPES[:esm]
    end
  end
end
