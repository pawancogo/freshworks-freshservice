# frozen_string_literal: true
module Export::CustomReports::ScheduleMigration::ScheduleHelper
  def schedule_s3_data(schedule_params)
    {
      custom_report_id: schedule_params[0],
      analytic_report_id: schedule_params[1],
      widget_id: schedule_params[2],
      analytic_schedule: schedule_params[3],
      widget_type: schedule_params[4],
      report_schedule_id: schedule_params[5]
    }
  end

  def get_schedule_url(method = 'GET', type = 'Widget', options = {})
    name_string = (method == 'DELETE') ? "#{method}_URL" : "#{method}_#{type.pluralize.upcase}_URL"
    Export::CustomReports::ScheduleMigration::Constants.const_get(name_string) % options
  end

  def perform_schedule_action(args)
    sc = ServiceHelpers::ServiceClient.new(header, args[:payload]&.to_json, args[:action], get_schedule_url(args[:action]&.to_s.upcase, args[:type]&.to_s&.upcase, args[:options]), :freshvisuals)
    sc.instance_variable_set("@circuit_config", {read_timeout: 150, open_timeout: 150})
    response = sc.make_request
    raise RequestFailedError.new(response) unless response.code == 200
    (args[:action] == :delete) ? JSON.parse(response) : JSON.parse(response)['response']
  end

  def header(token = nil, tenant_id = nil)
    auth_token = token || Export::CustomReports::Helpers::AuthHelper.instance.fetch_auth_token(false)
    header = {
      'Content-Type': 'application/json',
      'x-auth-token': auth_token
    }
    tenant_id = tenant_id || Account.current.id
    header.merge!('tenantId': tenant_id)
    header
  end

  class RequestFailedError < StandardError
    def initialize(response)
      @response_body = response
    end

    def message
      'Analytics api request failed'
    end

    def get_error_response
      @response_body
    end
  end
end
