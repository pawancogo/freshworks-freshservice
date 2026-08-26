class Helpdesk::Ticket
  module Rabbitmq
  extend ActiveSupport::Concern
  
  #@REV: this file is not in sync with server. on further merge from client to server will break ticket etl

  def manual_publish_to_rmq(action, key, options = {})
    # Manual publish for ticket model
    # Currently handled for reports and activities subscribers
    # Need to Append RMQ_GENERIC_TICKET_KEY to enable for new subscribers
    uuid = self.event_uuid || Thread.current[:event_uuid]
    manual_publish_to_xchg(uuid, "ticket", subscriber_manual_publish("ticket", action, options, uuid), key)
  end

  # manual publish autorefresh updates
  def manual_ar_publish(action, options = {})
    uuid = self.event_uuid || Thread.current[:event_uuid]
    manual_auto_refresh_publish_to_xchg(uuid, "ticket", subscriber_manual_publish("ticket", action, options, uuid))
  end

  def to_rmq_json(keys, action)
    return ticket_identifiers if destroy_action?(action)
    # @FS - changed
    @rmq_ticket_details ||= [ticket_identifiers, ticket_basic_properties, ticket_itil_properties, ticket_schemaless_hash, 
                                ticket_custom_field_hash, ticket_states_hash].reduce(&:merge)
    return_specific_keys(@rmq_ticket_details, keys)
  end

  private

  def ticket_identifiers
    @rmq_ticket_identifiers ||= {
      "id"          =>  id,
      "display_id"  =>  display_id,      
      "account_id"  =>  account_id,
      # "archive"     =>   archive || false,
      # @FS - changed
     }
  end  
  
  def ticket_basic_properties
    @rmq_ticket_basic_properties ||= {
      "responder_id"     =>   responder_id,
      "agent_id"         =>   responder_id,
      "group_id"         =>   group_id,
      "status"           =>   status,
      "priority"         =>   priority,
      "source"           =>   source,
      "requester_id"     =>   requester_id,
      "ticket_type"      =>   ticket_type,
      "visible"          =>   visibility_state,
      "responder_name"   =>   responder.nil? ? "" : responder.name,
      "subject"          =>   subject,
      "requester_name"   =>   requester.name,
      "due_by"           =>   due_by.to_i,
      "is_escalated"     =>   isescalated,
      "fr_escalated"     =>   fr_escalated,      
      "created_at"       =>   created_at.to_i,
      "actor_id"         =>   ::User.current.nil? ? nil : User.current.id
      # "outbound_email"   =>   outbound_email?,
      # "archive"          =>   archive || false,
      # @FS - changed
    }
  end
  
  def ticket_itil_properties
    # @TODO - remove duplicates - maintain either to_i or date for all dates
    @ticket_itil_properties ||= {
      "closed_at" =>  closed_at.to_i,
      "approval_status" => report_approval_status,
      "rating" => schema_less_ticket.st_survey_rating,
      "requested_for" => requested_for,
      "department_id" => department_id,
      "parent_ticket_id" => schema_less_ticket.parent_ticket,
      "first_resp_time_bhrs" => first_resp_time_by_bhrs,
      "first_resp_time_chrs" => first_response_time ? first_response_time - created_at : nil,
      "avg_response_time_bhrs" => avg_response_time_by_bhrs,
      "avg_response_time_chrs" => avg_response_time,
      "resolution_time_bhrs" => resolution_time_by_bhrs,
      "created_at_date" => created_at ? created_at.utc : nil,
      "assigned_at_date" => assigned_at ? assigned_at.utc : nil,
      "closed_at_date" => closed_at ? closed_at.utc : nil,
      "due_by_time" => due_by ? due_by.utc : nil,
      "fr_due_by_time" => frDueBy ? frDueBy.utc : nil,
      "first_response_time" => first_response_time ? first_response_time.utc : nil,
      "req_location_id" => requester.location_id,
      "urgency" => urgency,
      "impact" => impact,
      "first_response_status" => first_response_sla_status,
      "resolution_status" => resolution_sla_status,
      "category"      => category,
      "sub_category"  => sub_category,
      "item_category" => item_category
    }
  end
  
  def ticket_schemaless_hash 
    @rmq_ticket_schemaless_hash ||= {
      "sla_policy_id"   =>  schema_less_ticket.sla_policy_id
    }.merge(ticket_reports_hash)
  end

  # @FS - added
  def ticket_reports_hash
    {
      "private_note_count" => 0,
      "public_note_count" => 0,
      "agent_reply_count" => 0,
      "customer_reply_count" => 0,
      "reopened_count" => 0,
      "agent_reassigned_count" => 0,
      "group_reassigned_count" => 0,
      "associated_ci_count" => 0,
      "child_tickets_count" => 0,
      "task_count" => 0,
    }.merge!(schema_less_ticket.reports_hash)
  end

  def ticket_custom_field_hash
    # @FS - changed
    return { "custom_fields" => {} } unless custom_field
    # Sending only non text custom fields in the JSON (All except the single line and paragraph fields)
    {
      # "custom_fields" => custom_field.select { |k,v| non_text_ff_aliases.include?(k.to_s) }.stringify_keys
      # @FS - changed - for TZ bug
      "custom_fields" => (non_text_ff_aliases||[]).each_with_object({}) do |ff_alias, field_hash|
        field_alias = ff_alias.to_s
        field_hash[field_alias] = custom_field[ff_alias].is_a?(ActiveSupport::TimeWithZone) ? custom_field[ff_alias].utc : custom_field[ff_alias]
      end
    }    
  end

  def ticket_states_hash
    @rmq_ticket_states_hash ||= {
      "resolved_at"                 =>  resolved_at.to_i,
      "time_to_resolution_in_bhrs"  =>  resolution_time_by_bhrs,
      "time_to_resolution_in_chrs"  =>  (resolved_at ? (resolved_at - created_at) : nil ),
      "first_response_by_bhrs"      =>  first_resp_time_by_bhrs,
      "inbound_count"               =>  inbound_count
    }
  end

  def visibility_state
    # We have a priority in deciding the visibility state. Deleted is the first check we make, 
    # then spam and parent ticket
    case 
    when deleted
      ::TicketConstants::VISIBILITY_MAPPING[:deleted]
    when spam
      ::TicketConstants::VISIBILITY_MAPPING[:spam]
    when parent_ticket
      ::TicketConstants::VISIBILITY_MAPPING[:merged_ticket]
    else
      ::TicketConstants::VISIBILITY_MAPPING[:active]
    end
  end
  
  def return_specific_keys(hash, keys)
    new_hash = {}
    keys.each do |key|
      if key.class.name == "String"
        new_hash[key] = hash[key]
      elsif key.class.name == "Hash"
        current_key = key.keys.first
        if !hash[current_key].nil?
          new_hash[current_key] = return_specific_keys(hash[current_key], key[current_key])
        end
      end
    end
    new_hash
  end

  def first_response_sla_status
    first_response_time.present? ? (first_response_time >= frDueBy)  : nil
  end

  def resolution_sla_status
    resolved_at.present? ? (resolved_at >= due_by) : nil
  end

  def report_approval_status
    return unless service_request?
    approval_status || ::Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested]
  end
  end
end