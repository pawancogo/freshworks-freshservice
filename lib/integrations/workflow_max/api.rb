# frozen_string_literal: true
module Integrations::WorkflowMax::Api
  WORKFLOW_MAX_REFRESH_TOKEN_URL = 'https://identity.xero.com/connect/token'
  WORKFLOW_MAX_BASE_URL = 'https://api.xero.com/workflowmax/3.0'

  WORKFLOW_MAX_APIS = {
    get_time_entry:{ method: 'get', rest_url: 'time.api/get/'},
    update_time_entry: { method: 'put', rest_url: 'time.api/update'}
  }

  def reset_oauth_token(installed_app)
    field_data = build_params_for_reset_oauth_token(installed_app)
    begin
      res_data = make_rest_call(field_data)
    rescue
      Rails.logger.error "workflow_max reset oauth token error #{res_data} "
    end
    return if res_data.nil?
    res = JSON.parse(res_data[:text])
    installed_app.configs[:inputs]['expires_at'] = (Time.now + res['expires_in']).to_i
    installed_app.configs[:inputs]['oauth_token'] = res['access_token']
    installed_app.configs[:inputs]['refresh_token'] = res['refresh_token']
    installed_app.save!
  end

  def validate_and_reset_oauth_token(installed_app)
    token_expired?(installed_app) && reset_oauth_token(installed_app)
  end

  def token_expired?(installed_app)
    (installed_app.configs[:inputs]['expires_at'].to_i - Time.now.to_i) <= 1
  end

  def build_request_for_workflow_max(installed_app)
    req = build_request_params(installed_app)
    params.merge!(req)
  end

  def update_workflowmax_time_entry(inst_app, timeentry, integrated_resource)
    validate_and_reset_oauth_token(inst_app)
    make_get_call_time_entry(inst_app, timeentry, integrated_resource)
  end

  private

  def build_params_for_reset_oauth_token(installed_app)
    {
      body: "grant_type=refresh_token&refresh_token=#{installed_app.configs[:inputs]["refresh_token"]}",
      username: Integrations::OAUTH_CONFIG_HASH['workflow_max']['consumer_token'],
      password: Integrations::OAUTH_CONFIG_HASH['workflow_max']['consumer_secret'],
      content_type: 'application/x-www-form-urlencoded',
      method: 'post',
      domain: WORKFLOW_MAX_REFRESH_TOKEN_URL
    }
  end

  def make_get_call_time_entry(inst_app, timeentry, integrated_resource)
    field_data = {
      method: WORKFLOW_MAX_APIS[:get_time_entry][:method],
      rest_url: WORKFLOW_MAX_APIS[:get_time_entry][:rest_url] + "#{integrated_resource.remote_integratable_id}",
    }
    field_data.merge!(build_request_params(inst_app))
    res_data = make_rest_call(field_data)
    res = JSON.parse(res_data[:text])
    if res['Response']['Status'] == 'OK'
      update_time_entry(inst_app, timeentry, res)
    else
      Rails.logger.error "workflow_max toggle timer error #{res}"
    end
  end

  def update_time_entry(inst_app, timeentry, res)
    field_data = build_params_for_update(inst_app, timeentry, res)
    res_data = make_rest_call(field_data)
    res = JSON.parse(res_data[:text])
    Rails.logger.info "workflow_max toggle timer updated successfully :: #{res}"
  end

  def build_params_for_update(inst_app, timeentry, res)
    field_data = {method:  WORKFLOW_MAX_APIS[:update_time_entry][:method], rest_url: WORKFLOW_MAX_APIS[:update_time_entry][:rest_url]}
    field_data.merge!(build_request_params(inst_app))
    minutes = (timeentry.hours.to_f * 60).ceil
    field_data[:body] = construct_body_for_update(timeentry, res, minutes)
    return field_data
  end

  def construct_body_for_update(timeentry, res, minutes)
    return "<Timesheet><UUID>#{res["Response"]["Time"]["UUID"]}</UUID><Job>#{res["Response"]["Time"]["Job"]["ID"]}</Job><TaskUUID>#{res["Response"]["Time"]["Task"]["UUID"]}</TaskUUID><StaffUUID>#{res["Response"]["Time"]["Staff"]["UUID"]}</StaffUUID><Date>#{res["Response"]["Time"]["Date"].to_time.strftime("%Y%m%m")}</Date><Minutes>#{minutes}</Minutes><Note>#{res["Response"]["Time"]["Note"]}</Note></Timesheet>"
  end

  def build_request_params(inst_app)
    params = {
      oauth_token: inst_app.configs[:inputs]['oauth_token'],
      accept_type: 'application/json',
      domain: WORKFLOW_MAX_BASE_URL
    }
    params[:custom_auth_header] = {}
    params[:custom_auth_header]['Xero-tenant-id'] = inst_app.configs[:inputs]['tenant_id']
    return params
  end

  def make_rest_call(params, request = nil)
    http_request_proxy = HttpRequestProxy.new
    http_request_proxy.fetch(params, request)
  end
end
