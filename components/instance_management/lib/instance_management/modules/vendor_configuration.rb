# frozen_string_literal: true

module InstanceManagement
  module Modules
    class VendorConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Account.current.itil_vendors.includes(:address)
      end

      def export(model)
        Cmdb::VendorBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(vendor, api_name, model_hash, import_options = {})
        vendor ||= scoper.new( api_name: api_name )
        vendor.skip_mandatory_field_check = true
        skip_missing_custom_fields(model_hash)
        resolve_dropdown_choices(model_hash)
        model_hash[:address_attributes] = model_hash.delete(:address)
        vendor.assign_attributes(model_hash)
        vendor.save!
        import_result(:completed, vendor)
      end

      def skip_missing_custom_fields(model_hash)
        model_hash[:custom_field].slice!(*Account.current.vendor_form.fields.map(&:name).map(&:to_sym))
      end

      private

      def resolve_dropdown_choices(model_hash)
        dropdown_field_names = Account.current.vendor_form.custom_dropdown_fields.map { |f| [f.name.to_sym, f.choices.map { |f| [f.internal_name, f.id] }.to_h] }.to_h
        model_hash[:custom_field] = model_hash[:custom_field].each_with_object({}) do |(field_name, value), hash|
          value = dropdown_field_names[field_name][value.to_s] if dropdown_field_names.key?(field_name)
          hash[field_name] = value
        end
      end

      def construct_hyperlink(model)
        "/itil/vendors/#{model.id}"
      end

      def fallback_url(_workspace_id)
        '/itil/vendors'
      end
    end
  end
end
