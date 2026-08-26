# frozen_string_literal: true

module Asset
  class ServiceValidation < Asset::AssetValidation

    validates :workspace_id, required: true, presence: true, if: -> { @action == 'create' && Account.current.multi_workspace_mode? }
    validates :workspace_id, data_type: { rules: Integer, allow_nil: false }, if: -> { Account.current.multi_workspace_mode? }
    def validation_module
      :service
    end

    def validation_params
      @service
    end

    def validate_required_default_fields
      return if skip_for_create_potential_service
      super
    end

    def set_custom_field_types_validations
      return if skip_for_create_potential_service
      super
    end

    private

    def skip_for_create_potential_service
      validation_params[:from_potential_services].to_s.to_bool && @action == 'create'
    end
  end
end
