module Itil::CustomReports::Common::ChangeRabbitmqProperties
    extend ActiveSupport::Concern
  included do
    attr_accessor :rmq_change_details, :rmq_change_identifiers, :rmq_change_basic_properties,
      :rmq_change_states_hash
  end

  def to_rmq_json(keys)
    rmq_change_details ||= [change_identifiers, change_basic_properties,
                                change_custom_field_hash, change_states_hash].reduce(&:merge)
    return_specific_keys(rmq_change_details, keys)
  end

  private

  def change_identifiers
    rmq_change_identifiers ||= {
      "change_id"          =>  id,
      "display_id"  =>  display_id,      
      "account_id"  =>  account_id
     }
  end  
  def change_basic_properties
    rmq_change_basic_properties ||= {
      "owner_id"         =>   owner_id,
      "group_id"         =>   group_id,
      "status"           =>   status,
      "priority"         =>   priority,
      "requester_id"     =>   requester_id,
      "approval_status"  =>   approval_status,
      "created_at"       =>   created_at.utc.to_s,
      "release_id"       =>   release_id,
      "deleted"          =>   deleted,
      "impact"           =>   impact,
      "risk"             =>   risk,
      "change_type"      =>   change_type,
      "department_id"    =>   department_id,
      "planning_at"      =>   change_state.planning_at ? change_state.planning_at.utc : nil,
      "assigned_at"      =>   change_state.assigned_at ? change_state.assigned_at.utc : nil,
      "approval_at"      =>   change_state.approval_at ? change_state.approval_at.utc : nil,
      "pending_release_at"=>  change_state.pending_release_at ? change_state.pending_release_at.utc : nil,
      "pending_review_at"=>   change_state.pending_review_at ? change_state.pending_review_at.utc : nil,
      "planned_start_date"=>  planned_start_date ? planned_start_date.utc : nil,
      "planned_end_date"  =>  planned_end_date ? planned_end_date.utc : nil,
      "actor_id"          =>  User.current.nil? ? nil : User.current.id, 
      "category"          => category,
      "sub_category"      => sub_category,
      "item_category"     => item_category
    }
  end

  def change_custom_field_hash
    # {
       # "custom_fields" => custom_field.stringify_keys
    # }
    # the following gives out something like
    # {
    #   "custom_fields" => {"cust_dropdown_1_1" => "choice 1", "cust_dropdown_2_1" => "some choice 1"}
    # }
    {
      "custom_fields" =>  custom_field.custom_fields_hash.inject({}) { |h, (k, v)| 
                            v = v.utc if v.present? and v.is_a? ActiveSupport::TimeWithZone
                            h[k] = v; 
                            h 
                          }
    }
  end

  def change_states_hash
    rmq_change_states_hash ||= {
      "closed_at"                 =>  (change_state.closed_at.to_i if change_state.closed_at?),
      "action_in_bhrs"  =>  change_state.resolution_time_by_bhrs,
      "time_to_close_in_chrs"  =>  (change_state.closed_at ? (change_state.closed_at - change_state.created_at) : nil )
    }
  end

  def return_specific_keys(hash, keys)
    new_hash = {}
    keys.each do |key|
      if key.class.name == "String"
        new_hash[key] = hash[key]
      elsif key.class.name == "Hash"
        current_key = key.keys.first
        if current_key == "custom_fields" #workaround. gets stuff done.
          new_hash[current_key] = hash[current_key]
        elsif !hash[current_key].nil?
          new_hash[current_key] = return_specific_keys(hash[current_key], key[current_key])
        end
      end
    end
    new_hash
  end

  def message_for_delete
  {
      "change_id"   =>  id,    
      "account_id"  =>  account_id
  }

  end
end