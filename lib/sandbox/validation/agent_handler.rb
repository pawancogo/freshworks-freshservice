# frozen_string_literal: true

class Sandbox::Validation::AgentHandler
  def perform_validation(model_data)
    return unless model_data.present? && model_data[:added].present?
    added_biz_agent_count = model_data[:added].count { |_id, agent| agent[:license_type].eql?(Agent.license_types[:business_agent]) }
    available_biz_agent_license = Account.current.subscribed_business_agent_licenses - Account.current.business_agent_count
    return unless available_biz_agent_license < added_biz_agent_count
    @validation_error = true
    @validation_message = {}
    @validation_message['business_agent'] = {}
    @validation_message['business_agent'][:limit_reached] = I18n.t('js_translations.sandbox.business_agent_limit_reached')
  end
end
