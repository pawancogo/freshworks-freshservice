# frozen_string_literal: true

module InstanceManagement
  module Modules
    class RoleConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Role.all
      end

      def export(model)
        RoleBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(role, api_name, model_hash, import_options = {})
        abilities = model_hash.delete(:privileges).map(&:to_sym)
        role ||= Role.new(api_name: api_name)
        model_hash[:privilege_list] = abilities
        model_hash[:modules_scope] = Role.get_scopes(abilities)
        role.assign_attributes(model_hash)
        role.save!
        import_result(:completed, role)
      end

      private

      def construct_hyperlink(model)
        "/a/admin/roles/#{model.id}/edit"
      end

      def fallback_url(_workspace_id)
        '/a/admin/roles'
      end
    end
  end
end
