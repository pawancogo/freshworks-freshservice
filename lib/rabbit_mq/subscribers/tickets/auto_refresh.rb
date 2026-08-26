module RabbitMq::Subscribers::Tickets::AutoRefresh
  
  include RabbitMq::Constants

  TICKET_PROPERTIES = [ :responder_id, :group_id, :priority, :ticket_type, :source, :status, :owner_id,
                             :spam, :deleted, :urgency, :impact, :due_by, :department_id, :category, :sub_category, :item_category, :tags_added, :tags_removed, :text_tc04 ]

  def mq_auto_refresh_ticket_properties(action)
    user_id = User.current ? User.current.id : ""
    to_rmq_json(auto_refresh_keys, action).merge("user_id" => user_id)
  end

  def mq_auto_refresh_subscriber_properties(action)
    { 
      :model_changes => ticket_properties_changes_hash,
      :ticket_channel => Faye::AgentCollision.ticket_view_channel(Account.current, display_id)
    }  
  end

  def mq_auto_refresh_valid(action, model)
    # legacy autofresh feature is removed. so returning false
    false
  end

  private

  def auto_refresh_keys
    AUTO_REFRESH_TICKET_KEYS + [{"custom_fields" => (filter_custom_fields.map(&:flexifield_alias) || [])}]
  end

  def ticket_properties_changes_hash
    changes = { :custom_fields => {}}
    flexifields = Hash[filter_custom_fields.map{|entry| [entry.flexifield_name, entry.flexifield_alias]}]
    @model_changes.each do |key, value|
      next if !value.is_a?(Array) # skip description: true being set in model changes 
      # if value[0].blank?
      #   #Not need for list, but for details page
      #   changes["changed_from_nil"] = true
      # else
        if flexifields[key.to_s]
          changes[:custom_fields][flexifields[key.to_s]] = value
        elsif text_and_number_ff_fields.include?(key.to_s)
          changes[:custom_fields]["text_fields"] ||= []
          changes[:custom_fields]["text_fields"] << key.to_s
        else
          changes[key.to_s] = value
        end
      # end
    end
    Rails.logger.debug "********** Model changes: #{@model_changes.inspect}"
    attr_changes = ((@model_changes || {}).keys) & TICKET_PROPERTIES
    changes["default_fields_count"] = (attr_changes - ((flexifields || {}).keys.map {|x| x.to_sym})).size
    changes
  end

  def valid_model?(model)
    ["ticket"].include?(model)
  end

  def filter_custom_fields
    Account.current.flexifields_with_ticket_fields_from_cache.select { |field| text_and_number_ff_fields && !text_and_number_ff_fields.include?(field.flexifield_coltype) }
  end

end
