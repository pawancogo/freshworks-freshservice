# frozen_string_literal: true
module Itil
  module AssetsConcern
    extend ActiveSupport::Concern

    included do
      include Itil::ApiChildObjectHelper

      skip_before_action :load_object
      before_action :validate_itam_powered_from_device42, prepend: true
      before_action :load_parent_meta, :load_parent_object, :check_privilege
      before_action :validate_filter_params, only: [:index]
      before_action :permit_params, :validate_params, :delegator_validation, only: [:associate, :detach]
    end

    def index
      load_objects
      render_response
    end

    def associate
      @parent.update(permit_hash({ cmdb_requests_attributes: cmdb_request_values }))
      load_objects
      render_response
    end

    def detach
      @itil_assets_delegator.cmdb_request.destroy
      head :no_content
    end

    private

    def scoper
      return @parent.cmdb_impacted_service_requests if filter_impacted_services?
      @parent.cmdb_requests
    end

    def validate_itam_powered_from_device42
      log_and_render_404 if Account.current.itam_powered_from_device42?
    end

    def load_objects
      @items = scoper.exclude_archived_ws({ join_table: :item, association_name: 'cmdb_config_items' }).includes(preload_options).all
    end

    def preload_options
      return [item: [:cmdb_ci_level_0_field, :agent, :group]] if filter_impacted_services?
      [:requestable, item: [:cmdb_ci_level_1_field, :user, :ci_type, :department, :location]]
    end

    def accessible_permit_keys
      "Itil::ApiChildObjectConstants::Assets::#{action_name.upcase}_FIELDS".constantize
    end

    def validate_params
      @itil_assets_validation = Itil::AssetsValidation.new(params[cname])
      render_errors(@itil_assets_validation.errors, @itil_assets_validation.error_options) unless @itil_assets_validation.valid?(action)
    end

    def delegator_validation
      @itil_assets_delegator = Itil::AssetsDelegator.new(params[cname], @parent)
      render_custom_errors(@itil_assets_delegator, true) unless @itil_assets_delegator.valid?(action)
    end

    def feature_name
      [:itil_modules, :cmdb]
    end

    def allowed_to_access?
      return super if index?
      super && api_current_user.privilege?(:view_ci)
    end

    def validate_filter_params
      permitted_fields = [@parent_attr.to_s, Itil::ApiChildObjectConstants::TYPE]
      permitted_fields |= [Itil::ApiChildObjectConstants::FILTER] if @parent.class.name.eql?('Itil::Change')
      params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, permitted_fields)
      @filter = Itil::AssetsFilterValidation.new(params, nil, true)
      render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
    end

    def cmdb_request_values
      {
        item_ids: @itil_assets_delegator.item_ids
      }.tap do |hsh|
        hsh[:type] = @itil_assets_delegator.cmdb_request_type if cmdb_impacted_services?
      end
    end

    def render_response
      render_view(Asset::RequestBlueprint, @items, :ok, { view: view_name, root: rook_key })
    end

    def rook_key
      :associated_assets
    end

    def view_name
      :associated_config_items
    end

    def filter_impacted_services?
      cmdb_impacted_services? || filter_name.eql?(Itil::ApiChildObjectConstants::Assets::IMPACTED_SERVICES)
    end

    def cmdb_impacted_services?
      return @cmdb_impacted_services if defined?(@cmdb_impacted_services)
      @cmdb_impacted_services = defined?(@itil_assets_delegator.cmdb_request_type) && @itil_assets_delegator.cmdb_request_type.present?
    end

    def filter_name
      params[Itil::ApiChildObjectConstants::FILTER]
    end
  end
end
