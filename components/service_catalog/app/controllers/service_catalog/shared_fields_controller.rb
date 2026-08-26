# frozen_string_literal: true
module ServiceCatalog
  class SharedFieldsController < ::ReferenceForm::FieldsController
    include Catalog::ItemApiMethods

    private

    def construct_options
      super.merge(
        revert_regex_validation_for_display: true,
        strip_validation_keys_from_public_api: !Current.private_api?
      )
    end

    def permit_params
      super
      return if Current.private_api? || params[cname][:field_options].blank?
      strip_validation_keys_from_field_options!(params[cname][:field_options])
    end

    def index_meta(filtered_fields, fields)
      super(filtered_fields, fields).merge(validation_meta(fields))
    end

    def validation_meta(fields)
      {
        validation_enabled_fields_count: get_fields_validation_count(fields),
        max_validation_limit: Catalog::CustomValidationFieldValidator::MAX_SHARED_FIELD_CUSTOM_VALIDATION_FIELDS_LIMIT
      }
    end

    def get_fields_validation_count(fields)
      fields.count(&:validation_enabled?)
    end

    def validate_custom_validation_limit
      opts = params.dig(cname, :field_options)
      return if opts&.dig('validation_constraint').blank?

      limit = Catalog::CustomValidationFieldValidator::MAX_SHARED_FIELD_CUSTOM_VALIDATION_FIELDS_LIMIT
      fields = (params[:action] == 'update') ? @form.fields.reject { |f| f.id.to_s == params[:id].to_s } : @form.fields
      return if get_fields_validation_count(fields) < limit

      render_field_error(nil, ErrorConstants::ERROR_MESSAGES[:max_custom_validation_limit] % { limit: limit }, :max_custom_validation_limit)
    end

    def filter_linked_forms
      ServiceCatalog::ServiceObjects::SharedFieldAssociationsService.new({form_id: @form.service_form_id, field_id: params[:id]}).filter_linked_form_ids(@consolidated_forms.pluck(:service_form_id))
    end

    def derived_form_blueprint
      Catalog::ItemBlueprint
    end
    alias_method :consolidated_form_blueprint, :derived_form_blueprint

    def linked_forms_options
      count = WorkspaceStrategies::Helpers::ServiceCatalog.fetch(:linked_items_count, total_associations_count, @linked_forms&.size)
      { view: :api_linked_service_items, root: :linked_service_items , meta: { count: count, prev_token: @prev_token, next_token: @next_token } }
    end

    def consolidated_forms_options
      meta = { count: @consolidated_forms.total_entries, current_page: @consolidated_forms.current_page, total_pages: @consolidated_forms.total_pages }
      { view: :api_service_items, root: :service_items , meta: meta , linked_form_ids: filter_linked_forms }
    end

    def fetch_linked_forms
      associations = associated_service_forms
      @prev_token = associations[:prev_token]
      @next_token = associations[:next_token]
      applicable_to_workspace_id = construct_applicable_to_workspace_id(params[:applicable_to_workspace_id]) if params[:applicable_to_workspace_id].present?
      @linked_forms = ServiceCatalog::ServiceObjects::ServiceItem.fetch_catalog_items(associations[:ids], applicable_to_workspace_id)
      @linked_forms
    end

    def associated_service_forms
      WorkspaceStrategies::Helpers::ServiceCatalog.fetch(:associated_service_forms, @form.service_form_id, params, params[cname])
    end

    def total_associations_count
      ServiceCatalog::ServiceObjects::SharedFieldAssociationsService.new({form_id: @form.service_form_id, field_id: params[:id]}).get_field_associations_count
    end

    def fetch_consolidated_forms
      applicable_to_workspace_id = construct_applicable_to_workspace_id(params[cname][:applicable_to_workspace_id]) if params[cname][:applicable_to_workspace_id].present?
      @consolidated_forms = ServiceCatalog::ServiceObjects::ServiceItem.paginated_service_items(params[cname], applicable_to_workspace_id)
    end

    def requires_feature
      render_request_error(:require_feature, 403) unless current_account.features_included?(::FeatureConstants::SERVICE_CATALOG)
    end

    def validate_workspace_visibility
      render_field_error(:workspace_id, ErrorConstants::ERROR_MESSAGES[:invalid_workspace].to_s, :invalid_workspace) unless current_workspace && WorkspaceStrategies::Visible.new(module_type: :service_catalog, workspace: current_workspace).call
    end

    def load_form
      @form = current_workspace.service_catalog_reference_form
      log_and_render_404 unless @form
    end

    def link_unlink_field_service
      ServiceCatalog::ServiceObjects::LinkUnlinkField.to_s
    end

    def field_bg_update_service
      ServiceCatalog::ServiceObjects::BackgroundUpdateField.to_s
    end

    def validate_field_limit
      render_field_error(nil, ErrorConstants::ERROR_MESSAGES[:max_field_limit].to_s, :limit_reached) if ::ReferenceForm::ServiceObjects::ValidateField.field_limit_reached?(@form)
    end

    def root_name
      (params[:action] == 'index') ? :shared_fields : :shared_field
    end

    def destroy_service
      ServiceCatalog::ServiceObjects::DestroyMultipleSharedFieldsService.to_s
    end
  end
end
