module RabbitMq::Subscribers::Tickets::Reports
  
  include RabbitMq::Constants

  PROPERTIES_TO_CONSIDER = [ :requester_id, :responder_id, :group_id, 
                             :priority, :ticket_type, :source,
                             :status, :owner_id,
                             :sla_policy_id, :isescalated, :fr_escalated,
                             :spam, :deleted, :parent_ticket
                           ]
                           
  # @FS - changed
  # directly using the column names - to avoid initializer race conditions
    # - since Helpdesk::SchemaLessTicket has an initializer
  # [Helpdesk::SchemaLessTicket.survey_rating_column, Helpdesk::SchemaLessTicket.department_id].each do |prop|
  [:int_tc01, :text_tc02, :urgency, :impact, :due_by, :category, :sub_category, :item_category, :department_id_value].each do |prop|
    PROPERTIES_TO_CONSIDER << prop
  end

  def mq_reports_ticket_properties(action)
    to_rmq_json(report_keys, action)
  end

  def mq_reports_subscriber_properties(action)
    return {} if destroy_action?(action) 
    # Calling the method separately because if exception occures in BusinessCalendar.execute
    # then subscriber properties is returning null without the model changes
    action_in_bhrs_flag = action_in_bhrs?
    { 
      :model_changes => @model_changes ? valid_changes : {} ,
      :action_in_bhrs => action_in_bhrs_flag
    }
  end

  def mq_reports_valid(action, model) 
    # @FS - changed - removing archive condition
    # valid = (valid_model?(model) && !archive && (create_action?(action) || non_archive_destroy?(action) || valid_changes.any?))
    valid = (valid_model?(model) && (create_action?(action) || non_archive_destroy?(action) || valid_changes.any?))
    valid
  end

  def mq_factory_reports_valid(action)
    true # #FR_TODO: To check and publish valid model changes (as per warehouse schema)
  end

  private
  
  # For archive tickets, we do ticket destroy. But before destroying, it will send a
  # manual push to rabbitmq. So ignoring it, when destroy callback is triggered with archive set to true
  def non_archive_destroy?(action)
    # @FS - changed - removing archive condition
    # destroy_action?(action) && !archive
    destroy_action?(action)
  end

  def report_keys
    # @FS - changed
    REPORTS_TICKET_KEYS + FS_REPORTS_TICKET_KEYS + [{"custom_fields" => non_text_ff_aliases}]
  end
  
  def valid_changes
    @model_changes.select{|k,v| PROPERTIES_TO_CONSIDER.include?(k) ||  non_text_ff_fields.include?(k.to_s) }
  end

  def valid_model?(model)
    ["ticket"].include?(model)
  end

  
  def action_in_bhrs?
    BusinessCalendar.execute(group, self) do
      action_occured_in_bhrs?(Time.zone.now, group, self)
    end
  end

end