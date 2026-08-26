module FsRabbitMq::Subscribers::Itil::Agents::Reports

  PROPERTIES_TO_CONSIDER = [:account_id, :id, :user_id, :agent_scopes, :created_at, :updated_at]
    include FsRabbitMq::Subscribers::Itil::ReportsSubscriberProperties

   def mq_reports_agent_properties(action)
    {
     :id         => id,
     :account_id => account_id,
     :user_id   => user_id,
     :created_at => created_at
    }
  end

  def mq_reports_msg_for_delete model_name=nil
    {
      agent_id: id,
      user_id: user_id,
      account_id: account_id,
      object: 'agent'
    }
  end

  def valid_changes
    @valid_changes = (@model_changes || {}).symbolize_keys.select{|k,v| PROPERTIES_TO_CONSIDER.include?(k)}
  end
end