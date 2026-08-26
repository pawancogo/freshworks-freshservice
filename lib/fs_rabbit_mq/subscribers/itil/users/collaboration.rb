module FsRabbitMq::Subscribers::Itil::Users::Collaboration  
  include FsRabbitMq::Constants
  
  def mq_collaboration_subscriber_properties(action)
    {}
  end

  def mq_collaboration_user_properties(action)
    to_rmq_json(action)
  end

  def mq_collaboration_valid(action)
      update_action?(action) && valid_collab_agent?
  end

  private  
  def valid_collab_agent?
    self.agent? || @all_changes.has_key?(:helpdesk_agent)
  end

  def update_action?(action)
    action == "update"
  end

end
