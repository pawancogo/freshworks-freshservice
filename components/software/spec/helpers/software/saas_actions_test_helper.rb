module Software::SaasActionsTestHelper

  include Catalog::ItemHelper
  include Software::SaasActionConcern

  def create_saas_service_item(custom_field = false)
    saas_category = Account.current.catalog_categories.find_by(Software::SaasActionConstants::SAAS_ACTION_CATEGORY)
    saas_category = Account.current.catalog_categories.create(Software::SaasActionConstants::SAAS_ACTION_CATEGORY) if saas_category.nil?
    saas_item = Account.current.catalog_items.find_by('name = ? AND category_id = ?', Software::SaasActionConstants::SAAS_ACTION_SERVICE_ITEM[:name], saas_category.id)
    unless saas_item.present?
      if custom_field
        saas_item_fields = [
        { label: 'Application Name', description: '', column_name: 'string_ri_01', field_type: 'custom_text', position: 1, visible_in_portal: 1, required: true },
        { label: 'App Actions', description: '', column_name: 'string_ri_02', field_type: 'custom_dropdown', position: 2, choices: ['Deprovision User', 'Notify - Low Usage', 'Notify - Compliance Violation', 'Notify - Deprovision User'], visible_in_portal: 1, required: true },
        { label: 'Reason', description: '', column_name: 'string_ri_03', field_type: 'custom_text', position: 3, visible_in_portal: 1 },
        { label: 'Custom Field', description: '', column_name: 'string_ri_03', field_type: 'custom_text', position: 4, visible_in_portal: 1 },
      ]
      else
        saas_item_fields = Software::SaasActionConstants::SAAS_ACTION_ITEM_FIELDS.deep_dup
      end
        saas_item = create_saas_item(saas_category, saas_item_fields)
        SidekiqWorker.enqueue(CatalogItemFormserv, { item_id: saas_item.id, to_db: true })
    end
    saas_item
  end

  def saas_action_request_params(saas_item, app_name = nil, action = nil, reason = nil)
    {
      custom_field: {
        "cf_#{Software::SaasActionConstants::SAAS_ACTION_ITEM_FIELDS[0][:label].delete(' ').underscore}_#{Account.current.id}": app_name || Faker::Lorem.characters(number: 8),
        "cf_#{Software::SaasActionConstants::SAAS_ACTION_ITEM_FIELDS[1][:label].delete(' ').underscore}_#{Account.current.id}": action || Software::SaasActionConstants::SAAS_ACTION_ITEM_FIELDS[1][:choices].map(&:id).sample,
        "cf_#{Software::SaasActionConstants::SAAS_ACTION_ITEM_FIELDS[2][:label].delete(' ').underscore}_#{Account.current.id}": reason || Faker::Lorem.characters(number: 20)
      }
    }
  end

  private

  def create_saas_item(saas_category, saas_item_fields)
    Account.current.catalog_items.create({
      name: Software::SaasActionConstants::SAAS_ACTION_SERVICE_ITEM[:name],
      description: Software::SaasActionConstants::SAAS_ACTION_SERVICE_ITEM[:description],
      short_description: Software::SaasActionConstants::SAAS_ACTION_SERVICE_ITEM[:short_description],
      category_id: saas_category.id,
      visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
      group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
      fields: to_formserv_format(saas_item_fields)
    })
  end
end
