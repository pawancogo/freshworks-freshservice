# frozen_string_literal: true
class ApiIntegrations::ApiFreshbooksController < ApiApplicationController
  include FreshbooksHelper

  METHODS_NEED_ACCOUNTID = Set.new([:fetch_clients, :create_task])
  METHODS_NEED_BUSINESSID = Set.new([:fetch_staff, :fetch_time_entry, :fetch_projects, :create_time_entry, :update_time_entry, :delete_time_entry, :fetch_tasks])
  METHODS_USE_PAGINATION = Set.new([:fetch_clients, :fetch_tasks, :fetch_projects])
  FRESHBOOKS_SERVICES_TYPE = 2

  before_action :validate_filter_params, only: [:fetch_clients, :fetch_tasks, :fetch_projects]
  before_action  :load_object, :verify_freshbooks_tokens, :construct_options
  before_action  :change_hours_to_seconds, only: [:create_time_entry, :update_time_entry]
  before_action :validate_task_params, only: :create_task

  [:fetch_staff, :fetch_clients, :fetch_tasks, :fetch_projects].each do |method_name|
    define_method method_name do
      res_data = get_response_from_freshbooks(method_name)
      render_response(res_data)
    end
  end

  def create_task
    @options[:body] = { billable_item: params[:api_freshbook] }
    @options[:body][:billable_item][:type] = FRESHBOOKS_SERVICES_TYPE
    res_data = get_response_from_freshbooks(:create_task)
    render_response(res_data)
  end

  def fetch_time_entry
    res_data = fetch_time_entry_from_freshbooks(params[:time_entry_id]) if  params[:time_entry_id].present?
    render_response(res_data)
  end

  def create_time_entry
    time_entry_id = params[:freshbooks][:time_entry][:timesheetId]
    @options[:time_entry_id] = time_entry_id
    params[:freshbooks][:time_entry].delete('timesheetId')
    @options[:body] = params[:freshbooks]
    res_data = get_response_from_freshbooks(:create_time_entry)
    add_time_entry_to_integrated_resources(res_data, time_entry_id) unless res_data[:exception]
    render_response(res_data)
  end

  def update_time_entry
    generate_params
    res_data = get_response_from_freshbooks(:update_time_entry)
    render_response(res_data)
  end

  def delete_time_entry
    time_entry_id = params[:time_entry_id]
    @options[:time_entry_id] = time_entry_id if time_entry_id
    res_data = get_response_from_freshbooks(:delete_time_entry)
    delete_time_entry_to_integrated_resorces(time_entry_id) unless res_data[:exception] || !verify_params_as_integer(time_entry_id)
    render_response(res_data)
  end

  private

  def validate_filter_params
    params.permit(*ApiConstants::DEFAULT_PARAMS, *ApiConstants::PAGINATE_FIELDS)
    @filter = FilterValidation.new(params, nil, true)
    render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
  end

  def validate_task_params
    params[cname].permit(*PERMITTED_TASK_PARAMS)
    @filter = ApiIntegrations::FreshbooksTaskValidation.new(params[cname])
    render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
  end

  def verify_freshbooks_tokens
    check_and_refresh_oauth_token
  end

  def construct_options
    @options = {
      token: @installed_app.configs[:inputs]['oauth_token'],
    }
    @options[:accountId] = @installed_app.configs[:inputs]['account_id'] if METHODS_NEED_ACCOUNTID.include?(action)
    @options[:businessId] = @installed_app.configs[:inputs]['company_id'] if METHODS_NEED_BUSINESSID.include?(action)
    return unless METHODS_USE_PAGINATION.include?(action)
    @options[:page] = @filter.page || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]
    @options[:per_page] = @filter.per_page || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
  end

  def change_hours_to_seconds
    return if params[:freshbooks]['time_entry']['duration'].nil?
    params[:freshbooks]['time_entry']['duration'] = params[:freshbooks]['time_entry']['duration'].to_f
    params[:freshbooks]['time_entry']['duration'] *= 3600
  end

  def render_response(res_data)
    @json_response = res_data.to_json
    render '/json_response', status: res_data[:res_code]
  end

  def generate_params
    remote_integratable_id = params[:freshbooks][:time_entry][:time_entry_id]
    return unless verify_params_as_integer(remote_integratable_id)
    integrated_resource = @installed_app.integrated_resources.find_by(remote_integratable_id: remote_integratable_id)
    if integrated_resource[:config_data].nil?
      get_and_update_res_data_to_db(remote_integratable_id, integrated_resource)
      integrated_resource.reload
    end
    body = prepare_params_for_update(integrated_resource)
    @options[:body] = body if body
    @options[:time_entry_id] = remote_integratable_id if remote_integratable_id
  end

  def prepare_params_for_update(integrated_resource)
    {
      "time_entry":{
        "is_logged": true,
        "note":  params['freshbooks']['time_entry']['note'],
        "duration":  params['freshbooks']['time_entry']['duration'],
        "started_at": params['freshbooks']['time_entry']['date'],
        "client_id": integrated_resource[:config_data][:time_entry][:client_id],
        "project_id": integrated_resource[:config_data][:time_entry][:project_id],
        "service_id": integrated_resource[:config_data][:time_entry][:service_id],
        "billable": params['freshbooks']['time_entry']['billable']
      }
    }
  end

  def delete_time_entry_to_integrated_resorces(remote_integratable_id)
    integrated_resource = @installed_app.integrated_resources.find_by(remote_integratable_id: remote_integratable_id)
    resource = { integrated_resource: { 'remote_integratable_id' => integrated_resource[:remote_integratable_id], :account => current_account}}
    Integrations::IntegratedResource.delete_resource_by_remote_integratable_id(resource)
  end

  def fetch_time_entry_from_freshbooks(remote_integratable_id)
    options = {
      token: @installed_app.configs[:inputs]['oauth_token'],
      businessId:  @installed_app.configs[:inputs]['company_id'],
      time_entry_id: remote_integratable_id
    }
    get_response_from_freshbooks(:fetch_time_entry, options)
  end

  def get_and_update_res_data_to_db(remote_integratable_id, integrated_resource)
    res = fetch_time_entry_from_freshbooks(remote_integratable_id)
    config_data = config_data_params(res)
    integrated_resource.config_data = config_data
    integrated_resource.save!
  end
end
