# frozen_string_literal: true
module Asset
  module Services
    class ListPageFieldData < AssetFieldData
      include Cmdb::CmdbHelper

      attr_accessor :source

      ASSET_LIST_PAGE = {
        name: { position: 1, selected: true },
        ci_type_id: { position: 2, selected: true },
        location_id: { position: 3, selected: true },
        user_id: { data_table_method_name: 'used_by_info', method_name: 'used_by', position: 4, selected: true },
        department_id: { data_table_method_name: 'department_info', position: 5, selected: true },
        agent_id: { data_table_method_name: 'managed_by_info', method_name: 'agent_name', position: 6, selected: true },
        impact: { position: 7, selected: false },
        asset_tag: { position: 8, selected: false },
        group_id: { data_table_method_name: 'group_info', position: 9, selected: false },
        end_of_life: { position: 10, selected: false },
        author_type: { data_table_method_name: 'created_by_source', method_name: 'author_type', position: 11, selected: false },
        author_id: { data_table_method_name: 'created_user_info', method_name: 'created_user_name', position: 12, selected: false },
        last_updated_source: { data_table_method_name: 'last_updated_by_source', method_name: 'last_updated_source', position: 13, selected: false },
        last_updated_source_id: { data_table_method_name: 'last_updated_user_info', method_name: 'last_updated_user_name', position: 14, selected: false },
        created_at: { position: 15, selected: false },
        updated_at: { position: 16, selected: false },
        is_discovery_enabled: { position: 17, selected: false },
        sources: { position: 18, selected: false, data_table_method_name: 'source_labels', method_name: 'sources' },
        workspace_id: { data_table_method_name: 'workspace_info', method_name: 'workspace_id', position: 19, selected: false }
      }.freeze

      def initialize(args = {})
        super
        self.source = args[:source]
      end

      def call
        super
        safe_send("add_#{source}_field_data")
        field
      end

      private

      def add_data_table_field_data
        return if ASSET_LIST_PAGE[field['field_name'].to_sym].nil?
        ASSET_LIST_PAGE[field['field_name'].to_sym].each { |key, value| field['field_options'][key.to_s] = value }
      end

      def add_filter_field_data
        field['field_options'] ||= {}
        field['field_options']['operator'] = get_op_list(field['field_options']['domtype'])
      end

      def add_association_field_data
        return unless ASSET_LIST_PAGE[field['field_name'].to_sym]&.key?(:method_name)
        field['field_options']['method_name'] = ASSET_LIST_PAGE[field['field_name'].to_sym][:method_name]
        field['field_options']['data_table_method_name'] = ASSET_LIST_PAGE[field['field_name'].to_sym][:data_table_method_name] if %w(author_type last_updated_source).include?(field['field_name'])
      end
    end
  end
end
