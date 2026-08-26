module RabbitMq::Subscribers::RequestedItems::Reports

  PROPERTIES_TO_CONSIDER  = [:service_request_id, :item_id, :is_parent, :stage, :quantity,:account_id,:deleted,:category_id]

  def mq_reports_subscriber_properties(action)
    return {} if destroy_action?(action)
    {
      :model_changes => (@model_changes || @extra_changes)? valid_changes : {},
    }
  end

  def mq_reports_requested_item_properties(action)
    to_rmq_json(action)
  end

  def mq_reports_valid(action,model_name)
    valid = valid_model?(model_name) && (create_action?(action) || destroy_action?(action) || valid_changes.any?)
    valid
  end

  private

  def valid_model?(model_name)
    ["requested_item"].include?(model_name)
  end

  def valid_changes
    (@model_changes || {}).merge(@extra_changes || {}).select {|k,v| PROPERTIES_TO_CONSIDER.include?(k) ||  non_text_custom_fields.include?(k.to_s)}
  end

   def mq_factory_reports_valid(action)
    true # #FR_TODO: To check and publish valid model changes (as per warehouse schema)
  end

end