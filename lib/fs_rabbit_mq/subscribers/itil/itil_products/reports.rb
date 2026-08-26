#  Not used as of now
module FsRabbitMq::Subscribers::Itil::ItilProducts::Reports
  include FsRabbitMq::Constants

  PROPERTIES_TO_CONSIDER = [:account_id, :name, :manufacturer, :status,
                            :acq_mode, :product_type_id, :depreciation_id,
                            :created_at, :category_id, :ci_type_id]

  def mq_reports_itil_product_properties(action)
    to_rmq_json action
  end

  def mq_reports_subscriber_properties(action)
    { :model_changes => valid_changes } unless destroy_action?(action)
  end

  def mq_reports_valid(action)
    create_action?(action) || destroy_action?(action) || valid_changes.values.any?{|i|i.any?}
  end

  private

  def create_action?(action)
    action == "create"
  end

  def destroy_action?(action)
    action == "destroy"
  end

  def valid_changes
    @valid_changes = @model_changes.select{|k,v| PROPERTIES_TO_CONSIDER.include?(k)}
  end
end
