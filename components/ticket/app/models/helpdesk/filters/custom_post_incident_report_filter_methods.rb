# frozen_string_literal: true
module Helpdesk
  module Filters
    module CustomPostIncidentReportFilterMethods
      include ::Ticket::PostIncidentReport::FilterConstants
      include ::Ticket::PostIncidentReport::TableViewConstants

      def get_module_name
        :post_incident_report
      end

      def handle_special_values(condition, params)
        fld_name = fetch_condition_type(condition)
        values = condition.container.value.split(',')
        return unless fld_name && (values.include?('0') || fld_name.eql?(:workspace_id) || fld_name.eql?(:asset_display_id))
        @condition = condition
        condition.container.values[0] = handle_default_field_values(fld_name, values).join(',')
      end

      def fetch_condition_type(condition)
        case condition.key.to_s
        when 'updated_by'
          :user
        when 'workspace_id'
          :workspace_id
        when 'cmdb_requests.item_id'
          :asset_display_id
        end
      end

      def handle_default_field_values(fld_name, fld_value)
        values = case fld_name
        when :user
          [User.current.id] + fld_value
        when :workspace_id
          handle_workspace_condition(fld_value)
        when :asset_display_id
          asset_id_by(fld_value)
        else
          []
        end

        values.delete('0')
        values.presence || ['-2']
      end

      def asset_id_by(display_id)
        Cmdb::ConfigItem.where(display_id: display_id).ids
      end

      def handle_workspace_condition(values)
        return values unless values.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s)
        User.current.user_workspaces_exclude_global(:manage_tickets).map(&:display_id) # todo: Naren - handle draft ws
      end
    end
  end
end
