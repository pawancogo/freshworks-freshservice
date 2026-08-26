module FsRabbitMq::Subscribers::Itil::CatalogItems::Reports
  
  PROPERTIES_TO_CONSIDER = [:account_id, :id, :name, :category_id, :package , :cost, :delivery_time, :quantity, :ci_type_id, 
  	                        :deleted, :created_at, :updated_at]

  include FsRabbitMq::Subscribers::Itil::ReportsSubscriberProperties

  def valid_changes
    @valid_changes = (@model_changes || {}).symbolize_keys.select{|k,v| PROPERTIES_TO_CONSIDER.include?(k)}
  end
end