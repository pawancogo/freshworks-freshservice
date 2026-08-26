# File not used in SLM Phase 1, Retaining for Phase 2
module FsRabbitMq::Subscribers::Itil::ContractItems::Reports
  include FsRabbitMq::Constants

  PROPERTIES_TO_CONSIDER = [ :item_id, :contract_id, :account_id, :deleted]


  def mq_reports_contract_item_properties(action)
    to_rmq_json action
  end

  def mq_reports_subscriber_properties(action)
    { :model_changes => valid_changes } unless destroy_action?(action)
  end

  def mq_reports_valid(action)
    create_action?(action) || destroy_action?(action) || valid_changes.any?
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
    #@valid_changes.merge(self.current_data.model_changes) if self.current_data.model_changes.values.any?

  end
end
