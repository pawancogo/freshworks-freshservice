module Asset::Mobile::CmdbHelper
  include Asset::CommonHandler

  def get_ci_fields_hash(field_array)
    field_array.map do |field|
      {
        active: field.active,
        ci_type_id: field.ci_type_id,
        deleted: field.deleted,
        description: field.description,
        field_type: field.field_type,
        field_value: get_field_value(field),
        id: field.id,
        label: field.label,
        field_name: field.name,
        position: field.position,
        required: field.required,
        choices: get_choices(field),
        dom_type: field.dom_type,
        nested_levels: field.nested_levels,
        nested_choices: field.nested_choices,
        editable: !field.health_field?
      }
    end
  end

def get_choices(field)

 case field.field_type
  
  when "default_product"          
   ci_type =  @config_item ? @config_item.ci_type : current_account.ci_types.find_from_cache({id: (params[:ci_type_id] ? params[:ci_type_id] : field.ci_type_id)}) 
    
   return ci_type.get_product_list.collect { |c| [c.name, c.id] }
      
  when "default_vendor" 
    return [] unless @config_item               
    product_id = @config_item.send("product_#{field.ci_type_id}")                
    vendors_list = current_account.itil_products.find(product_id).vendors
    return vendors_list.collect { |c| [c.name, c.id] }
  end

  return  field.choices
end



end
