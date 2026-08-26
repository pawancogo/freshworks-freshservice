# frozen_string_literal: true
module ApiChangeManagementHelper
  def construct_matching_lifecycle_sql(criteria)
    active_status = StateMachine::StateFlow::STATES[:active]
    value_arr = []
    query = "select * from state_flows where account_id = #{current_account.id} and status = #{active_status} "
    criteria.each do |key, value|
      query += " and JSON_EXTRACT(`condition_data`, '$[0].name') = ?"
      query += " and JSON_UNQUOTE(JSON_EXTRACT(`condition_data`, '$[0].value')) = ?"
      value_arr << key << value
    end
    query += " and workspace_id = #{Workspace.current.display_id} order by id limit 1"
    query = query, value_arr
    query.flatten!
  end
  # query based on workspace and type status for transactional data
  def matching_ws_lifecycle_query(ws_id, change_type, status = StateMachine::StateFlow::STATES[:active])
    "select * from state_flows where account_id = #{Account.current.id} AND status = #{status} AND JSON_EXTRACT(`condition_data`, '$[0].name') = 'change_type' AND JSON_EXTRACT(`condition_data`, '$[0].value') = #{change_type} AND workspace_id = #{ws_id} order by id limit 1"
  end

  # Added for instance management handling republish cases.
  def create_im_stateflow(stateflow, parent_stateflow)
    ActiveRecord::Base.transaction do
      if republish?(stateflow, parent_stateflow)
        parent_stateflow.archive!
        stateflow.parent_id = parent_stateflow.id
      elsif parent_stateflow.present? && parent_stateflow.status.eql?(StateMachine::StateFlow::STATES[:draft])
        parent_stateflow.destroy
      end
      stateflow.save!
    end
  end

  def republish?(stateflow, parent_stateflow)
    !stateflow.status.eql?(StateMachine::StateFlow::STATES[:draft]) && parent_stateflow.id.present?
  end
end
