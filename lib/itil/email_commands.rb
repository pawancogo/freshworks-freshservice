module Itil::EmailCommands

	# command  "associate_ci" : "{serial_no => 123,name=>Andrea's Laptop,user=>Andrea}"
  # This method is used in both tickets controller and email commands
  def associate_ci(ticket,value,user=nil,note=nil)
    
    return if user && ticket.config_items.present?#user_check is to ensure method_call frm email_cmds where ci_update is not allowed

    query={
      "serial_no"=> "#{Cmdb::CiLevel_0Field.serial_number_table_column} = ?",
      "name"=>"cmdb_config_items.name = ?",
      "user"=>"user_emails.email = ?"
    }

    joins_hash ={
      "name"=>"",
      "serial_no"=> 'INNER JOIN cmdb_ci_level_0_fields ON cmdb_ci_level_0_fields.account_id=cmdb_config_items.account_id
                  and cmdb_ci_level_0_fields.config_item_id = cmdb_config_items.id ',
      "user"=> 'LEFT OUTER JOIN user_emails ON user_emails.account_id=cmdb_config_items.account_id 
                  and user_emails.user_id = cmdb_config_items.user_id '
    }
    conditions = []
    joins=[]
    
    value = value.gsub(/[{}]/,"").split(',') if user #frm email_cmds value will be string whereas in api its array
    value.each do |pair|

      key,val = pair.split('=>')
      key = key.downcase.strip
      
      if query.key?(key) &&  val.present?
        val = val.strip
        conditions[0] = conditions[0].blank? ? query[key] : "#{conditions[0]} && #{query[key]}"
        conditions << val 
        joins << joins_hash[key]
      end
    end
   #conditions.size handles both empty string, single key with empty value  
    if conditions.any?
      req_item = nil
      Sharding.run_on_replica do
        req_item = ticket.account.config_items.permissible(User.current).active.joins(joins).where(conditions).limit(1).select("cmdb_config_items.id").first
      end
      ticket.cmdb_requests_attributes={"item_ids"=>"#{req_item.id}"} if req_item
      req_item
    end
  end
  alias_method :associate_asset, :associate_ci

end