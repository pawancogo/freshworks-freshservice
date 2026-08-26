module FsRabbitMq::Subscribers::Itil::Changes::Reports
  #@REV: to move action methods in common module
  include FsRabbitMq::Constants
  
  PROPERTIES_TO_CONSIDER = [ :owner_id, :responder_id, :group_id, 
                           :department_id, :priority, :source, :release_id,
                           :status, :impact, :risk, :change_type, :associated_problems_count, 
                           :associated_incidents_caused_due_to_count, :associated_incidents_initiating_count,
                           :associated_ci_count,:deleted, :approval_status, :requester_id,
                           :planned_start_date, :planned_end_date,:category, :sub_category, :item_category
                         ]
                      
  #@REV: certain methods are repeated in almost 9 modules. Can be made meta.                        
  def mq_reports_change_properties(action)
    to_rmq_json(report_keys)
  end
  
  def mq_reports_subscriber_properties(action)
    { :model_changes => valid_changes }
  end
  
  def mq_reports_valid(action)
    create_action?(action) || destroy_action?(action) || valid_changes.any?
  end

  def mq_reports_msg_for_delete model_name=nil
    {
      change_id: id,
      account_id: account_id,
      object: 'change'
    }
  end

  def mq_factory_reports_valid publish_action
    true
  end

  
  private
  
  def create_action?(action)
        action == "create"
  end
      
  def destroy_action?(action)
        action == "destroy"
  end

  def report_keys
    # dummy field list for now.
    non_text_ff_aliases=[] 
    #REPORTS_CHANGE_KEYS + [{"custom_fields" => non_text_ff_aliases}] + schema_less_ticket.reports_hash.keys.map(&:to_s)
    REPORTS_CHANGE_KEYS + [{"custom_fields" => non_text_ff_aliases}]
  end
  
  def valid_changes
    @valid_changes ||= begin
    non_text_fields = []
    text_field_types = %w(custom_text custom_paragraph custom_multi_select_dropdown) # added custom multi_select field in the ignore list.
    account.change_fields_from_cache.each do |field|
      non_text_fields << field.column_name if field.column_name.present? and !text_field_types.include? field.field_type
      if field.field_type == "nested_field"
        field.nested_fields.each do |nested_field|
          non_text_fields << nested_field.column_name
        end
      end
    end
    (@model_changes||{}).select{|k,v| PROPERTIES_TO_CONSIDER.include?(k) ||  non_text_fields.include?(k.to_s) }
    end

  end
end