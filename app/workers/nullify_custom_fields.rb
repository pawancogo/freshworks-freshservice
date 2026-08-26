class NullifyCustomFields

  class NullifyCustomFieldValue < BaseWorker
    sidekiq_options :queue => :custom_field
    def scoper
      account = Account.current
    end

    def get_default_value(col_array,dom_type)
        update_criteria = []
        col_array.each do |column_name|
          update_criteria << (dom_type.eql?("checkbox") ? "#{column_name} = 0" : "#{column_name} = NULL")
        end
        update_criteria.join(",")
    end

    def perform(args)
      if args[:nested_field_id]
        nested_field = scoper.send(nested_field_module.to_s).find_by(id: args[:nested_field_id])
        custom_field = nested_field.send(custom_field_table)
      else
        custom_field = scoper.send((custom_field_table.to_s).pluralize).find_by(id: args[args.keys[0]])
      end
      parent_obj = custom_field.send(parent_module.to_s)
      perform_job(parent_obj,args)
      (args[args.keys[0]] == args[:nested_field_id]) ? nested_field.destroy :  custom_field.destroy
    end
  end

  class CatalogItem < NullifyCustomFieldValue

    def parent_module
      :item
    end

    def custom_field_table
      :catalog_item_field
    end

    def nested_field_module
      :catalog_nested_fields
    end

    def update_multiselect_values(items_id_array, field_col_name)
      return if items_id_array.empty?
      condition = ["account_id= ? AND requested_item_id in (?)", scoper.id, items_id_array]
      Catalog::RequestedItemMsValue.where(condition).update_all_in_batches("multi_dropdown_data = JSON_REMOVE(multi_dropdown_data, '$.#{field_col_name}')")
    end

    def update_formula_values(items_id_array, field_col_name)
      return if items_id_array.empty?

      scoper.catalog_requested_item_additional_value_exts
            .where(requested_item_id: items_id_array)
            .update_all_in_batches("formulas = JSON_REMOVE(formulas, '$.#{field_col_name}')")
    end

    def get_query_str(col_array, dom_type, is_additional_table = false, is_formula_field = false)
      update_criteria = col_array.each_with_object([]) { |column_name, update_criteria| update_criteria << build_query_str(column_name, dom_type, is_additional_table, is_formula_field) }
      update_criteria.join(' or ')
    end

    def build_query_str(column_name, dom_type, is_additional_table, is_formula_field = false)
      return "JSON_EXTRACT(criave.formulas, '$.#{column_name}') IS NOT NULL" if is_formula_field

      case dom_type
      when /^lookup/
        "lfv.#{column_name} IS NOT NULL"
      when 'multi_select_dropdown', 'multi_lookup'
        "JSON_EXTRACT(msv.multi_dropdown_data, '$.#{column_name}') IS NOT NULL"
      when ::Catalog::ItemConstants::RICH_TEXT
        "criave.#{column_name} IS NOT NULL"
      else
        table_prefix = is_additional_table ? 'criav' : 'criv'
        if dom_type == 'checkbox'
          "#{table_prefix}.#{column_name} != 0"
        else
          "#{table_prefix}.#{column_name} IS NOT NULL"
        end
      end
    end

    def perform_job(catalog_item,args)
      args[:dom_type] = args[:dom_type].presence || args[:field]&.dom_type
      return if args[:dom_type] == "static_rich_text" # column_name is null, so nullify not required

      is_formula_field = Account.current.itsm_sr_new_fields? && args[:field]&.formula_field? || false
      is_rich_text_field = args[:dom_type].eql?(::Catalog::ItemConstants::RICH_TEXT)

      query_str = get_query_str(args[:col_array], args[:dom_type], args[:is_additional_table], is_formula_field)

      # get the tables to query for data related to the deleted catalog item fields and join them to form select query
      # For rich text and formula fields, only need catalog_requested_item_additional_value_exts join
      if is_rich_text_field || is_formula_field
        sql_joins_by_tables = {
          catalog_requested_item_additional_value_exts: "join catalog_requested_item_additional_value_exts criave on criave.account_id = catalog_requested_items.account_id and criave.requested_item_id = catalog_requested_items.id"
        }
      else
        sql_joins_by_tables = {
          catalog_requested_item_values: "join catalog_requested_item_values criv on catalog_requested_items.account_id = criv.account_id and criv.requested_item_id = catalog_requested_items.id",
          lookup_field_values: "left join lookup_field_values lfv on catalog_requested_items.account_id = lfv.account_id and lfv.object_id = catalog_requested_items.id",
          multiselect_field_values: 'left join catalog_requested_item_ms_values msv on catalog_requested_items.account_id = msv.account_id and msv.requested_item_id = catalog_requested_items.id'
        }

        sql_joins_by_tables.update({
          catalog_requested_item_additional_values: "join catalog_requested_item_additional_values criav on catalog_requested_items.account_id = criav.account_id and criav.requested_item_id = catalog_requested_items.id"
        }) if args[:is_additional_table]
      end

      join_query = sql_joins_by_tables.values.join(" ")
      
      condition = "(#{query_str}) and catalog_requested_items.item_id = #{catalog_item.id}"
      scoper.requested_catalog_items.preload(:service_request).joins(join_query).where(condition).find_in_batches do |batch|
        items_id_array = batch.map(&:id)

        # formula field condition must be the first one to be checked
        if is_formula_field
          update_formula_values(items_id_array, args[:col_array].first)
          update_downstream_services(batch, args)
          next
        end

        if args[:dom_type].starts_with?("lookup")
          item_values_model_name = Object.const_get("LookupFieldValue")
          req_item_column_name = :object_id
        elsif(args[:dom_type] == 'multi_select_dropdown' || args[:dom_type] == 'multi_lookup')
          update_multiselect_values(items_id_array, args[:col_array].first)
          update_downstream_services(batch, args)
          next
        elsif is_rich_text_field
          # Handle rich text fields stored in catalog_requested_item_additional_value_exts
          item_values_model_name = Object.const_get("Catalog::RequestedItemAdditionalValueExt")
          req_item_column_name = :requested_item_id
        else
          item_values_model_name = args[:is_additional_table] ? Object.const_get("Catalog::RequestedItemAdditionalValue") : Object.const_get("Catalog::RequestedItemValue")
          req_item_column_name = :requested_item_id
        end

        item_values_model_name.update_all_in_batches(get_default_value(args[:col_array], args[:dom_type]),
          "#{req_item_column_name}": items_id_array, account_id: scoper.id) unless items_id_array.empty?
        update_downstream_services(batch, args)
      end
    end

    def update_downstream_services(req_item_batch, args)
      req_item_batch.each do |req_item|
        req_item.update_es_index if req_item.service_request.spam == 0 && req_item.service_request.deleted == 0
        req_item.send(:nullify_deleted_fields_in_analytics, args[:field]) if args[:field].present?
      end
    end
  end


  class CatalogItemBulk < CatalogItem

    def perform(args)
      item = scoper.catalog_items.find_by(id: args[:item_id])
      return unless item
      item.catalog_item_fields.where(deleted:true).select([:id, :column_name, :field_type]).includes(:all_nested_fields).each do |item_field|
        delete_column_array = [item_field.column_name]
        if item_field.is_nested_field?  
            item_field.all_nested_fields.each do |nf|
            delete_column_array << nf.column_name 
          end
        end
        perform_job(item,{ dom_type: item_field.dom_type, col_array: delete_column_array})
        item_field.destroy
      end
      SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id})
    end

  end

  class CatalogFormservDelete < CatalogItem
    sidekiq_options queue: :custom_field, retry: 3
    def perform(args)
      Rails.logger.info "CatalogFormservDelete perform start with args having item id-#{args[:item_id]}"
      item = scoper.catalog_items.find_by(id: args[:item_id])
      return unless item
      item.deleted_fields.each do |item_field|
        delete_lookup_field_mapping(item, item_field, LookupFields::Constants::LOOKUP_FIELD_SUPPORTED_MODULES[:service_catalog]) if item_field.lookup_field?
        # custom field attachments are moved to requested item default attachments when attachment field is deleted.
        next migrate_attachment_field(item, item_field) if item_field.attachment_field?
        delete_column_array = [item_field.column_name]
        if item_field.dependent? && !item_field.parent_id
          item_field.nested_fields.each do |nf|
            delete_column_array << nf.column_name
          end
        end
        additional_value_columns = Catalog::RequestedItemAdditionalValue.column_names
        has_additional_fields = scoper.catalog_extra_fields?
        if delete_column_array.size > 1 && has_additional_fields #delete_column_array.size > 1 : assumption nested field
          additional_table_delete_column_array = delete_column_array & additional_value_columns
          if additional_table_delete_column_array.present?
            perform_job(item, {field: item_field, col_array: additional_table_delete_column_array, is_additional_table: true})
            perform_job(item, {field: item_field, col_array: (delete_column_array - additional_value_columns)}) if additional_table_delete_column_array.size < 3 # assumption requested_item_value has data for one of the 3 levels
          else
            perform_job(item, {field: item_field, col_array: delete_column_array})
          end
        else
          is_additional = has_additional_fields && additional_value_columns.include?(item_field.column_name)
          perform_job(item, {field: item_field, col_array: delete_column_array, is_additional_table: is_additional})
        end

        item.delete_field(item_field.id,false)
        #clearing corresponding field in db
        if item_field.dependent? && item_field.parent_id
          root_field = item_field.root_field
          db_root_field = item.catalog_item_fields.find_by(name: root_field.name)
          #Finding nested field using item_field_id and nested_field name
          db_field = db_root_field.all_nested_fields.where(name: item_field.name,item_field_id: db_root_field.id).first  if db_root_field
        else
          db_field = item.catalog_item_fields.find_by(name: item_field.name)
        end
        #check db_field presence
        db_field.destroy if db_field
      end
      item.save
    end

    def delete_lookup_field_mapping(item, field, module_id)
      column_id = field.column_name.split('_').last
      delete_condition = {account_id: item.account_id, item_id: item.id, module_id: module_id, column_id: column_id}
      LookupFieldMapping.where(delete_condition).delete_all
    end

    def migrate_attachment_field(item, field)
      requested_item_scope(item.id).in_batches(of: ::FormService::Attachment::FieldConstants::ATTACHMENT_BATCH_CONSTANT) do |requested_item_batch|
        requested_item_ids = requested_item_batch.ids
        next if requested_item_ids.empty?
        helpdesk_attachment_scope(requested_item_ids, field.column_name).in_batches(of: ::FormService::Attachment::FieldConstants::ATTACHMENT_BATCH_CONSTANT) do |attachment_batch|
          attachment_batch.update_all(parent_type: nil)
        end
      end
      item.delete_field(field.id, false)
      db_item_field = item.catalog_item_fields.find_by(name: field.name)
      db_item_field.destroy if db_item_field
      # Do item save if enqueueing attachment update job
      # item.save
    end

    def requested_item_scope(item_id)
      Account.current.requested_catalog_items.where(item_id: item_id).select(:id)
    end

    def helpdesk_attachment_scope(attachable_ids, column_name)
      Account.current.attachments.where(attachable_type: 'Catalog::RequestedItem', parent_type: column_name, attachable_id: attachable_ids).select(:id)
    end
  end

  class CiType < NullifyCustomFieldValue
    def parent_module
      :ci_type
    end

    def custom_field_table
      :ci_type_field
    end

    def nested_field_module
      :nested_fields
    end

    def perform_job(ci_type, args)
      scoper.config_items.select(:id, :account_id).where(ci_type_id: ci_type.subtree_ids).find_in_batches do |all_asset_array|
        update_value = get_default_value(args[:col_array], args[:dom_type])
        level_field = Cmdb.const_get("CiLevel_#{ci_type.depth.to_s}Field")
        filter_condition = ["config_item_id IN (?) AND (#{update_value.gsub('=', (args[:dom_type] == 'checkbox') ? '!=' : 'IS NOT').gsub(',', ' OR ')})", all_asset_array.map(&:id)]
        config_item_ids = level_field.select(:id, :config_item_id).where(filter_condition).map(&:config_item_id)
        level_field.update_all_in_batches(update_value, config_item_id: config_item_ids )
        update_downstream_services(config_item_ids, exec_method_names(args[:dom_type]))
      end
    end

    def exec_method_names(dom_type)
      %w(text dropdown dropdown_blank).include?(dom_type) ? [:nullify_deleted_fields_in_analytics, :update_es_index] : [:nullify_deleted_fields_in_analytics]
    end

    def update_downstream_services(config_item_ids, method_names)
      scoper.config_items.where(id: config_item_ids).find_each do |config_item|
        method_names.each { |method_name| config_item.public_send(method_name) }
      end
    end
  end

  class CatalogBoLookup < CatalogItem
    def perform(args)
      args[:item_column_id_mapping].each do |item_id, value_array|
        item = scoper.catalog_items.find_by(id: item_id.to_s)
        perform_job(item, {dom_type: 'lookup_bigint', col_array: value_array})
      end
    end
  end
end
