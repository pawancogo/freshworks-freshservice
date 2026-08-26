module FsRabbitMq::Subscribers::Itil::CatalogCategories::Reports
   
  PROPERTIES_TO_CONSIDER = [:account_id, :id, :name, :visibility, :created_at, :updated_at]

  include FsRabbitMq::Subscribers::Itil::ReportsSubscriberProperties

  def valid_changes
    @valid_changes = (@model_changes || {}).symbolize_keys.select{|k,v| PROPERTIES_TO_CONSIDER.include?(k)}
  end
end