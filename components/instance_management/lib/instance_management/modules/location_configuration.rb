# frozen_string_literal: true

module InstanceManagement
  module Modules
    class LocationConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Cmdb::Location.all.includes(:address)
      end

      def export(model)
        Cmdb::LocationBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(location, api_name, model_hash, import_options = {})
        location ||= Cmdb::Location.new(api_name: api_name)
        parent_location = model_hash.delete(:parent_location)
        model_hash[:parent_id] = resolve(:LocationConfiguration, parent_location, save_partially_completed: true) if parent_location
        model_hash[:address_attributes] = model_hash.delete(:address) if model_hash[:address]
        location.assign_attributes(model_hash)
        location.skip_ancestry_check = true
        location.save!
        import_result(:completed, location)
      end

      private

      def construct_hyperlink(model)
        "/cmdb/locations/#{model.id}/edit"
      end

      def fallback_url(_workspace_id)
        '/cmdb/locations'
      end
    end
  end
end
