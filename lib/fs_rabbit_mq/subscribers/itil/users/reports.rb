module FsRabbitMq::Subscribers::Itil::Users::Reports

  include FsRabbitMq::Subscribers::Itil::ReportsSubscriberProperties

  PROPERTIES_TO_CONSIDER = [:account_id, :id, :name, :address, :mobile, :phone, :job_title, :time_zone,
                            :language, :location_id, :last_login_at,
                            :created_at, :deleted, :updated_at, :helpdesk_agent, :reporting_manager_id]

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