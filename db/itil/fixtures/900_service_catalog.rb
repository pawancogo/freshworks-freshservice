account = Account.current

Catalog::Category.seed_many(:account_id,:name,
  Catalog::DefaultData.catalog_categories.map do |f|
    {
      :account_id => account.id,
      :description => f[:description],
      :name => f[:name],
      :visibility => Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
      :ancestry => nil,
      :ancestry_depth => 0,
      :ref_id => f[:ref_id]
    }
  end
)

@categories_hash = account.catalog_categories.select("id, name").inject({}) {
													|h, o| h[o.name] = o.id; h}
#Push fields along with the item creation
item_fields_mapping = Catalog::DefaultData.catalog_item_fields.group_by {|fields| fields.delete :item}


def self.to_formserv_format fields
	return [] unless fields
	fields.map do |field|
		field.except!(:item,:col_type,:name)
                portal_visible = !(field.delete(:visible_in_portal).zero?)
                field[:field_options] = {:visible_in_portal => portal_visible, :requester_can_edit => portal_visible, :displayed_to_requester => portal_visible}
		field[:type] = Catalog::ItemFormField.get_type_from_db_type(field.delete :field_type)
		if field[:choices]
			choices = field[:choices].flatten.each.with_index(1).collect {|value,indx| {value: value, position: indx}}
			field[:choices] = choices
		end
	end
	fields
end


Catalog::Item.seed_many(:account_id, :name, :category_id, true, Catalog::DefaultData.catalog_items.map do |f|
		base_attrs = {
			:name => f[:name],
			:short_description => f[:short_description],
			:description => f[:description],
			:account_id => account.id,
			:category_id => @categories_hash[f[:category]],
			:visibility => Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
			:icon_name => f[:icon_name],
			:quantity_visibility => f[:quantity_visibility],
			:cost => f[:cost],
			:cost_visibility => f[:cost_visibility],
			:delivery_time => f[:delivery_time],
			:delivery_time_visibility => f[:delivery_time_visibility],
			:package => f[:package],
			:create_child => f[:create_child],
			:fields => to_formserv_format(item_fields_mapping[f[:name]])
		}

		if account.itam_powered_from_device42?
			base_attrs[:device_type_id] = f[:device_type_id] if f[:device_type_id]
		else
			base_attrs[:ci_type_id] = account.ci_types.find_by(label: f[:ci_type])&.id if f[:ci_type]
			base_attrs[:product_id] = account.itil_products.find_by(name: f[:product])&.id if f[:product]
		end

		base_attrs.compact
	end
)


Catalog::DefaultData.additional_items_list.each do |parent, additionals|
	items = account.catalog_items.where(name: additionals.keys.push(parent)).each_with_object({}) {|obj, hsh| hsh[obj.name] = obj}
	parent_item = items.delete(parent)
  items.each_with_index do |(name, child_item), position|
    Catalog::AdditionalItem.seed(:account_id, :item_id, :additional_item_id, true) do |category|
      category.account_id = account.id
      category.item_id = parent_item.id
      category.additional_item_id = child_item.id
      category.mandatory = additionals[name]
      category.position = position+1
    end
  end
end

SidekiqWorker.enqueue(CatalogItemFormserv, { to_db: true })
