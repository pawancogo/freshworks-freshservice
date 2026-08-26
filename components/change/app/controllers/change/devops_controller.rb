# frozen_string_literal: true
module Change
  class DevopsController < Change::ApplicationController
    include DevopsPlatform::Constants

    skip_before_action :load_object
    before_action :load_parent_object
    before_action :validate_params, only: [:associate, :disassociate]
    before_action :validate_filter_params, only: [:index, :associated_urls]
    before_action :encapsulate_parent_in_params, only: [:disassociate]

    def index
      render_data(call_devops_service)
    end

    def associate
      render_data(call_devops_service)
    end

    def disassociate
      render_data(call_devops_service)
    end

    def associated_urls
      render_data(call_devops_service)
    end

    private

    def validate_params
      entity_validation = get_entity_validation
      render_custom_errors(entity_validation, entity_validation.error_options) unless entity_validation.valid?
    end

    def get_entity_validation
      (action_name == ALLOWED_ACTIONS[0]) ? DevopsPlatform::AssociateEntityValidation.new(params) : DevopsPlatform::DisassociateEntityValidation.new(params)
    end

    def call_devops_service
      DevopsPlatform::DevopsService.new(action_name.to_sym, @parent.id, params).call
    end

    def encapsulate_parent_in_params
      params[:entity] = @parent
    end

    def accessible_permit_keys
      return ACCESSIBLE_FIELDS_DISASSOCIATE if action_name == ALLOWED_ACTIONS[1]
      ACCESSIBLE_FIELDS + additional_accessible_fields
    end

    def additional_accessible_fields
      additional_fields = []
      additional_fields << ((params[:entity_type].to_s == PIPELINE_RUN) ? "#{params[:entity_type]}_url" : "#{params[:entity_type]}_urls") # no need to check for nil since it is rails default param and will always be present.
      additional_fields
    end

    def validate_filter_params
      params.permit(*INDEX_FIELDS)
      validate = DevopsPlatform::ListAssociatedEntityValidation.new(params)
      render_custom_errors(validate, validate.error_options) unless validate.valid?
    end

    def feature_name
      [:itil_modules, :devops_platform]
    end

    def allowed_permit_action?
      ALLOWED_ACTIONS.include?(action.to_s)
    end

    def load_parent_object
      @parent = current_account.itil_changes.find_by(display_id: params[:id])
      return log_and_render_404 unless @parent
      return render_request_error(:cannot_perform_action_on_deleted_change, 403) if allowed_permit_action? && @parent.deleted?
      @parent
    end
  end
end
