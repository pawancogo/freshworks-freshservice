module HelpdeskAccessMethods
	include Helpdesk::Accessible::ElasticSearchMethods

  def accessible_elements(items, filter_query_hash, limit = nil)
   Sharding.run_on_replica do
    items.where(filter_query_hash[:conditions]).joins(filter_query_hash[:joins]).includes(filter_query_hash[:include]).limit(limit).to_a.uniq
   end 
  end

  def query_hash(model, table, conditions, includes = [])
  	joins = (table == "form_templates") ? form_templates_join : all_accesses_join(model)
    { :select => ["*"], :joins => "INNER JOIN (#{joins}) as visible_elements ON visible_elements.accessible_id = #{table}.id AND visible_elements.account_id = #{table}.account_id", :conditions => conditions, :include => includes }
  end

  def form_templates_join
    agent_group_ids = current_user.agent_groups.map(&:group_id).join(',')
    %(#{"SELECT accessible_id, accessible_type, access_type, helpdesk_accesses.account_id FROM `helpdesk_accesses` %s WHERE `helpdesk_accesses`.`account_id` = #{Account.current.id} AND helpdesk_accesses.accessible_type = 'Itil::FormTemplate' 
    AND (helpdesk_accesses.access_type = 0%s )"}) % [(agent_group_ids.blank? ? "" : "#{Helpdesk::Access.group_accesses_join(Itil::FormTemplate, User.current)}"),(agent_group_ids.blank? ? "" : " OR group_accesses.group_id in (#{agent_group_ids})")]
  end

  def all_accesses_join model
  	Account.current.accesses.all_user_accessible_sql(model, User.current )
  end

end



