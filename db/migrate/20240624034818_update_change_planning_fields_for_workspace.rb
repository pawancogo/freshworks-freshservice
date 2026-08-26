class UpdateChangePlanningFieldsForWorkspace < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each(joins: :subscription, conditions: ["subscriptions.state IN ('active', 'trial', 'free')"]) do |account|
        begin
          ActsAsTenant.current_tenant = account

          stateflows_grouped_by_workspace = account.stateflows.group_by(&:workspace_id)
          stateflows_grouped_by_workspace.each do |workspace_id, stateflows|
            Workspace.find_by(display_id: workspace_id).make_current
            current_ws_planning_fields = Workspace.current.change_planning_fields_from_cache.collect(&:name).to_set

            stateflows.each do |state_flow|
              state_flow.state_transitions.each do |st|
                criteria = st.entry_criteria
                if criteria
                  next unless criteria.is_a?(Array)
                  i = 0
                  while i < criteria.length
                    ct = criteria[i]
                    if ct["name"].present? &&
                      ct["name"].starts_with?("cfp_") &&
                      !current_ws_planning_fields.include?(ct["name"])
                      criteria[i] = criteria[-1]
                      criteria.pop
                    else
                      i += 1
                    end
                  end
                  st.save!
                end
              end
            end
          end
        ensure
          Account.reset_current_account
          ActsAsTenant.current_tenant = nil
          Workspace.reset_current
        end
      end
    end
  end
end
