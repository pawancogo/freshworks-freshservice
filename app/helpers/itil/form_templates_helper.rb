module Itil::FormTemplatesHelper

	include Cache::Memcache::Itil::FormTemplate

	#overriding this method from tickets_helper.rb
	def nested_ticket_field_value(item, field)
		field_value = {}
		return nested_ticket_field_value_with_id(field_value, item, field) if item.template_type == ::Itil::Template::PARENT_TEMPLATES[:ticket] && current_account.component_pagination?
		field.nested_levels.each do |ff|
			field_value[(ff[:level] == 2) ? :subcategory_val : :item_val] = item.template_data[ff[:name]]
		end
		field_value.merge!({:category_val => item.template_data[field.field_name]})
		field_value
	end

	#overriding this method from tickets_helper.rb
	def nested_ticket_field_value_with_id field_value,item,field
	    category_val = html_escape_once(item.template_data[field.field_name])
	    picklist_obj_l1 = ((field.field_type.eql?"default_category") ? 
	      current_account.category_picklist_values.includes(:sub_picklist_values) :
	      field.picklist_values).detect{|picklist| html_escape_once(picklist.value).eql? category_val} if category_val.present?
	    field.nested_levels.each do |ff|
	      value = html_escape_once(item.template_data[ff[:name]])
	      if ff[:level] == 2
	        picklist_obj_l2 = picklist_obj_l1.sub_picklist_values.detect{|picklist| html_escape_once(picklist.value).eql?(value)} if picklist_obj_l1 && value.present?
	        field_value[:subcategory_val] = {picklist_id: picklist_obj_l2&.id, val: value,
	            child_exist: picklist_obj_l2&.item_picklist_values.present? }
	      else
	        field_value[:item_val] = {val: value, picklist_id: value}
	      end
	    end
	    field_value.merge!({category_val: {picklist_id: picklist_obj_l1&.id, val: category_val, child_exist: picklist_obj_l1&.sub_picklist_values.present?}})
    end

	def ci_fields(ticket_form)
	   if current_account.ham_enabled? && privilege?(:view_ci)
	     fields = "<li class='add_ci'>"
	     fields << "<input id='itil_form_template_cmdb_requests_attributes_item_ids' name='itil_form_template[cmdb_requests_attributes][item_ids]' type='hidden'>"
	     if itam_powered_from_d42?
	       fields << render(partial: 'itil/shared/list_cmdb_items_d42', locals: {
	         entity: @ticket,
	         entity_type: 'ticket',
	         selector_id: 'd42-association-modal-container-ticket-template'
	       })
	     else
	       fields << render(:partial => "itil/ticket_templates/list_cmdb_items")
	     end
	     fields << "</li>"
	     return fields.html_safe
	   end
 	end
 	
end