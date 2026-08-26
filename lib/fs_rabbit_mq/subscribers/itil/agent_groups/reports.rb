module FsRabbitMq::Subscribers::Itil::AgentGroups::Reports

  PROPERTIES_TO_CONSIDER = [:account_id, :id, :user_id, :group_id, :created_at, :updated_at] 
  
  include FsRabbitMq::Subscribers::Itil::ReportsSubscriberProperties
  
  def valid_changes
    @valid_changes = (@model_changes || {}).symbolize_keys.select{|k,v| PROPERTIES_TO_CONSIDER.include?(k)}
  end

end