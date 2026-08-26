# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Lookup
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[location_link_generator requester_group_link_generator search_template search_finder type_link_generator physicalsubtype_link_generator handle_custom_field_conditions].freeze
      end

      def itsm_location_link_generator(_module_name)
        '/cmdb/locations/hierarchy'
      end

      def msp_location_link_generator(module_name)
        module_name.eql?('service_catalog') ? '/search/autocomplete/locations?q=' : '/cmdb/locations/hierarchy'
      end

      def itsm_requester_group_link_generator(_module_name)
        '/lookup/admin?datasource=requester_group'
      end

      def msp_requester_group_link_generator(module_name)
        module_name.eql?('service_catalog') ? '/api/_/requester_groups/autocomplete?q=' : '/lookup/admin?datasource=requester_group'
      end

      def itsm_type_link_generator(persona)
        case persona
        when :itam_assets
          '/api/_/itam/assettype/autocomplete/'
        when :itam_business_services
          '/api/_/itam/businessservicetype/autocomplete/'
        else
          '/lookup/admin?datasource=type'
        end
      end

      def itsm_physicalsubtype_link_generator(persona)
        '/api/_/itam/physicalsubtype/autocomplete/'
      end

      def msp_search_template(es_template, es_template_msp)
        es_template_msp || es_template
      end

      def itsm_search_template(es_template, _es_template_msp)
        es_template
      end

      def msp_search_finder(finder, finder_msp)
        finder_msp || finder
      end

      def itsm_search_finder(finder, _finder_msp)
        finder
      end

      def itsm_handle_custom_field_conditions(_field, _record) # NOSONAR
        # Workspace-scoped conditions are only applicable in MSP mode.
        # ITSM accounts share a single workspace, so no additional conditions need to be injected.
      end

      # Additional workspace condition need to be added dynamically for all lookup fields
      def msp_handle_custom_field_conditions(field, record)
        data_source_label = field.data_source_label
        return unless data_source_label.in?(LookupFields::Constants::MSP_LOCAL_DATA_SOURCES)

        lookup_condition = field.field_options['conditions'] || []
        # Requesters and agents are handled differently than other resources since it has many-to-may relationship. So the condition differs.
        condition_name = data_source_label.in?(LookupFields::Constants::LOOKUP_USER_DATA_SOURCES) ? 'belongs_to_workspace_ids' : 'workspace_id'
        # When we deal with all_users field, we assume that the incoming values can be a combination of both contact and agent.
        # Contacts are local and hence we use appropriate filter to target a specific client. For Agents, we have a common filter to target MSP client.
        workspace_id_value = data_source_label.eql?('all_users') ?
                               { 'name' => condition_name, 'operator' => 'in', 'value' => [record.workspace_id, Client::MSP_CLIENT_DISPLAY_ID] } :
                               { 'name' => condition_name, 'operator' => 'is', 'value' => record.workspace_id }
        lookup_condition << workspace_id_value
        field.field_options['conditions'] = lookup_condition
      end
    end
  end
end
