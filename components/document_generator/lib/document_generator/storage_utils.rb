# frozen_string_literal: true

module DocumentGenerator
  module StorageUtils
    include Marketplace::ApiActions

    def marketplace_installed_storage_apps
      storage_apps = get_storage_apps
      return [] if storage_apps.blank? || !storage_apps.is_a?(Array)
      storage_apps.select { |app| app[:installed_app_id].present? }
    end

    def find_installed_storage_app(app_id)
      marketplace_installed_storage_apps.detect { |app| app[:id] == app_id }
    end

    def storage_app_enabled?(app_id)
      return false if app_id.blank?
      app = find_installed_storage_app(app_id)
      return false if app.blank?
      app[:app_enabled] || false
    end
  end
end
