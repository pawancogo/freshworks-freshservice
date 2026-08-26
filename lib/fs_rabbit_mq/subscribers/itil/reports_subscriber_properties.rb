module FsRabbitMq::Subscribers::Itil::ReportsSubscriberProperties

  include FsRabbitMq::Constants

  def mq_reports_valid(action)
    (create_action?(action) || destroy_action?(action) || valid_changes.any?)
  end

  def mq_factory_reports_valid(action)
    create_action?(action) || destroy_action?(action) || valid_changes.any?
  end

  def mq_reports_subscriber_properties(action)
    { :model_changes => valid_changes } unless destroy_action?(action)
  end

  def create_action?(action)
    action == "create"
  end

  def destroy_action?(action)
    action == "destroy"
  end

  def valid_changes
    @model_changes
  end

end