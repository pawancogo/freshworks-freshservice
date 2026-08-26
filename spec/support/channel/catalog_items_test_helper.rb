module Channel::CatalogItemsTestHelper

  TIME_REGEX_PATTERN = %r{^\d{4}[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d{2}:\d{2}:\d{2}((Z|z)|[+|-]\d{2}:\d{2})$}

  def catalog_item_pattern(catalog_item)
    {
      id: catalog_item.id,
      name: catalog_item.name,
      description: catalog_item.description,
      short_description: catalog_item.short_description,
      category_id: catalog_item.category_id,
      display_id: catalog_item.display_id,
      product_id: catalog_item.product_id,
      cost: catalog_item.cost_in_dollars,
      delivery_time: catalog_item.delivery_time,
      deleted: catalog_item.deleted,
      attachment_visibility: catalog_item.attachment_visibility,
      package: catalog_item.package ? catalog_item.package : false,
      quantity: catalog_item.quantity,
      icon_name: catalog_item.icon_name,
      created_at: TIME_REGEX_PATTERN,
      updated_at: TIME_REGEX_PATTERN,
      group_visibility: catalog_item.group_visibility,
      agent_group_visibility: catalog_item.agent_group_visibility,
      visibility: catalog_item.visibility,
      item_type:catalog_item.item_type,
      ci_type_id: catalog_item.ci_type_id,
      service_form_id: catalog_item.service_form_id,
      visible_group_ids: catalog_item.group_visibilities.map(&:group_id),
      agent_visible_group_ids: catalog_item.agent_group_visibilities.pluck(:group_id),
      workspace_id: catalog_item.workspace_id
    }
  end

  def category_pattern(category)
    {
      id: category.id,
      name: category.name,
      description: category.description,
      workspace_id: category.workspace_id,
      created_at: TIME_REGEX_PATTERN,
      updated_at: TIME_REGEX_PATTERN
    }
  end

end
