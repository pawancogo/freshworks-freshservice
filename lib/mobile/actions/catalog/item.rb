module Mobile::Actions::Catalog::Item
	
	PICKLIST_INCLUDES = [:nested_fields ,{:picklist_values => {:sub_picklist_values =>  [:sub_picklist_values]}}]
	
  ADITIONAL_ITEMS_OPTIONS = {
      :only => [ :id, :display_id, :name, :description,:cost, :cost_visibility, :quantity, :quantity_visibility],
      :methods => [:icon_url],
      :include => {
        :category => {
          :only =>[:name]
        }
      }
  }   


	def mobile_additional_items(usr)
    return [] unless package?

  	json_include = [
  		{ usr.is_agent ? :visible_fields : :portal_visible_fields => PICKLIST_INCLUDES },      
  		:category,
      :icon	
  	]  
                  	          
    add_items = additional_items.visible.active.visible_to_user(usr).includes(json_include)

    result = []
    add_items.each_with_index do |item, index|
      item_hash = item.as_json(ADITIONAL_ITEMS_OPTIONS)         
      item_hash[:mandatory] = item_mappings[index].mandatory
      item_hash[:custom_fields] =  item.fetch_fields(!usr.is_agent).map { |f| f.to_mob_json(requester: !usr.is_agent) }
      result << item_hash
    end

    return result    
	end

  def to_mob_json(options = {},deep=false)    
  
    options[:methods] = [:icon_url]
    options[:tailored_json] = true
    options[:include] = { :category => {:only => :name} }    
    if deep      
      json_hash = as_json options
      user = options[:user]
      #Additional Items
      json_hash[:additional_item] = self.mobile_additional_items(user)
      #Item Custom Fields
      fields_array = []      
      fetch_fields(!user.is_agent).each do |item_field|
        fields_array << item_field.to_mob_json(requester: !user.is_agent)
      end
      json_hash[:fields] = fields_array
      return json_hash
    else
      json_hash = as_json options
      return json_hash["item"]
    end       
  end

end