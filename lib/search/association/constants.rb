# frozen_string_literal: true
module Search
  module Association
    module Constants
      include Itil::Search::Constants
      include Ticket::Search::Constants
      include Change::Search::Constants
      include Release::Search::Constants

      COMMON_MODULES = [
        { class_name: 'User', write_name: 'USER' },
        { class_name: 'Cmdb::ConfigItem', write_name: 'ASSET' },
        { class_name: 'Itil::Department', write_name: 'DEPARTMENT' },
        { class_name: 'Group', write_name: 'GROUP' },
        { class_name: 'Cmdb::Location', write_name: 'LOCATION' },
        { class_name: 'Workspace', write_name: 'WORKSPACE' }
      ].deep_freeze

      MESSAGE_KEYS = %i(use_index split_class object_id_column split_joins)

      MODULE_MAPPINGS = (COMMON_MODULES + TICKET_MODULES + ITIL_MODULES + CHANGE_MODULES).each_with_object({}) do |k, res|
        res[k[:class_name]] = k[:write_name]
      end.deep_freeze

      USER_WRITE = TICKET_USER_WRITE + CHANGE_USER_WRITE + RELEASE_USER_WRITE

      LOCATION_WRITE = TICKET_LOCATION_WRITE + CHANGE_LOCATION_WRITE

      DEPARTMENT_WRITE = TICKET_DEPARTMENT_WRITE + CHANGE_DEPARTMENT_WRITE + RELEASE_DEPARTMENT_WRITE

      GROUP_WRITE = TICKET_GROUP_WRITE + CHANGE_GROUP_WRITE + RELEASE_GROUP_WRITE

      ASSET_WRITE = TICKET_ASSET_WRITE + CHANGE_ASSET_WRITE + RELEASE_ASSET_WRITE

      WORKSPACE_WRITE = TICKET_WORKSPACE_WRITE + CHANGE_WORKSPACE_WRITE + RELEASE_WORKSPACE_WRITE

      # UPDATE_BY_QUERY_MODULES = %w(User Itil::Department)

      # USER_FRESHQUERIES = {
      #   tickets: "requester_id: %{id}"
      # }

      # DEPARTMENT_FRESHQUERIES = {
      #   tickets: "department_id: %{id}"
      # }

      # USER_UPDATE_PAYLOADS = {
      #   name: { requester_name: :name },
      #   location_id: { requester_location_id: :location_id, requester_location_name: :location_name },
      #   vip_user: { requester_vip: :vip_user }
      # }

      # DEPARTMENT_UPDATE_PAYLOADS = {
      #   name: { department_name: :name }
      # }
    end
  end
end
