module FsRabbitMq::Subscribers::Itil::Contracts::Reports
  include FsRabbitMq::Constants

  PROPERTIES_TO_CONSIDER = [ :product_id, :vendor_id, :approver_id, :notify_expiry, :notify_before,
                             :notify_to, :updated_at, :contract_type, :cost, :license_count,
                             :license_type, :status, :start_date, :end_date, :deleted ]


  def mq_reports_contract_properties(action)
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
