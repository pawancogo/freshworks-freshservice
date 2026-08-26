# frozen_string_literal: true
class Software::ApplicationUserBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :application_id, :user_id, :contract_id, :source_id, :source_value, :allocated_date, :first_used, :last_used, :usage_percentage
    field :state do |application_user|
      application_user.staleness_state
    end
    field :user_department_id, name: :department_id
  end

  view :public_api_show do
		fields :id, :user_id
    field :user_name, if: ->(_field_name, _options) { _options[:private_api] }
    field :department_id, if: ->(_field_name, _options) { _options[:private_api] } do |application_user|
      application_user.user_department_id
    end
    field :department_name, if: ->(_field_name, _options) { _options[:private_api] } do |application_user|
      application_user.user_department_name
    end
		field :license_id do |application_user|
			application_user.license&.display_id if Account.current.features_included?(:contract) && application_user.license&.current_data&.active?
		end
		fields :allocated_date, :first_used, :last_used
		field :sources do |application_user|
			application_user.source_names
		end
    field :usage_percentage, name: :usage_data, if: ->(_field_name, _application_user, options) { options[:private_api] && Account.current.saas_management_enabled? }
    field :correlation_id, if: ->(_field_name, application_user, _options) { application_user[:correlation_id] && Account.current.saas_management_enabled? }
    field :state do |application_user|
      application_user.staleness_state
    end
    fields :created_at, :updated_at
    include_view :usage
	end

  view :central_heavy_fields do
    include_view :associated_skeleton
    field :department_name do |application_user|
        application_user.user_department_name
    end
    transform Software::ApplicationUserAdditionalDataTransformer
  end

  view :central_associations do
    association :user, blueprint: UserBlueprint, view: :association
    association :license, name: :contract, blueprint: Contract::LicenseBlueprint, view: :associated_skeleton
  end

  view :usage do
    field :additional_data do |application_user, options|
      if options[:private_api] && application_user.user_usage_columns_fixed?
        application_user.fixed_usage_columns_data
      else
        {
          usage: application_user.additional_data&.usage,
          last_sync_date: application_user.additional_data&.last_sync_date
        }
      end
    end
  end
end
