# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Location
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[permit_fields default_order_by default_order_type form_fields admin_module? filter_component_choices].freeze
      end

      def msp_permit_fields
        @msp_permit_fields ||= %w(name contact_name email phone workspace_id primary).freeze
      end

      def itsm_permit_fields
        @itsm_permit_fields ||= %w(name parent_id primary_contact_id contact_name email phone workspace_id).freeze
      end

      def itsm_form_fields
        Cmdb::LocationsImportConstant::LOCATION_IMPORT_FIELDS.map { |field| OpenStruct.new({ name: field[:name], label: I18n.t(field[:label]), required: field[:required] }) }
      end

      def msp_form_fields
        Cmdb::LocationsImportConstant::MSP_IMPORT_FIELDS.map { |field| OpenStruct.new({ name: field[:name], label: I18n.t(field[:label]), required: field[:required] }) }
      end

      def itsm_default_order_by
        Cmdb::LocationConstants::DEFAULT_ORDER_BY
      end

      def itsm_default_order_type
        Cmdb::LocationConstants::DEFAULT_ORDER_TYPE
      end

      def msp_default_order_by
        'updated_at'
      end

      def msp_default_order_type
        'desc'
      end

      def msp_admin_module?
        true
      end

      def itsm_admin_module?
        false
      end

      def itsm_filter_component_choices
        Account.current.cmdb_locations.pluck(:id, :name).to_h
      end

      def msp_filter_component_choices
        {}
      end
    end
  end
end
