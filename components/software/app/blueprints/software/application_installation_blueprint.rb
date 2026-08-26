# frozen_string_literal: true
class Software::ApplicationInstallationBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :application_id, :config_item_id, :application_version, :installation_path, :source, :first_used, :last_used, :usage_percentage
    field :installed_date do |application_installation|
      application_installation.installed_date&.utc
    end
  end

  view :public_api_installations do
    include_view :api_common_details
    field :installation_machine_id do |application_installation|
      application_installation.config_item.display_id
    end
    field :user_id do |application_installation|
      application_installation.config_item.user_id
    end
    field :department_id do |application_installation|
      application_installation.config_item.department_id
    end
    field :installation_date do |application_installation|
      application_installation.installed_date&.strftime("%FT00:00:00Z")
    end
  end

  view :central_heavy_fields do
    field :application_version
    field :installed_date do |application_installation|
      application_installation.installed_date&.utc
    end
  end

  view :private_api_installations do
    include_view :api_common_details
    field :config_item_id, name: :asset_id
    fields :application_id
    field :installed_date do |application_installation|
      application_installation.installed_date&.utc&.to_date
    end
    association :config_item, blueprint: Asset::ConfigItemBlueprint, view: :private_installed_asset, name: :asset
    field :get_user, name: :user
    field :get_department, name: :department
  end

  view :api_common_details do
    fields :id, :created_at, :updated_at, :installation_path
    field :application_version, name: :version
  end

  view :central_associations do
    association :application_base, name: :application, blueprint: Software::ApplicationBlueprint, view: :polymorphic_associated_skeleton
    association :config_item, blueprint: Asset::ConfigItemBlueprint, view: :polymorphic_associated_skeleton
  end

  view :applications do
    include_view :api_common_details
    fields :application_id, :installed_date
    field :config_item_id, name: :asset_id
    association :application, blueprint: Software::ApplicationBlueprint, view: :installed_application, name: :app, if: -> (_obj, options) { options[:sideload_options]&.include?('app') }
  end
end
