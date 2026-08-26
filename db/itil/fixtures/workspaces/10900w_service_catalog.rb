# frozen_string_literal: true

def self.workspace_id
  Current.workspace_creation_seeding[:workspace_id]
end

def self.account
  Account.current
end

def self.workspace
  Workspace.current
end

def self.template_type
  Current.workspace_creation_seeding[:template_type]
end

def self.state
  Current.workspace_creation_seeding[:state]
end

unless workspace.try(:cloned_workspace?)
  # Create categories with hierarchy support for workspaces
  Catalog::DefaultData.safe_send("#{template_type}_catalog_categories").each do |category_data|
    Catalog::Category.seed(:account_id, :name, :workspace_id) do |category|
      category.account_id = account.id
      category.name = category_data[:name]
      category.description = category_data[:description] || ''
      category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
      category.workspace_id = workspace_id
      category.ref_id = category_data[:ref_id] if category_data[:ref_id]

      # Handle hierarchy support for workspace categories
      if category_data[:parent_name]
        parent_category = workspace.catalog_categories.find_by(name: category_data[:parent_name])
        if parent_category
          category.parent = parent_category
          category.ancestry_depth = category_data[:ancestry_depth] || 1
        else
          Rails.logger.warn "Workspace Service Catalog: Parent category '#{category_data[:parent_name]}' not found for '#{category_data[:name]}' in workspace #{workspace_id}"
          # Fallback to top-level if parent not found
          category.ancestry = nil
          category.ancestry_depth = 0
        end
      else
        # Top-level category
        category.ancestry = nil
        category.ancestry_depth = 0
      end
    end
  end

  categories_hash = workspace.catalog_categories.select('id, name').each_with_object({}) do |o, h|
    h[o.name] = o.id;
  end

  # Push fields along with the item creation
  item_fields_mapping = Catalog::DefaultData.safe_send("#{template_type}_catalog_item_fields").group_by { |fields| fields.delete :item }
end

def self.to_formserv_format(fields)
  return [] unless fields
  fields.map do |field|
    field.except!(:item, :col_type, :name)
    portal_visible = !(field.delete(:visible_in_portal).zero?)
    field_option = (field.delete(:field_options) || {visible_in_portal: portal_visible, requester_can_edit: portal_visible, displayed_to_requester: portal_visible})
    field[:field_options] = field_option
    field[:type] = Catalog::ItemFormField.get_type_from_db_type(field.delete :field_type)
    if field_option[:isSection] && field[:choices]
      section_info = JSON.parse(field_option[:section_info])
      field[:choices] = field[:choices].flatten.compact.each.with_index(1).map do |value, indx|
        matching_section = section_info.find { |info| info['sectionChoices'].include?(value) }
        dependent_ids = matching_section&.fetch('sectionFields', nil)
        { value: value, position: indx, dependent_ids: dependent_ids ? { field: dependent_ids } : {} }
      end.compact

      field[:fields].each do |f|
        f[:id] = section_info.find { |info| info['sectionChoices'] == f[:id] }['sectionFields'].join(', ')
      end
    end
    if field[:choices] && field_option[:isSection].nil?
      choices = field[:choices].flatten.each.with_index(1).collect { |value, indx| {value: value, position: indx} }
      field[:choices] = choices
    end
  end
  fields
end

unless workspace.try(:cloned_workspace?)
begin
doc_template_id = workspace.document_templates.find_by(name: 'Proof of Employment for a named bank')
items_list = Catalog::DefaultData.safe_send("#{template_type}_catalog_items").map do |f|
  next unless categories_hash[f[:category]].present?
  catalog_item_hash = {
    name: f[:name],
    short_description: f[:short_description],
    description: f[:description],
    account_id: account.id,
    category_id: categories_hash[f[:category]],
    visibility: (state == Workspace::WORKSPACE_STATE[:draft] ? Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft] : Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]),
    icon_name: f[:icon_name],
    attachment_visibility: f[:attachment_visibility] || '0', 
    attachment_mandatory: f[:attachment_mandatory] || '0',
    quantity_visibility: f[:quantity_visibility],
    cost: f[:cost],
    cost_visibility: f[:cost_visibility],
    delivery_time: f[:delivery_time],
    delivery_time_visibility: f[:delivery_time_visibility],
    package: f[:package],
    create_child: f[:create_child],
    fields: to_formserv_format(item_fields_mapping[f[:name]]),
    workspace_id: workspace_id
  }

  if account.itam_powered_from_device42?
    catalog_item_hash[:device_type_id] = f[:device_type_id] if f[:device_type_id]
  else
    catalog_item_hash[:ci_type_id] = account.ci_types.find_by(label: f[:ci_type])&.id if f[:ci_type]
    catalog_item_hash[:product_id] = account.itil_products.find_by(name: f[:product])&.id if f[:product]
  end

  if doc_template_id.present? && f[:item_type].present?  && f[:doc_template].present?
    catalog_item_hash.merge!({item_type: f[:item_type], template_id: doc_template_id.id, doc_template: f[:doc_template]})
  end
  catalog_item_hash.compact
end

# Filter out items with missing categories before seeding
valid_items = items_list.compact.select do |item|
  if item[:category_id].nil?
    Rails.logger.warn "Workspace Service Catalog: Skipping item '#{item[:name]}' due to missing category in workspace #{workspace_id}"
    false
  else
    true
  end
end

Catalog::Item.seed_many(:account_id, :name, :workspace_id, :category_id, true, valid_items)

Catalog::DefaultData.additional_items_list.each do |parent, additionals|
  items = account.catalog_items.where(name: additionals.keys.push(parent)).index_by { |obj| obj.name }
  parent_item = items.delete(parent)
  next if parent_item.blank?
  items.each_with_index do |(name, child_item), position|
    Catalog::AdditionalItem.seed(:account_id, :item_id, :additional_item_id, true) do |category|
      category.account_id = account.id
      category.item_id = parent_item.id
      category.additional_item_id = child_item.id
      category.mandatory = additionals[name]
      category.position = position + 1
    end
  end
end
rescue => e
  Rails.logger.tagged("ESM-FIXTURE") { Rails.logger.info("Exception raised in service_catalog, #{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}, acc: #{Account.current.id}") }
  NewRelic::Agent.notice_error(e, {description: "Error occurred while creating service catalog for Acc ID = #{account.id}"}) if Rails.env.staging?
end
SidekiqWorker.enqueue(CatalogItemFormserv, { to_db: true })
end
