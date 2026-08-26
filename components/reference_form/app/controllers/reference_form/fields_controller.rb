# frozen_string_literal: true
module ReferenceForm
  class FieldsController < ReferenceForm::ApplicationController
    include ReferenceForm::ValidationHelper

    skip_before_action :before_load_object, :after_load_object, :before_build_object, :build_object
    before_action :requires_feature, :validate_workspace_visibility, :load_form
    before_action :load_object, only: [:update, :show, :link, :unlink, :destroy, :archive, :unarchive]
    before_action :permit_params, :validate_custom_validation_limit, only: [:create, :update]
    before_action :verify_field_state, only: [:link, :update, :unlink, :archive]
    before_action :verify_update_in_progress, only: [:link, :update, :unlink, :archive, :unarchive, :destroy]
    before_action :verify_archived_state, only: [:unarchive]
    before_action :validate_field_limit, :sanitize_create_params, only: [:create]
    before_action :sanitize_update_params, only: [:update]
    before_action :validate_link_params, only: [:link, :unlink]
    before_action :permit_bulk_actions_params, :bulk_actions_params_validation, only: [:destroy_multiple, :archive_multiple, :unarchive_multiple]
    before_action :permit_linked_forms_params, :fetch_linked_forms, only: [:linked_forms]
    before_action :permit_consolidated_forms_params, :validate_consolidated_forms_params, :fetch_consolidated_forms, only: [:consolidated_forms]

    def create
      response = ReferenceForm::ServiceObjects::CreateField.new(params[cname], @form).call
      if response.success
        render_view(blueprint, response.field, :created, construct_options)
      else
        handle_errors(response)
      end
    end

    def update
      response = ReferenceForm::ServiceObjects::UpdateField.new(params[cname], @form, @item).call
      if response.success
        render_update_success_response(response)
      else
        handle_errors(response)
      end
    end

    def show
      render_view(blueprint, @item, :ok, construct_options)
    end

    def index
      index_params = ReferenceForm::ServiceObjects::FilterParams.new(params[cname]).call
      all_fields = fields_scoper
      fields = ReferenceForm::ServiceObjects::FilterFields.new(all_fields, index_params).call
      render_view(blueprint, fields, 200, { **construct_options, meta: index_meta(fields, all_fields) })
    end

    def link
      link_attributes = params[cname].deep_dup
      link_attributes[:action] = :link
      link_or_unlink(link_attributes)
    end

    def unlink
      unlink_attributes = params[cname].deep_dup
      unlink_attributes[:action] = :unlink
      link_or_unlink(unlink_attributes)
    end

    def destroy
      destroy_fields(params)
    end

    def destroy_multiple
      destroy_fields(params[cname])
    end

    def linked_forms
      render_view(derived_form_blueprint, @linked_forms, 200, linked_forms_options)
    end

    def archive
      response = ReferenceForm::ServiceObjects::FieldStateService.new(@form, params).archive_field
      render_state_change_response(response)
    end

    def unarchive
      response = ReferenceForm::ServiceObjects::FieldStateService.new(@form, params).unarchive_field
      render_state_change_response(response)
    end

    def archive_multiple
      response = ReferenceForm::ServiceObjects::FieldStateService.new(@form, params[cname]).archive_fields
      bulk_actions_response(response)
    end

    def unarchive_multiple
      response = ReferenceForm::ServiceObjects::FieldStateService.new(@form, params[cname]).unarchive_fields
      bulk_actions_response(response)
    end

    # linked forms + non linked forms
    def consolidated_forms
      render_view(consolidated_form_blueprint, @consolidated_forms, 200, consolidated_forms_options)
    end

    def link_or_unlink(attributes)
      attributes.merge!(field_id: @item.id, workspace_id: params[:workspace_id], link_unlink_field_service: link_unlink_field_service)
      SidekiqWorker.enqueue(ReferenceForm::FieldLinkUnlinkWorker, attributes)
      head :accepted
    end

    private

    # Override in module controller to add extra index meta (e.g. validation counts).
    def index_meta(filtered_fields, fields)
      { count: filtered_fields.size }
    end

    def render_state_change_response(response)
      (render '/response', status: :internal_server_error) and return if (response.is_a?(Hash) && response[:error].present?) || response.errors.any?
      render_view(blueprint, response, :ok, construct_options)
    end

    def render_update_success_response(response)
      response_code = response.background_operation ? :accepted : :ok
      render_view(blueprint, response.field, response_code, construct_options)
    end

    def bulk_actions_response(response)
      if response.is_a?(Hash) && response[:error].present? && response[:failed_ids].present?
        total_count = params[cname][:ids].size
        @response_data = {
            success: 'partial',
            total_count: total_count,
            success_count: total_count - response[:failed_ids].size,
            failed_count: response[:failed_ids].size
        }
        render_data(@response_data, status: :multi_status)
      else
        head :no_content
      end
    end

    # Override in module controller
    def fetch_linked_forms

    end

    # Override in module controller. Add feature checks if required.
    def requires_feature
    end

    # Override in module controller. Restrict workspace access if required.
    def validate_workspace_visibility
    end

    # Override in module controller. Load @form here.
    def load_form
    end

    def load_object
      @item = @form.find_field_by(:id, params[:id])
      log_and_render_404 if @item.blank? || @item.deleted
    end

    def verify_field_state
      render_field_error(:label, ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_field].to_s, :invalid_field) if @item.archived?
    end

    def verify_update_in_progress
      render_field_error(:label, ErrorConstants::ERROR_MESSAGES[:update_in_progress].to_s, :invalid_field) if @item.update_in_progress?
    end

    def verify_archived_state
      render_field_error(:label, ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_unarchived_field].to_s, :invalid_field) if !@item.archived?
      render_field_error(@item.label, I18n.t('catalog.category.item.rte_field_unarchive_blocked'), :feature_not_supported) if rte_field_unarchive_blocked?(@item)
    end

    def scoper
      @form.active_fields
    end

    def fields_scoper
      @form.fields.select { |f| f.deleted == false }
    end

    def permit_params
      params[cname] = params[cname].permit(*accessible_permit_keys(params[:action].to_sym))
    end

    def accessible_permit_keys(action)
      params_name = (action == :update) ? 'ReferenceForm::FieldConstants::PERMITTED_PARAMS_UPDATE' : 'ReferenceForm::FieldConstants::PERMITTED_PARAMS'
      !Current.private_api? && params_name = "#{params_name}_PUBLIC"
      params_name.constantize
    end

    # Optional. Override in module controller.
    def validate_field_limit
    end

    def validate_custom_validation_limit
    end

    def sanitize_create_params
      return if params[cname][:link].blank?
      params[cname][:workspace_id] = params[:workspace_id]
      params[cname][:link_unlink_field_service] = link_unlink_field_service
    end

    def sanitize_update_params
      params[cname][:workspace_id] = params[:workspace_id]
      params[cname][:reference_fields_service] = field_bg_update_service
      params[cname][:id] = params[:id]
    end

    # Override in module controller.
    def link_unlink_field_service
    end

    # Override in module controller.
    def field_bg_update_service
    end

    def blueprint
      ReferenceForm::FieldBlueprint
    end

    def construct_options
      { view: view_name, root: root_name, form: @form }
    end

    def view_name
      (params[:action] == 'index') ? :api_index : :api_show
    end

    # Override in module controller.
    def root_name
    end

    def handle_errors(response)
      if duplicate_field_name?(response)
        render_field_error(:label, ErrorConstants::ERROR_MESSAGES[:duplicate_field_name].to_s, :duplicate_name)
      elsif duplicate_field_label?(response)
        render_field_error(:label, ErrorConstants::ERROR_MESSAGES[:duplicate_field_label].to_s, :duplicate_label)
      else
        render_custom_errors(response.field, response.error_options_present)
      end
    end

    def duplicate_field_name?(response)
      response.field.errors.any? do |error|
        error.type == :duplicate_field_name
      end
    end

    def duplicate_field_label?(response)
      response.field.errors.any? do |error|
        error.type == :duplicate_field_label
      end
    end

    def render_field_error(field, message, code)
      @response_data = build_field_error_response(field, message, code)
      render '/response', status: :bad_request
    end

    def build_field_error_response(field, message, code)
      response_data = { description: 'Validation failed' }
      field_error = { message: message, code: code }
      field_error[:field] = field if field.present?
      response_data[:errors] = [field_error]
      response_data
    end

    def validate_link_params
      params[cname] = params[cname].permit(*link_permit_keys)
      link_validation = ReferenceForm::LinkValidation.new(params[cname])
      render_custom_errors(link_validation, true) unless link_validation.valid?
    end

    def link_permit_keys
      ReferenceForm::FieldConstants::LINK_PARAMS
    end

    def admin_module
      true
    end

    def validate_filter_params
      params[cname] = params.permit(*permitted_index_params, *ApiConstants::DEFAULT_INDEX_FIELDS)
      filter_validation = ReferenceForm::FieldsFilterValidation.new(params[cname])
      render_errors(filter_validation.errors, filter_validation.error_options) and return unless filter_validation.valid?(action)
    end

    def permitted_index_params
      ReferenceForm::FieldConstants::PRIVATE_API_INDEX_PARAMS
    end

    # Override and define destroy service in module controller
    def destroy_service
    end

    def destroy_fields(params)
      params[:reference_fields_service] = destroy_service
      response = ReferenceForm::ServiceObjects::DestroyReferenceFormFields.new(fields_scoper, @form, params).call
      if response.is_a?(Hash) && response[:error].present?
        @response_data = response
        render '/response', status: response[:status] || 500
      else
        head :no_content
      end
    end

    def permit_bulk_actions_params
      permitted_bulk_actions_params = [ReferenceForm::FieldConstants::BULK_ACTION_PARAMS, ApiConstants::DEFAULT_PARAMS].flatten
      params[cname] = params[cname].permit(permitted_bulk_actions_params)
    end

    def bulk_actions_params_validation
      bulk_actions_params_validations = ReferenceForm::BulkActionsParamsValidator.new(params)
      render_errors(bulk_actions_params_validations.errors, bulk_actions_params_validations.error_options) and return unless bulk_actions_params_validations.valid?(action)
    end

    def permit_linked_forms_params
      params[cname] = params.permit(WorkspaceStrategies::Helpers::ServiceCatalog.fetch(:permitted_linked_forms), ApiConstants::DEFAULT_PARAMS)
    end

    def permit_consolidated_forms_params
      params[cname] = params.permit(WorkspaceStrategies::Helpers::ServiceCatalog.fetch(:permitted_consolidated_forms), ApiConstants::DEFAULT_PARAMS)
    end

    def validate_consolidated_forms_params
      filter = ReferenceForm::ConsolidatedFormsValidation.new(params[cname], nil, true)
      render_errors(filter.errors, filter.error_options) unless filter.valid?
    end
  end
end
