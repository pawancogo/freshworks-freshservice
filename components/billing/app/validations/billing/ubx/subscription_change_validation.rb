# frozen_string_literal: true
class Billing::Ubx::SubscriptionChangeValidation < Billing::Ubx::SubscriptionValidation
  validate :restrict_msp, :validate_entities, if: :validate?

  def validate_entities
    return if errors[:base].present?
    entities_handler.each do |entity, handler|
      validator = handler.new(params: params.dig(:request), existing_addons: [], options: options)
      response = validator.perform
      log_validator_response(entity, response)
      next unless response[:resync]
      error_attr[entity] = validator.populate_errors
    end
    add_error_message unless error_attr.empty?
  end

  def entities_handler
    # check validation request type and return proper entities list
    params[:backward_call] ? ::Ubx::Constants::BACKWARD_ENTITIES_HANDLER : ::Ubx::Constants::ENTITIES_HANDLER.merge(::Ubx::Constants::BACKWARD_ENTITIES_HANDLER)
  end
  # validate only if not downgrade request and not skipped from client param
  # if MSP is enabled we should not allow downgrade. Until it is explicitly skipped via ignore_fs_validation
  # if the call is backward call in esm enabled accounts, it is valid to check
  def validate?
    !((downgrade? && !ma_msp_enabled?) || ignore_fs_validation?) || backward_call?
  end

  def backward_call?
    params[:backward_call]
  end

  def downgrade?
    params.dig(:request, :end_of_term)
  end

  def offline_customer?
    params.dig(:current_subscription, :auto_collection) == Billing::Constants::OFFLINE
  end

  def skip_validation?
    params.dig(:request, :product_misc, :skip_validation)
  end

  def skip_offline_validation?
    params.dig(:request, :product_misc, :skip_offline_validation)
  end

  private

  def add_error_message
    add_errors(:base, construct_error_msg)
  end

  def free_agent_quantity_error
    I18n.t('activerecord.errors.ubx.sprout_agent_quantity') if params.dig(:request, :plan_id)&.match?(/sprout/) && params.dig(:request, :plan_quantity).to_i > Subscription::AGENTS_FOR_FREE_PLAN
  end

  def business_agent_error
    business_agent_error = error_attr[:business_agents].to_s
    error_attr.delete(:business_agents)
    invalid_subscription_change_error = I18n.t('activerecord.errors.ubx.invalid_subscription_change',  entities_count: error_attr.values.join(', '), entities: error_attr.keys.map { |entity| I18n.t("js_translations.downgrade_policy.#{entity}") }.join(', ') ) unless error_attr.empty?
    invalid_subscription_change_error.to_s + business_agent_error
  end

  def plan_change_error
    error_attr[:plan_change]
  end

  def msps_plan_change_error
    I18n.t('activerecord.errors.ubx.invalid_msps_plan_change')
  end

  def cloud_change_error
    error_msg = if error_attr[:agents] && error_attr[:business_agents]
      I18n.t('activerecord.errors.ubx.esm_to_itsm_plan_switch.invalid_it_and_business_agents_count', agents_count: cloud_change_helper_dump[:agent_limit], business_agents_count: cloud_change_helper_dump[:business_agents])
    elsif error_attr[:agents]
      I18n.t('activerecord.errors.ubx.esm_to_itsm_plan_switch.invalid_agents_count', agents_count: cloud_change_helper_dump[:agent_limit])
    elsif error_attr[:business_agents]
      I18n.t('activerecord.errors.ubx.esm_to_itsm_plan_switch.invalid_business_agents_count', business_agents_count: cloud_change_helper_dump[:business_agents])
    end
    error_msg
  end

  def options
    options = {}
    options[:cloud_change_helper] = cloud_change_helper_dump if valid_cloud_change?
    options
  end

  def construct_error_msg
    if msps_invalid_change?
      msps_plan_change_error
    elsif valid_cloud_change?
      cloud_change_error
    else
      plan_change_error || free_agent_quantity_error || business_agent_error
    end
  end

  def valid_cloud_change?
    # !cloud_change_helper.esm_to_itsm? && !cloud_change_helper.itsm_to_esm?
    false
  end

  def msps_invalid_change?
    cloud_change_helper.msp_cloud_type_change?
  end

  def cloud_change_helper_dump
    @cloud_change_helper_dump ||= cloud_change_helper.hash_dump
  end

  def cloud_change_helper
    @cloud_change_helper ||= Billing::Helper::CloudTypeChangeHelper.new(current_account.subscription, params.dig(:request, :plan_id))
  end

  def current_account
    Account.current
  end
end
