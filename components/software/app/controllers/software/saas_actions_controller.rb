# frozen_string_literal: true
class Software::SaasActionsController < Software::ApplicationController
  include Itil::OthersRedis
  include Software::SaasActionConcern
  include Software::RequireFeatureChecksConcern

  skip_before_action :load_object
  before_action :validate_saas_action_params, only: [:status, :trigger_action]
  before_action :load_application, only: [:trigger_action]
  before_action :validate_params, only: [:fields]
  before_action :load_saas_action_service_item, only: [:fields, :trigger_action]
  before_action :sanitize_params, :delegator_validation_trigger_action, :load_objects, only: [:trigger_action]
  before_action :load_sr_status_key, only: [:status, :trigger_action]

  def create_service_item
    saas_category = @current_account.catalog_categories.find_by(Software::SaasActionConstants.saas_action_category)
    saas_category = @current_account.catalog_categories.create(Software::SaasActionConstants.saas_action_category) if saas_category.nil?
    unless catalog_item_scoper.where(name: Software::SaasActionConstants::SAAS_ACTION_SERVICE_ITEM[:name], category_id: saas_category.id).exists?
      saas_item_fields = Software::SaasActionConstants::SAAS_ACTION_ITEM_FIELDS.deep_dup
      saas_item = create_saas_item(saas_category, saas_item_fields)
      SidekiqWorker.enqueue(CatalogItemFormserv, { item_id: saas_item.id, to_db: true })
    end
    head :no_content
  end

  def fields
    render_view(Software::FormFieldBlueprint, load_saas_action_supported_fields, 200, { view: :private_api, root: :saas_action_fields })
  end

  def trigger_action
    set_others_hash_keys(@saas_action_sr_status_key, {status: 'in_progress'})
    set_others_redis_expiry(@saas_action_sr_status_key, 600) # setting TTL as 600 for now
    # sending values in custom_field inside requested_item_value_attributes since the saas action has only custom fields
    SidekiqWorker.enqueue(Software::SaasActionWorker, { user_ids: @items.map(&:user_id), requested_item_values: { "#{@saas_action_service_item.display_id}": { item_id: @saas_action_service_item.id, requested_item_value_attributes: params[cname][:requested_item_value_attributes][:custom_field]}}, redis_key: @saas_action_sr_status_key, id: @saas_action_service_item.id})
    head 204
  end

  def status
    sr_status = get_others_hash_keys(@saas_action_sr_status_key)&.with_indifferent_access
    if sr_status.empty? || sr_status[:status] == 'in_progress'
      @response_data = sr_status
    elsif sr_status[:status] == 'completed'
      load_service_requests_response(sr_status)
    end
    render '/response', status: 200
  end

  private

  def feature_name
    [ FeatureConstants::CMDB, FeatureConstants::SAAS_MANAGEMENT ] # Both feature should be there
  end

  def app_user_scoper
    @application.application_users
  end

  def catalog_item_scoper
    current_account.catalog_items.active
  end

  def load_sr_status_key
    user_ids = (@action == :trigger_action) ? params[cname][:user_ids] : params[:user_ids]
    digest = Digest::MD5.hexdigest(current_user.id.to_s + params[:aktion] + user_ids)
    # unique key to get the service requests creation status
    @saas_action_sr_status_key = Redis::RedisKeys.multi_key(:saas_action_sr, "#{@current_account.id}_#{params[:application_id]}", digest)
  end

  def load_service_requests_response(sr_status)
    @response_data = {}
    success_requests = @current_account.tickets.request_type_tickets.where(id: JSON.parse(sr_status[:success]))
    @response_data[:success] = ::Ticket::TicketBlueprint.render_as_hash(success_requests, { view: :service_request_view, root: :service_requests })
    @response_data[:failure] = JSON.parse(sr_status[:failure]) if sr_status.key?(:failure) # values will be user ids
    set_response_status
    remove_others_redis_key(@saas_action_sr_status_key)
  end

  def set_response_status
    @response_data[:status] = 'success'
    return unless @response_data[:failure].size > 0
    @response_data[:status] = (@response_data[:success].size > 0) ? 'partial_success' : 'failed'
  end

  def create_saas_item(saas_category, saas_item_fields)
    create_params = {
      name: Software::SaasActionConstants::SAAS_ACTION_SERVICE_ITEM[:name],
      description: Software::SaasActionConstants::SAAS_ACTION_SERVICE_ITEM[:description],
      short_description: Software::SaasActionConstants::SAAS_ACTION_SERVICE_ITEM[:short_description],
      category_id: saas_category.id,
      visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
      group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
      fields: to_formserv_format(saas_item_fields),
      workspace_id: saas_category.workspace_id
    }
    current_account.catalog_items.create(create_params)
  end

  def load_application
    @application = Cmdb::Application.find_by(id: params[:application_id])
    log_and_render_404(params[:application_id]) unless @application
  end

  def load_objects
    @input_ids = params[cname][:user_ids].split(',').map { |id| id.to_i }
    @items = app_user_scoper.where(user_id: @input_ids)
  end

  def load_saas_action_service_item
    saas_category = current_account.catalog_categories.find_by(Software::SaasActionConstants.saas_action_category)
    @saas_action_service_item = catalog_item_scoper.find_by('name = ? AND category_id = ?', Software::SaasActionConstants::SAAS_ACTION_SERVICE_ITEM[:name], saas_category.id) if saas_category.present?
    render_request_error :saas_action_form_not_found, ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found] and return false unless @saas_action_service_item.present?
  end

  def load_saas_action_supported_fields
    @saas_action_service_item.fields.select { |field| (Software::SaasActionConstants::SAAS_ACTION_SUPPORTED_FIELD_TYPES.include?(field.field_type) || (field.field_type == 'custom_dropdown' && !field.has_section?)) && !field.skip_field_type? }
  end

  def validate_params
    params.permit(ApiConstants::DEFAULT_PARAMS)
  end

  def validate_saas_action_params
    params_to_validate = params
    service_item_field = nil
    if @action.eql?(:trigger_action)
      render_errors({requested_item_value_attributes: :missing_field}) and return unless params[cname].key?(:requested_item_value_attributes)
      render_errors({custom_field: :missing_field}) and return unless params[cname][:requested_item_value_attributes].key?(:custom_field)
      service_item_field = Software::SaasActionConstants::SERVICE_ITEM_FIELD
      params_to_validate = params[cname]
    end
    params_to_validate.permit(ApiConstants::DEFAULT_PARAMS, Software::SaasActionConstants::SAAS_ACTION_FIELDS, service_item_field)
    @filter = Software::SaasActionValidation.new(params_to_validate)
    render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
  end

  def sanitize_params
    # changing the dropdown ID to its corresponding values, since the frontend ember model can only able to send the ID of the dropdown fields.
    dropdown_name_vs_field = @saas_action_service_item.fields.each_with_object({}) { |field, hash| hash[field.name] = field if field.dropdown? }
    params[cname][:requested_item_value_attributes][:custom_field].each do |key, value|
      next unless dropdown_name_vs_field[key].present?
      params[cname][:requested_item_value_attributes][:custom_field][key] = dropdown_name_vs_field[key].choices.select { |choice| choice.id == value }.first.try(:value) || value
    end
  end

  def delegator_validation_trigger_action
    # changing the custom fields names to its api_name for the use of Catalog::RequestItemsValidation
    custom_fields = params_hash(params[cname][:requested_item_value_attributes])[:custom_field].each_with_object({}) { |(key, value), hash| hash["#{api_name(key)}"] = value }
    delegator_params = ActionController::Parameters.new({custom_fields: custom_fields})
    delegator = Software::SaasActionFieldValidation.new(delegator_params, @saas_action_service_item, User.current)
    render_custom_errors(delegator, true) unless delegator.valid?
  end
end
