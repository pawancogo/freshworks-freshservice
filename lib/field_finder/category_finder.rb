class FieldFinder::CategoryFinder < FieldFinder

	def find
   	result = default_value_required?
    self.parent_id ||= fetch_parent_id(parent_name,level,module_type,field_id) if parent_name
    if parent_id.blank? 
      result.concat(fetch_default_category_values)
    else
      result.concat(fetch_nested_category_values(parent_id))
    end
   	super(result)
  end
  
  private

    def fetch_parent_id(parent_name,level,module_type,field_id)
      level ||= fetch_field_level(module_type,field_id)
      return Account.current.category_picklist_values.where("value = ?",parent_name).pluck(:id).first if level == 2
      Itil::SharedPicklistValue.where(" itil_shared_picklist_values.account_id = ? 
          AND  itil_shared_picklist_values.shareable_type = 'Account' 
          AND itil_shared_picklist_values.shareable_id = ? AND hpv1.value = ? ",Account.current.id,Account.current.id,parent_name)
         .joins("LEFT OUTER JOIN  itil_shared_picklist_values hpv1 on hpv1.shareable_id=itil_shared_picklist_values.id 
          AND hpv1.account_id=itil_shared_picklist_values.account_id AND hpv1.shareable_type = 'Itil::SharedPicklistValue'").pluck("hpv1.id").first 
    end
     
    def fetch_field_level(module_type,field_id)
    	case module_type
      when :ticket
        Account.current.nested_ticket_fields.find(field_id).level
      end
    end

    def fetch_default_category_values
  		paginate_items(Account.current.category_picklist_values.where(query_condition).select("id, value, display_id").order(:position))
  		.collect { |c| { picklist_id: c.id, name: CGI.unescapeHTML(CustomTranslate.label(c.value)), id: c.value, display_id: c.display_id } }
  	end

  	def fetch_nested_category_values(parent_id)
  		paginate_items(Itil::SharedPicklistValue.where(query_condition)
  		.where("account_id = ? AND shareable_id = ? AND shareable_type = 'Itil::SharedPicklistValue'",Account.current.id, parent_id)
      .select("id,value, display_id").order(:position)).collect { |c| { picklist_id: c.id, name: CGI.unescapeHTML(CustomTranslate.label(c.value)), id: c.value, display_id: c.display_id } }
  	end

end