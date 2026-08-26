# frozen_string_literal: true
module AccountSignup
  module ParamsHelper
    WHITELISTED_CLOUD_TYPE_PARAMS = [:name, :template_type, :msp]
    DEFAULT_CLOUD_TYPE_PARAMS = {
      name: Subscription::CLOUD_TYPES[:itsm],
      template_type_id: Workspace::TEMPLATE_TYPE[:it]
    }.deep_freeze

    def process_cloud_type_params(ct_params, signup_mode)
      (signup_mode == 'generic') ? DEFAULT_CLOUD_TYPE_PARAMS.dup : construct_ct_params(ct_params)
    end

    def construct_ct_params(ct_params)
      whitelist_and_format_params(ct_params)
      validator = AccountSignup::CloudTypeValidation.new(ct_params)
      return replace_template_type(ct_params) if validator.valid?
      log_cloud_type_error(validator)
      default_itsm_params(ct_params)
    end

    def whitelist_and_format_params(ct_params)
      ct_params.slice!(*WHITELISTED_CLOUD_TYPE_PARAMS) # as we're not using permitted parameters in accounts_controller.
      format_params(ct_params)
    end

    def format_params(ct_params)
      ct_params.each do |k, v|
        case k.to_sym
        when :name
          ct_params[k] = v.upcase
        when :template_type
          ct_params[k] = v.downcase
        when :msp
          (v.to_s == 'true') ? ct_params[k] = true : ct_params.delete(k) # not to persist if msp is false
        end
      end
    end

    def log_cloud_type_error(validator)
      Rails.logger.error "Invalid Cloud Type Params: #{validator.errors.full_messages.to_sentence}"
    end

    def replace_template_type(ct_params)
      return ct_params unless (template_type = ct_params.delete(:template_type))
      ct_params[:template_type_id] = (template_type.to_sym == :marketing) ? Workspace::TEMPLATE_TYPE[:all_purpose] : Workspace::TEMPLATE_TYPE[template_type.to_sym]
      ct_params
    end

    def default_itsm_params(ct_params)
      params = DEFAULT_CLOUD_TYPE_PARAMS.dup
      params[:msp] = true if ct_params[:msp]
      params
    end
  end
end
