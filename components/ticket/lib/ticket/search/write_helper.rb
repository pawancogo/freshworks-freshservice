# frozen_string_literal: true
module Ticket
  module Search
    module WriteHelper
      class << self
        include ::Search::Association::HelperMethods

        def user_write_conditions(id, model_changes)
          {
            requester: "helpdesk_tickets.requester_id = #{id}",
            created_by_user: user_name_modified?(model_changes) ? "helpdesk_schema_less_tickets.long_tc06 = #{id} AND helpdesk_tickets.requester_id != #{id}" : nil,
            ticket_user_lookup: user_name_modified?(model_changes) ? fetch_ticket_lookup_conditions(:user, id) : nil
          }
        end

        def location_write_conditions(id)
          { ticket_location_lookup: fetch_ticket_lookup_conditions(:location, id) }
        end

        def workspace_write_conditions(id)
          { workspace: "helpdesk_tickets.workspace_id = #{id}" }
        end

        def department_write_conditions(id)
          {
            department: "helpdesk_tickets.department_id_value = #{id}",
            ticket_department_lookup: fetch_ticket_lookup_conditions(:department, id)
          }
        end

        def group_write_conditions(id)
          { group: "helpdesk_tickets.group_id = #{id}" }
        end

        def asset_write_conditions(id, model_changes)
          {
            asset: "(cmdb_requests.item_id = #{id} AND cmdb_requests.item_type = 1)",
            service_impact: "(cmdb_requests.item_id = #{id} AND cmdb_requests.item_type = 3)",
            ticket_asset_lookup: model_changes&.key?(:name) ? fetch_ticket_lookup_conditions(:asset, id) : nil
          }
        end

        def asset_write_joins
          "INNER JOIN cmdb_requests ON cmdb_requests.account_id = #{Account.current.id} AND cmdb_requests.requestable_id = helpdesk_tickets.id AND cmdb_requests.requestable_type = 'Helpdesk::Ticket'"
        end

        def fetch_ticket_lookup_conditions(lookup_type, id, bo_id = nil)
          conditions = fetch_ticket_lookup_fields(lookup_type, bo_id).map do |_k, v|
            (v.workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? "(helpdesk_ticket_additional_data.#{v.prefered_col_name} = #{id})" : "(helpdesk_ticket_additional_data.#{v.prefered_col_name} = #{id} AND helpdesk_tickets.workspace_id = #{v.workspace_id})"
          end
          conditions.join(' OR ')
        end

        private

        def fetch_ticket_lookup_fields(lookup_type, bo_id = nil)
          return ticket_bo_lookup_fields(bo_id) if lookup_type.eql?(:business_object) && bo_id.present?
          datasources = fetch_datasources(lookup_type)
          Account.current.memoized_ticket_lookup_fields.select do |_k, v|
            datasources.include?(v.data_source_label)
          end
        end

        def ticket_bo_lookup_fields(bo_id)
          Account.current.memoized_ticket_lookup_fields.select do |_k, v|
            v.data_source_label.eql?("bo_#{bo_id}")
          end
        end
      end
    end
  end
end
