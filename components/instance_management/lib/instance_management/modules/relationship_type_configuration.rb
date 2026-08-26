# frozen_string_literal: true

module InstanceManagement
  module Modules
    class RelationshipTypeConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Account.current.relationship_types
      end

      def export(model)
        Cmdb::RelationshipTypeBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(relationship_type, api_name, model_hash, import_options = {})
        relationship_type ||= scoper.new(api_name: api_name)
        relationship_type.assign_attributes(model_hash)
        relationship_type.save!
        import_result(:completed, relationship_type)
      end

      private

      def construct_hyperlink(model)
        "/cmdb/relationship_types"
      end
      alias_method :fallback_url, :construct_hyperlink
    end
  end
end
