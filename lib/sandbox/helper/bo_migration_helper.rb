# frozen_string_literal: true

module Sandbox
  module Helper
    module BoMigrationHelper
  include Sandbox::Constants
  include Itil::BusinessObject::LegoUtil

  def migrate_bo_identity_data(import_data, diff_data)
    Rails.logger.info('BO ID FIELD MIGRATION START')
    set_bo_id_field_mgrtn_context(import_data, diff_data)
    migrate_bo_identity_data_in_entities
    migrate_bo_lookup_fields if Account.current.co_lookup_field_type?
    migrate_bo_identity_data_in_records
    migrate_bo_identity_data_in_tpcr_fields if Account.current.ticket_custom_lookup?
    migrate_bo_identity_data_in_cat_item_lkp_flds
    reset_bo_id_field_mgrtn_context
    Rails.logger.info('BO ID FIELD MIGRATION END')
  end

  private

  def set_bo_id_field_mgrtn_context(import_data, diff_data)
    @_bo_id_field_mgrtn_import_data = import_data
    @_bo_id_field_mgrtn_diff_data = diff_data
    Rails.logger.info("BO ID FIELD MIGRATION IMPORT DATA #{@_bo_id_field_mgrtn_import_data.to_json}")
    Rails.logger.info("BO ID FIELD MIGRATION DIFF DATA #{@_bo_id_field_mgrtn_diff_data.to_json}")
    Rails.logger.info("BO ID FIELD MIGRATION CATALOG ITEM MAPPINGS #{@cat_item_flds_with_bo_lookup.to_json}")
    Rails.logger.info("BO ID FIELD MIGRATION BO RECORD MOD MAPPING #{@bo_record_mod_mapper.to_json}")
    Rails.logger.info("BO ID FIELD MIGRATION BO RECORD ID MAPPING #{@bo_record_display_id_mapper.to_json}")
    Rails.logger.info("BO ID FIELD MIGRATION TPCR LOOKUP FIELD MAPPING #{@tpcr_fields_bo_lookup_mapping.to_json}")
    Rails.logger.info("BO ID FIELD MIGRATION CUSTOM OBJECT LOOKUP FIELDS: #{@bo_relationship_fields.inspect}")
  end

  def reset_bo_id_field_mgrtn_context
    @_bo_id_field_mgrtn_import_data = nil
    @_bo_id_field_mgrtn_diff_data = nil
  end

  # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
  def migrate_bo_identity_data_in_entities
    [OPERATION_ADDED, OPERATION_MODIFIED].each do |operation|
      @_bo_id_field_mgrtn_diff_data.dig(BUSINESS_OBEJCT_UNDERSCORE, operation).each do |file_name, entity_diff_data|
        begin
          Rails.logger.info("BO ID FIELD MIGRATION ENTITY - file_name: #{file_name}, entity_diff_data: #{entity_diff_data.to_json}")

          bo_lookup_list = fetch_bo_lookup_list(
            sb_data_from_diff_by_operation(operation, entity_diff_data)
          )
          next unless bo_lookup_list.present?

          prod_lego_entity = load_bo(
            prod_bo_id_by_operation(file_name, operation)
          )
          entity_modified = false
          prod_lego_entity.fields.each do |field|
            next unless bo_lookup_list.include?(field.name)

            transformed_bo_id = transformed_bo_id_by_field_from_import_data(field)
            next unless transformed_bo_id.present?

            Rails.logger.info("BO ID FIELD MIGRATION ENTITY - field name: #{field.name}, sandbox bo id: #{field.field_options['custom_object_id']}, prod bo id: #{transformed_bo_id}")

            field.field_options['custom_object_id'] = transformed_bo_id
            entity_modified = true
          end

          prod_lego_entity.save if entity_modified
        rescue => exception
          Rails.logger.info("BO ID FIELD MIGRATION Exception: #{exception.message}; Trace: #{exception.backtrace}")
        end
      end
    end
  end

  def migrate_bo_identity_data_in_records
    [OPERATION_ADDED, OPERATION_MODIFIED].each do |operation|
      @_bo_id_field_mgrtn_diff_data.dig(OBJECT_RECORDS_UNDERSCORE, operation).each do |file_name, record_diff_data|
        begin
          Rails.logger.info("BO ID FIELD MIGRATION RECORD - file_name: #{file_name}, record_diff_data: #{record_diff_data.to_json}")

          sb_lego_record = sb_data_from_diff_by_operation(operation, record_diff_data)
          sb_bo_id = sandbox_bo_id_from_file_name(file_name)
          bo_lookup_mapping = fetch_bo_lookup_mapping(sb_bo_id)
          next unless bo_lookup_mapping.present?

          updated_record_data = {}
          sb_lego_record.each do |field_name, field_val|
            next unless update_bo_lookup_val_in_record?(sb_bo_id, field_name, field_val)
            updated_record_data[field_name] = @bo_record_display_id_mapper&.dig(bo_lookup_mapping[field_name], field_val.to_i).to_s
          end
          next unless updated_record_data.present?

          prod_bo_id = prod_bo_id_from_import_data_by_sb_bo_id(sb_bo_id)
          prod_record_id = rec_disp_id_from_mapper(sb_bo_id, sb_lego_record)
          prod_entity_id = prod_entity_id_by_bo_id(prod_bo_id)
          next if prod_entity_id.nil?

          prod_record = load_record_by_display_id(prod_entity_id, prod_record_id)
          prod_record.data.merge!(updated_record_data)

          Rails.logger.info("BO ID FIELD MIGRATION RECORD - prod entity id: #{prod_entity_id}, prod_bo_id: #{prod_bo_id}, sb_bo_id: #{sb_bo_id}, data: #{prod_record.data.to_json}")

          prod_record.save
        rescue => exception
          Rails.logger.info("BO ID FIELD MIGRATION Exception: #{exception.message}; Trace: #{exception.backtrace}")
        end
      end
    end
  end

  def migrate_bo_identity_data_in_cat_item_lkp_flds
    @cat_item_flds_with_bo_lookup.each do |prod_cat_item_id, prod_cat_item_bo_lkups|
      begin
        Rails.logger.info("BO ID FIELD MIGRATION CATALOG ITEM - prod cat item id: #{prod_cat_item_id}")
        next unless prod_cat_item_bo_lkups.present?

        prod_cat_item = Account.current.catalog_items.find_by(id: prod_cat_item_id)
        prod_cat_item.fields_initialize(false)
        prod_cat_item.include_fields
        prod_cat_item_fields = prod_cat_item.safe_send(:prepare_fields)

        prod_cat_item_fields.each do |item_field|
          was_field_updated = false
          was_field_updated = update_bo_lkup_field_options(item_field) if prod_cat_item_bo_lkups.include?(item_field['name'])

          if item_field['fields'].present?
            item_field['fields'].each do |sec_field|
              next unless prod_cat_item_bo_lkups.include?(sec_field['name'])
              was_field_updated = update_bo_lkup_field_options(sec_field)
            end
          end

          prod_cat_item.update_field(item_field['id'], item_field, false) if was_field_updated
        end

        prod_cat_item.safe_send(:save_to_service)
        prod_cat_item.update_columns(prod_cat_item.changed.index_with { |attr| prod_cat_item.send(attr) }) if prod_cat_item.changed?
        prod_cat_item.fields_initialize(false)
        prod_cat_item.include_fields
      rescue => exception
        Rails.logger.info("BO ID FIELD MIGRATION Exception: #{exception.message}; Trace: #{exception.backtrace}")
      end
    end
  end
  # rubocop:enable Metrics/AbcSize, Metrics/MethodLength

  def migrate_bo_identity_data_in_tpcr_fields
    @tpcr_fields_bo_lookup_mapping.each do |module_name, field_ids|
      bo_lookup_fields = Account.current.safe_send("#{module_name}_fields").where(id: field_ids)
      bo_lookup_fields.each do |field|
        update_bo_lkup_field_options(field.as_json["#{module_name}_field"])
        field.update_columns(field_options: field.field_options) if field.field_options_changed?
      end
    end
  end

  def update_bo_lkup_field_options(item_field)
    not_updated_bo_id = item_field.dig('field_options', 'bo_id').to_s
    updated_bo_id = prod_bo_id_from_import_data_by_sb_bo_id(not_updated_bo_id).to_s

    return false if not_updated_bo_id.eql?(updated_bo_id)
    Rails.logger.info("BO ID FIELD MIGRATION CATALOG ITEM - field name: #{item_field['name']}, sandbox bo id: #{not_updated_bo_id}, prod bo id: #{updated_bo_id}")

    item_field['field_options']['bo_id'] = updated_bo_id
    item_field['field_options']['data_source'] = "bo_#{updated_bo_id}"
    true
  end

  def migrate_bo_lookup_fields
    return if @bo_relationship_fields.blank?
    custom_objects = Account.current.business_objects
    entity_id_hash = custom_objects.pluck(:id, :lego_entity_id).to_h
    Rails.logger.info("@bo_relationship_fields value is #{@bo_relationship_fields.inspect}")
    bo_ids = @bo_relationship_fields.keys.compact
    custom_objects.where(id: bo_ids).each do |business_object|
      lego_entity = load_entity(business_object.lego_entity_id)
      entity_fields = JSON.parse(lego_entity.to_json)['fields']
      lookup_fields = @bo_relationship_fields[business_object.id]
      lookup_fields.each do |lookup_field|
        lookup_field.delete(:id)
        transformed_bo_id = @_bo_id_field_mgrtn_import_data.dig(BUSINESS_OBJECT_MODEL_SYM, lookup_field[:field_options][:custom_object_id].to_i)
        lookup_field[:related_entity_id] = transformed_bo_id.present? ? entity_id_hash[transformed_bo_id] : entity_id_hash[lookup_field[:field_options][:custom_object_id].to_i]
        lookup_field[:field_options][:custom_object_id] = transformed_bo_id if transformed_bo_id.present?
        entity_fields << lookup_field
      end
      lego_entity.fields = entity_fields
      Rails.logger.info("lego entity save failed ::: #{lego_entity.errors.inspect}") unless lego_entity.save
    end
  end

  def sb_data_from_diff_by_operation(operation, diff_data)
    operation.eql?(OPERATION_MODIFIED) ? diff_data[:sandbox_data] : diff_data
  end

  def prod_bo_id_from_import_data_by_sb_bo_id(sb_bo_id)
    prod_bo_id = @_bo_id_field_mgrtn_import_data.dig(BUSINESS_OBJECT_MODEL_SYM, sb_bo_id.to_i)
    return sb_bo_id if prod_bo_id.blank?
    prod_bo_id
  end

  def rec_disp_id_from_mapper(sb_bo_id, sb_lego_record)
    rec_disp_id = @bo_record_display_id_mapper&.dig(sb_bo_id.to_i, sb_lego_record[:bo_display_id])
    return sb_lego_record[:bo_display_id] if rec_disp_id.blank?
    rec_disp_id
  end

  def update_bo_lookup_val_in_record?(sb_bo_id, field_name, field_val)
    return false if field_val.nil?
    bo_lookup_mapping = fetch_bo_lookup_mapping(sb_bo_id)
    @bo_record_mod_mapper&.dig(sb_bo_id, field_name).eql?(OBJECT_RECORDS_MODEL_SYM) &&
      bo_lookup_mapping.key?(field_name) &&
      @bo_record_display_id_mapper&.dig(bo_lookup_mapping[field_name], field_val.to_i).present?
  end

  def fetch_bo_lookup_mapping(sb_bo_id)
    @_bo_lookup_mapping ||= {}
    @_bo_lookup_mapping[sb_bo_id.to_i] ||= bo_id_to_field_mapping_data(sb_bo_id.to_i)
  end

  def bo_id_to_field_mapping_data(sb_bo_id)
    return mapping_for_new_or_modified_entity(sb_bo_id) if entity_modified_or_added_in_sandbox?(sb_bo_id)
    mapping_for_new_records_in_unchanged_entity(sb_bo_id)
  end

  def mapping_for_new_or_modified_entity(sb_bo_id)
    (modified_or_added_entity_fields_data(sb_bo_id) || []).each_with_object({}) do |sb_field, bo_id_by_field_name|
      if bo_lookup_field?(sb_field)
        bo_id_by_field_name[sb_field[:name].to_sym] = sb_field.dig(:field_options, :custom_object_id).to_i
      end
    end
  end

  # object is NOT modified/added in sandbox account.
  # So fetch bo_lookup_mapping from prod account. sb_bo_id is same as prod_bo_id
  # scenario:
  #   no changes made in this particular custom_object(sb_bo_id) in sanbox.
  #   But new records are added in this particular custom_object(sb_bo_id) in sanbox.
  def mapping_for_new_records_in_unchanged_entity(prod_bo_id)
    prod_lego_entity = load_entity(
      prod_entity_id_by_bo_id(prod_bo_id)
    )
    prod_lego_entity.fields.each_with_object({}) do |field, bo_id_by_field_name|
      if bo_lookup_lego_field?(field)
        bo_id_by_field_name[field.name.to_sym] = field.field_options['custom_object_id'].to_i
      end
    end
  end

  def entity_modified_or_added_in_sandbox?(sb_bo_id)
    file_name_symbol = "#{sb_bo_id}.txt".to_sym
    diff_data_by_operation_and_file_name(OPERATION_ADDED, file_name_symbol).present? ||
      diff_data_by_operation_and_file_name(OPERATION_MODIFIED, file_name_symbol).present?
  end

  def modified_or_added_entity_fields_data(sb_bo_id)
    file_name_symbol = "#{sb_bo_id}.txt".to_sym
    diff_data_by_operation_and_file_name(OPERATION_ADDED, file_name_symbol)&.dig(:fields) ||
      diff_data_by_operation_and_file_name(OPERATION_MODIFIED, file_name_symbol)&.dig(:sandbox_data, :fields)
  end

  def diff_data_by_operation_and_file_name(operation, file_name)
    @_bo_id_field_mgrtn_diff_data.dig(BUSINESS_OBEJCT_UNDERSCORE, operation, file_name)
  end

  def fetch_bo_lookup_list(lego_entity)
    (lego_entity[:fields] || []).each_with_object([]) do |field, lookup_list|
      lookup_list << field[:name] if bo_lookup_field?(field)
    end
  end

  def bo_lookup_field?(field)
    (field[:type].eql?(FIELD_TYPES[:auto_complete]) || field[:type].eql?(FIELD_TYPES[:relationship])) &&
      field.dig(:field_options, :field_type).to_i.eql?(FIELD_OPTIONS_FIELD_TYPE[:auto_complete]) &&
      field.dig(:field_options, :source_id).to_i.eql?(LOOKUP_ID_BY_NAME[:custom_object])
  end

  def bo_lookup_lego_field?(lego_field)
    (lego_field.type.eql?(FIELD_TYPES[:auto_complete]) || lego_field.type.eql?(FIELD_TYPES[:relationship])) &&
      lego_field.field_options['field_type'].to_i.eql?(FIELD_OPTIONS_FIELD_TYPE[:auto_complete]) &&
      lego_field.field_options['source_id'].to_i.eql?(LOOKUP_ID_BY_NAME[:custom_object])
  end

  def transformed_bo_id_by_field_from_import_data(field)
    @_bo_id_field_mgrtn_import_data.dig(BUSINESS_OBJECT_MODEL_SYM, field.field_options['custom_object_id'].to_i)
  end

  def prod_bo_id_by_operation(file_name, operation)
    return prod_bo_id_from_import_data_by_file_name(file_name) if operation.eql?(OPERATION_ADDED)
    prod_bo_id_from_file_name(file_name)
  end

  def prod_bo_id_from_file_name(file_name)
    get_id_from_file(file_name.to_s)
  end

  def sandbox_bo_id_from_file_name(file_name)
    get_parent_id_from_file(file_name.to_s)
  end

  def prod_bo_id_from_import_data_by_file_name(file_name)
    @_bo_id_field_mgrtn_import_data.dig(BUSINESS_OBJECT_MODEL_SYM, prod_bo_id_from_file_name(file_name).to_i)
  end

  def prod_bo_by_id(prod_bo_id)
    @_prod_bo_by_entity_id ||= {}
    @_prod_bo_by_entity_id[prod_bo_id] ||= Account.current.business_objects.find_by(id: prod_bo_id)
  end

  def prod_entity_id_by_bo_id(prod_bo_id)
    prod_bo_by_id(prod_bo_id)&.lego_entity_id
  end
    end
  end
end
