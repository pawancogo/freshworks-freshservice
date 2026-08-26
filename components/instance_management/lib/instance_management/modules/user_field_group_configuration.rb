# frozen_string_literal: true

module InstanceManagement
  module Modules
    class UserFieldGroupConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Account.current.user_field_groups
      end

      def export(model)
        UserFieldGroupBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(field_group, api_name, model_hash, import_options = {})
        field_group ||= scoper.new(api_name: api_name)
        [:view, :edit].each do |operation|
          access_role_ids = []
          access_roles_api_names = model_hash.delete(:"#{operation}_access_roles_api_names")
          access_roles_api_names.each do |role_api_name|
            access_role_ids << resolve(:RoleConfiguration , role_api_name)
          end
          model_hash[:"#{operation}_access_role_ids"] = access_role_ids
        end
        field_group.assign_attributes(model_hash)
        field_group.save!
        import_result(:completed , field_group)
      end

      private

      def construct_hyperlink(model)
        "/admin/user_fields"
      end
      alias_method :fallback_url, :construct_hyperlink
    end
  end
end
