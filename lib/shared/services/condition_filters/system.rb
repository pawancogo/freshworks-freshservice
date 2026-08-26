# frozen_string_literal: true
module Shared
  module Services
    module ConditionFilters
      class System < Shared::Services::ConditionFilters::Base
        def initialize(portal_public_interface: Portal::Services::PublicInterface)
          @portal_public_interface = portal_public_interface
          super()
        end

        def conditions_data
          load_conditions
          @module_data
        end

        private

        def module_name
          :system
        end

        def meta_fields_present?
          true
        end

        def meta_fields_detailed_info
          push_field_info_to_choices(system_field_hash)
        end

        def system_field_hash
          {
            name: 'portal',
            label: I18n.t('js_translations.business_rules.filter_component.portal'),
            field_type: 'custom_dropdown',
            dom_type:'dropdown_blank',
            ignore_action: 'portal',
            choices: @portal_public_interface.new.portals_name_by_id.stringify_keys
          }
        end
      end
    end
  end
end
