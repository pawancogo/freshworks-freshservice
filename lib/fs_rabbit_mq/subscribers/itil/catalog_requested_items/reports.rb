module FsRabbitMq::Subscribers::Itil::CatalogRequestedItems::Reports
  
  PROPERTIES_TO_CONSIDER = [:account_id, :id, :item_id, :service_request_id, :is_parent, :stage, :quantity, 
                            :created_at, :updated_at]

  include FsRabbitMq::Subscribers::Itil::ReportsSubscriberProperties

  def valid_changes
    @valid_changes = (@model_changes || {}).symbolize_keys.select{|k,v| PROPERTIES_TO_CONSIDER.include?(k)}
  end
end