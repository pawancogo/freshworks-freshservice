# frozen_string_literal: true
module Release
  module Search
    module WriteHelper
      class << self
        include ::Search::Association::HelperMethods

        def user_write_conditions(id, model_changes)
          {
            requester: user_name_modified?(model_changes) ? "itil_releases.requester_id = #{id}" : nil
          }
        end

        def department_write_conditions(id)
          {
            department: "itil_releases.department_id = #{id}"
          }
        end

        def group_write_conditions(id)
          { group: "itil_releases.group_id = #{id}" }
        end

        def asset_write_conditions(id, model_changes)
          {
            asset: "(cmdb_requests.item_id = #{id} AND cmdb_requests.item_type = #{Cmdb::Request::ITEM_TYPE[:cmdb_config_item]})"
          }
        end

        def asset_write_joins
          "INNER JOIN cmdb_requests ON cmdb_requests.account_id = #{Account.current.id} AND cmdb_requests.requestable_id = itil_releases.id AND cmdb_requests.requestable_type = 'Itil::Release'"
        end

        def workspace_write_conditions(id)
          { workspace: "itil_releases.workspace_id = #{id}" }
        end
      end
    end
  end
end
