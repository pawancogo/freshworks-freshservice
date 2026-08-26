module FsRabbitMq::Subscribers::Itil::UserEmails::Reports
  
  include FsRabbitMq::Subscribers::Itil::ReportsSubscriberProperties
  
  PROPERTIES_TO_CONSIDER = [:account_id, :id, :user_id,:email,:created_at, :updated_at]
  
  include FsRabbitMq::Subscribers::Itil::ReportsSubscriberProperties
  
  def mq_reports_user_properties(action)
    {
     :id         => id,
     :account_id => account_id,
     :created_at => created_at
    }
  end
  
  def mq_reports_msg_for_delete model_name=nil
    {
      user_id: id,
      account_id: account_id,
      object: 'user'
    }
  end

  def valid_changes
    @valid_changes = (@model_changes || {}).symbolize_keys.select{|k,v| PROPERTIES_TO_CONSIDER.include?(k)}
  end

end