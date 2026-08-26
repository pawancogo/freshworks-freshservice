# frozen_string_literal: true
class FulfillServiceRequestController < ApiApplicationController

  include ApplicationHelper

  skip_before_action :load_object, :build_object
  before_action :load_cmdb_request, only: [:show, :destroy]
  before_action :load_catalog_requested_item, only: [:create]
  before_action :check_software_fulfillment, only: [:create, :destroy]
  before_action :validate_fulfilment_option_modification, only: [:create]
  before_action :validate_params, only: [:create]
  before_action :validate_requested_item_stage, only: [:create]
  before_action :validate_checklist_for_fulfillment, only: [:create]
  before_action :load_assets, :check_asset_permission, :validate_asset_params, :sanitize_params, only: [:create], if: -> { !@is_software }
  before_action :load_application_objects, only: [:create], if: -> { @is_software }

  def show
    config_item = @cmdb_request.item
    result_hash = {
      id: config_item.id,
      asset_state: config_item.asset_state,
      department_id: config_item.department_id,
      department_name: config_item.department_name,
      user_id: config_item.user_id,
      user_name: config_item.user&.name,
      assigned_on_date: account_date_format(config_item.assigned_on, "date"),
      assigned_on_time: account_date_format(config_item.assigned_on, "time"),
      assigned_on: config_item.assigned_on,
    }
    result_hash.merge!(department_hash(config_item)) if config_item.department_id
    result_hash.merge!(user_hash(config_item)) if config_item.user_id

    @response_data = {fulfilled_asset: result_hash}
    render "/response", status: 200
  end

  def create
    @failed_items, @associations = [], []
    if @is_software
      if user_exist_with_given_contract?
        update_catalog_requested_item_stage
        render '/response' and return
      end
      create_association(@application, Cmdb::Request::ITEM_TYPE[:cmdb_application])
      create_or_update_app_user
    else
      @assets.each do |item|
        if params[cname][:update].blank?
          @parent_asset_type.is_consumable? ? create_or_update_consumable_association(item) : create_association(item, Cmdb::Request::ITEM_TYPE[:cmdb_config_item])
        end
        set_quantity(item) if @parent_asset_type.is_consumable?
        update_asset(item)
      end
    end
    update_catalog_requested_item_stage
    @response_data = @failed_items.present? ? { failed_items: @failed_items.map { |i| { errors: i.errors.full_messages.join(', ')} } } : associations_response_data
    render '/response'
  end

  def destroy
    if @cmdb_request.destroy
      head 204
    else
      render_custom_errors
    end
  end

  private

    def asset_scoper
      current_account.config_items
    end

    def application_scoper
      workspaces_with_assets_privilege = User.current.user_workspace_ids(:view_ci)
      Cmdb::Application.where(workspace_id: workspaces_with_assets_privilege, status_id: Cmdb::Application::STATUS_CODES.key(:managed))
    end

    def application_licenses_scoper
      workspaces_with_contracts_privilege = User.current.user_workspace_ids(:view_contracts)
      @application.licenses.where(workspace_id: workspaces_with_contracts_privilege)
    end

    def requested_items_scoper
      workspace_display_ids = User.current.user_workspace_ids(:manage_tickets)
      Catalog::RequestedItem.joins(:ticket)
                            .where('helpdesk_tickets.workspace_id' => workspace_display_ids)
    end

    def feature_name
      FeatureConstants::FULFILL_ASSETS
    end

    def validate_params
      type_specific_fields = @is_software ? FulfillServiceRequestConstants::SOFTWARE_FIELDS : [*FulfillServiceRequestConstants::CI_FIELDS, {'asset' => FulfillServiceRequestConstants::ASSET_FIELDS}]
      params[cname] = params[cname].permit(*FulfillServiceRequestConstants::BASE_FIELDS, *type_specific_fields, {'requested_item' => FulfillServiceRequestConstants::REQUESTED_ITEM_FIELDS})
    end

  def validate_requested_item_stage
    requested_stage = params[cname][:requested_item][:stage]
    render_errors({ stage: 'Invalid stage'}, { code: 'invalid_stage' }) if requested_stage.in?(FulfillServiceRequestConstants::UNPERMITTED_STAGES_FOR_CREATE)
  end

  def validate_checklist_for_fulfillment
    return unless Catalog::RequestedItem.checklist_freezable_stage?(params[cname][:requested_item][:stage].to_i, loaned: @catalog_requested_item.loaned?)
    return if @catalog_requested_item.checklist_completed?

    render_errors({ stage: :checklist_mandatory_items_incomplete })
  end

    def sanitize_params
      assign_level_field_hash
    end

    def validate_url_params
      params.permit(*ApiConstants::DEFAULT_PARAMS)
    end

    def user_exist_with_given_contract?
      @response_data = { user_exist: true }
      @application_user ? ( @license ? @license.id == @application_user.contract_id : @application_user.contract_id.nil? ) : false
    end

    def check_software_fulfillment
      @is_software = @catalog_requested_item&.software? || @cmdb_request&.software?
    end

    def load_catalog_requested_item
      @catalog_requested_item = requested_items_scoper.find_by('catalog_requested_items.id' => params[cname][:requested_item_id])
      render_errors({:requested_item_id => :invalid_id}, {id: params[cname][:requested_item_id]}) and return unless @catalog_requested_item
    end

    def load_application_objects
      @application = application_scoper.find_by(id: params[cname][:application_id])
      log_and_render_404(params[:application_id]) and return false unless @application
      @user = @catalog_requested_item.service_request.requested_for_user
      @application_user = @application.application_users.find_by(user_id: @user.id)
      return unless params[cname][:license_id].present?
      @license = application_licenses_scoper.find_by(display_id: params[cname][:license_id])
      log_and_render_404 and return false unless @license
    end

    def load_assets
      params[cname][:asset_ids] = params[cname][:asset_ids].split(',')
      @assets = asset_scoper.active.permissible(current_user).find_all_by_param(params[cname][:asset_ids])
    end

    def set_asset_type
      is_hardware = (create? ? @assets.first.hardware? : @asset.hardware?)
      @parent_asset_type = (is_hardware ? Cmdb::CiType.hardware : Cmdb::CiType.consumable )
    end

  def load_asset
    @asset = @cmdb_request.item
  end

    def load_cmdb_request
      @cmdb_request = Cmdb::Request.find_by(id: params[:id]) || Cmdb::ApplicationRequest.find_by(id: params[:id])
      log_and_render_404 unless @cmdb_request
    end

  def reset_params
    params[cname] = {asset: FulfillServiceRequestConstants::PUT_BACK_PRESET_VALUES} if @asset.hardware?
    assign_level_field_hash
  end

    def update_catalog_requested_item_stage
      unless @catalog_requested_item.update_attribute(:stage, params[cname][:requested_item][:stage])
        @failed_items << @catalog_requested_item
      end
    end

    def create_association(item, item_type)
      conditions = {item_id: item.id}
      if item_type.eql?(Cmdb::Request::ITEM_TYPE[:cmdb_config_item])
        return if @catalog_requested_item.service_request.cmdb_requests.where(conditions).exists? # Remove check after adding unique index in requests table
        conditions[Cmdb::Request.quantity_field] = params[cname].dig(:quantity, item.display_id.to_s)
        conditions[Cmdb::Request.requested_item_id_field] = @catalog_requested_item.id
        request_item_association = @catalog_requested_item.service_request.cmdb_requests.build(conditions)
      else
        return if @catalog_requested_item.service_request.application_requests.where(conditions).exists? # Remove check after adding unique index in requests table
        request_item_association = @catalog_requested_item.service_request.application_requests.build(conditions)
      end
      (request_item_association.save ? @associations : @failed_items) << request_item_association
    end

  def create_or_update_consumable_association(config_item)
    update_hash = { Cmdb::Request.quantity_field => params[cname][:quantity][config_item.display_id.to_s] }
    if (direct_association_request = directly_associated_request(config_item)).present?
      update_hash[Cmdb::Request.requested_item_id_field] = @catalog_requested_item.id
      (direct_association_request.update(update_hash) ? @associations : @failed_items) << direct_association_request
    elsif (fulfillment_request = fulfilled_request(config_item)).present?
      update_hash[Cmdb::Request.quantity_field] += fulfillment_request.quantity
      update_hash[Cmdb::Request.requested_item_id_field] = nil if @catalog_requested_item.id != fulfillment_request.safe_send(Cmdb::Request.requested_item_id_field) # removing mapping when same consumable asset is fulfilled from more than one catalog requested item
      (fulfillment_request.update(update_hash) ? @associations : @failed_items) << fulfillment_request
    else
      create_association(config_item, Cmdb::Request::ITEM_TYPE[:cmdb_config_item])
    end
  end

  def directly_associated_request(config_item)
    @catalog_requested_item.service_request.cmdb_requests.find_by({ item_id: config_item.id, Cmdb::Request.quantity_field => nil })
  end

  def fulfilled_request(config_item)
    @catalog_requested_item.service_request.cmdb_requests.order(:id).find_by(item_id: config_item.id)
  end

  def associations_response_data
    return { success: true } if @associations.blank?
    view = @is_software ? :associated_apps : :associated_cis
    # Need {success: true} for legacy backward compatibility.
    reload_assets unless @is_software
    Asset::RequestBlueprint.render_as_hash(@associations, view: view, root: :associated_assets).tap do |hsh|
      hsh['success'] = true
    end
  end

  def reload_assets
    cmdb_request_ids = @associations.map(&:id)
    @associations = Cmdb::Request.where(id: cmdb_request_ids).includes(item: [:department, :user])
  end

    def create_or_update_app_user
      @application_user ||= @application.application_users.new(user_id: @user.id)
      @application_user.contract_id = @license&.id
      @failed_items << @application_user unless @application_user.save
    end

    def set_quantity(item)
      existing_quantity = item.quantity || 0
      if create?
        @asset_attributes[:level_field_attributes]["quantity_#{@parent_asset_type.id}"] = [existing_quantity - params[cname][:quantity][item.display_id.to_s], 0].max #avoiding negative quantity
      else
        @asset_attributes[:level_field_attributes]["quantity_#{@parent_asset_type.id}"] = existing_quantity + @cmdb_request.quantity
      end
    end

    def update_asset(item)
      @asset_attributes.permit! if @asset_attributes.is_a?(ActionController::Parameters)
      item.attributes = @asset_attributes
      item.parse_assignment_date if item.hardware?
      unless item.save(validate: false)
        @failed_items << item
      end
    end

    def assign_level_field_hash
      set_asset_type
      @asset_attributes = params.dig(cname,:asset) || {}
      @asset_attributes[:level_field_attributes] = (@parent_asset_type.is_hardware? ? { "asset_state_#{@parent_asset_type.id}" => @asset_attributes.delete(:asset_state) } : {} )
    end

    def allowed_to_access?
      api_current_user.can_fulfill_service_request?
    end

    def check_asset_permission
      access_denied if @assets.empty?
    end

  def validate_asset_params
    fulfill_request_validator = FulfillRequestValidation.new(params[cname], @catalog_requested_item, @assets)
    render_errors(fulfill_request_validator.errors) unless fulfill_request_validator.valid?
  end

    def destroy_app_user
      current_account.cmdb_application_users.find_by(user_id: @cmdb_request.requested_item.service_request.requested_for_user.id, application_id: @cmdb_request.item_id)&.destroy
    end

    def department_hash(config_item)
      {
        department: {
          id: config_item.department_id,
          name: config_item.department_name
        }
      }
    end

    def user_hash(config_item)
      {
        user: {
          id: config_item.user_id,
          name: config_item.user&.name
        }
      }
    end

  def validate_fulfilment_option_modification
    render_errors({ item_type: 'Service Item has been modified'}, { code: :invalid_value }) unless @catalog_requested_item.present? && Catalog::Item.find_by(id: @catalog_requested_item.item_id).item_type == @catalog_requested_item.item_type
  end
end
