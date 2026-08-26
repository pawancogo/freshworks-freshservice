# frozen_string_literal: true
module ServiceCatalog
  class ServiceItemsController < ServiceCatalog::ApplicationController
    include Catalog::ItemApiMethods

    skip_before_action :build_object, :load_object
    prepend_before_action_for_account :set_workspace_param, mode: :msp
    before_action :verify_service_item, only: [:destroy, :update]
    before_action :validate_params, :sanitize_params, only: [:create, :update]

    def create
      @response_data = ServiceCatalog::ServiceObjects::ServiceItem.new(params).create_catalog_item
      if @response_data[1] == false
        @response_data = { message: @response_data[0] }
        render '/response', status: :bad_request
      else
        render_view(Catalog::ItemBlueprint, @response_data[0], 200,  {view: :public_api, root: :service_item})
      end
    end

    def update
      @response_data = ServiceCatalog::ServiceObjects::ServiceItem.new(params).update_catalog_item(@item)
      if @response_data[1] == false
        @response_data = { message: @response_data[0] }
        render '/response', status: :bad_request
      else
        render_view(Catalog::ItemBlueprint, @response_data[0], 200,  {view: :public_api, root: :service_item})
      end
    end

    def destroy
      @response_data = ServiceCatalog::ServiceObjects::ServiceItem.new(params).destroy_catalog_item
      if @response_data[1] == false
        @response_data = { message: @response_data[0] }
        render '/response', status: :bad_request
      else
        head :no_content
      end
    end

    private

    def set_workspace_param
      params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    end

    def verify_service_item
      @item = Workspace.current.catalog_items.active.find_by(display_id: params[:id])
      log_and_render_404 unless @item
    end

    def validate_params
      catalog_item_validation = ServiceCatalog::ServiceItemValidation.new(params, @item)
      render_errors(catalog_item_validation.errors, catalog_item_validation.error_options) and return unless catalog_item_validation.valid?(action)
    end

    def sanitize_params
      strip_custom_validation_options_from_params
      catalog_item_delegator = ServiceCatalog::ServiceItemDelegator.new(params)
      render_custom_errors(catalog_item_delegator, true) and return unless catalog_item_delegator.valid?
    end

    def strip_custom_validation_options_from_params
      custom_fields = params.dig(:service_item, :custom_fields)
      strip_validation_keys_from_fields!(custom_fields)
    end

    def admin_module
      true
    end

    def accessible_permit_keys
      WorkspaceStrategies::Helpers::ServiceCatalog.fetch('permitted_service_item_params')
    end
  end
end
