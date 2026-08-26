# frozen_string_literal: true
module Software::ApplicationInsightsTestHelper
  def construct_insight_index(apps, total_costs, purchased_licenses, user_count, insight_type = Software::ApplicationInsightConstants::INSIGHT_TYPES[:operational], compliance_type = 'user_deactivated', billing_cycle = nil, private_request = false, logo_url = nil)
    return [] if apps.count == 0
    insights = (0..(apps.count - 1)).map do |i|
      result = {
        'application_id' => apps[i].id,
        'application_name' => apps[i].name,
        'application_category' => apps[i].category_name,
        'insight_type' => compliance_type.is_a?(Array) ? compliance_type[i] :  compliance_type
      }
      result['user_count'] = user_count
      result['potential_savings'] = (total_costs && total_costs[i]) ? ((total_costs[i] / purchased_licenses) * user_count).round : 0
      result['billing_cycle'] = (total_costs.nil? || total_costs[i].blank?) ? nil : billing_cycle
      result['application_logo_url'] = logo_url if private_request
      
      result
    end
    resp = { 'insights' => insights}
    if private_request
      resp['meta'] = { "#{insight_type}_count" => apps.count, 'currency_symbol' => @account.currency_symbol }
      resp['meta'].merge!({'compliances_count' => 0, 'usage_count' => 0 }) if insight_type.eql? Software::ApplicationInsightConstants::INSIGHT_TYPES[:operational]
    end
    resp
  end

  def create_app_usage_insight(app, type)
    @account.cmdb_application_insights.create(application_id: app.id, type_id: Cmdb::ApplicationInsight::USAGE_INSIGHT_TYPES[type.to_sym])
  end
end
