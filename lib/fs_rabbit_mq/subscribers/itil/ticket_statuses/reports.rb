module FsRabbitMq::Subscribers::Itil::TicketStatuses::Reports

  include FsRabbitMq::Subscribers::Itil::ReportsSubscriberProperties

  PROPERTIES_TO_CONSIDER = [:account_id, :id, :status_id, :name, :deleted, :ticket_field_id, :custom_field_id, :position, :created_at, :updated_at]
   
  def valid_changes
    @valid_changes = (@model_changes || {}).symbolize_keys.select{|k,v| PROPERTIES_TO_CONSIDER.include?(k)}
  end

end