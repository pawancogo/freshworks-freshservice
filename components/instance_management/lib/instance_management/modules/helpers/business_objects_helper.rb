# frozen_string_literal: true
# rubocop:disable all
# :nocov:
module InstanceManagement
  module Modules
    module Helpers
      module BusinessObjectsHelper
        include Itil::BusinessObject::BoConstants
        include Itil::BusinessObject::LegoUtil
        CO_RECORDS_EXPORT_PATH_LOCAL = "#{Rails.root}/tmp/co_records_export/"
        CO_RECORDS_EXPORT_PATH_CLOUD = "co_records_export/%{src_account_id}_%{trg_account_id}/%{workspace_api_name}/%{api_name}"
        CO_RECORDS_IMPORT_PATH_LOCAL = "#{Rails.root}/tmp/co_records_import/"
        CSV_UPSERT_HEADERS = ['SNID', 'Record_ID']
        UPSERT_CSV_MAX_RECORDS = 25000

        def bo_fields_meta(business_object)
          lego_fields = business_object.lego_fields
          dr_meta = {}

          lego_fields.each do |lego_field|
            dr_meta[lego_field.name.to_sym] = fetch_lego_field_meta(lego_field, business_object)
            lego_field.fields.each do |nested_field|
              dr_meta[nested_field.name.to_sym] = dr_meta[lego_field.name.to_sym].deep_dup
              dr_meta[nested_field.name.to_sym][:nested_field] = true
              if dr_meta[lego_field.name.to_sym][:item_field]
                dr_meta[nested_field.name.to_sym][:field_id] = fetch_depedent_field_id(dr_meta[lego_field.name.to_sym], nested_field)
              else
                level = nested_field.name.split('_').last[-1].to_i
                level_info = { 1 => :level_one, 2 => :level_two, 3 => :level_three }
                dr_meta[lego_field.name.to_sym][level_info[level]] = nested_field.name
              end
            end
            dr_meta[lego_field.name.to_sym][:skip] = true if lego_field.fields.present?
          end

          dr_meta
        end

        def fetch_lego_field_meta(field, business_object = nil)
          meta = {}
          meta[:number] = field.type.eql?(Lego::Constants::FIELD_TYPES[:number])
          return meta if field.field_options.blank?

          if field.field_options.dig('source_id').to_i.eql?(DD_SOURCE_ID_BY_NAME[:service_item]) &&
          !field.field_options.dig('field_type').to_i.eql?(FIELD_OPTIONS_FIELD_TYPE[:auto_complete])
            return meta.merge!({
              mod: 'Catalog::Item',
              item_id: field.field_options.dig('catalog_item_id'),
              field_id: field.field_options.dig('field_id'),
              item_field: true
            })
          end

          case field.field_options.dig('field_type').to_i
          when FIELD_OPTIONS_FIELD_TYPE[:auto_complete]
            meta.merge!({ mod: LOOKUP_MOD_BY_ID[field.field_options.dig('source_id').to_i], reader_name: LOOKUP_READER_NAME_BY_ID[field.field_options.dig('source_id').to_i] })
          when FIELD_OPTIONS_FIELD_TYPE[:drop_down], FIELD_OPTIONS_FIELD_TYPE[:dependent_dd]
            meta.merge!({ mod: DD_CHOICE_MOD_BY_ID[field.field_options.dig('source_id').to_i], fetch_by: :display_id })
            unless meta[:mod].eql?('ContactFieldChoice')
              if field.field_options.dig('source_id').to_i.eql?(DD_SOURCE_ID_BY_NAME[:service_catalog_shared_fields]) && business_object.present?
                field_id_from_options = field.field_options.dig('field_id').to_s
                shared_field = field_id_from_options.present? ? ServiceCatalog::ReferenceForm.find_shared_field(field_id_from_options, workspace: business_object.workspace) : nil

                if shared_field.present?
                  meta[:model_class] = 'ServiceCatalog::ReferenceFormField'
                  meta[:field_id] = field_id_from_options
                  meta[:field_type] = shared_field.field_type
                end
                # When find_shared_field returns blank we do not fall back to CustomFormField/TicketField:
                # field_id for service_catalog_shared_fields refers to ReferenceFormField; populating meta from another model would be incorrect.
              else
                model_class = meta[:mod].eql?('Helpdesk::PicklistValue') ? Helpdesk::TicketField : Itil::CustomFormField
                model_field = model_class.find_by(account_id: Account.current.id, id: field.field_options.dig('field_id').to_i)

                unless model_field.blank?
                  meta = fetch_field_meta(model_field, meta)
                  meta[:field_type] = model_field.field_type
                  meta[:model_class] = model_field.is_a?(Helpdesk::TicketField) ? model_class.name : model_field.type
                  meta[:field_id] = model_field.id
                end
              end
            end
          when FIELD_OPTIONS_FIELD_TYPE[:category_dep_dd]
            meta.merge!({ mod: 'Itil::SharedPicklistValue', fetch_by: :display_id })
          end

          meta = {} if meta[:mod].eql?('Lego::LegoRecord')
          meta[:number] = field.type.eql?(Lego::Constants::FIELD_TYPES[:number])

          meta
        end

        def fetch_field_meta(field, meta)
          return meta if field.blank?

          case field.field_type
          when 'default_status'
            {
              mod: field.is_a?(Helpdesk::TicketField) ? 'Helpdesk::TicketStatus' : 'Itil::Status',
              fetch_by: :status_id 
            }
          when 'default_source'
            { mod: 'Helpdesk::TicketSource', fetch_by: :choice_id }
          when 'default_ticket_type'
            { mod: 'Helpdesk::PicklistValue' }
          else
            field.picklist_values.blank? ? {} : meta
          end
        end

        def fetch_depedent_field_id(item_info, lego_nested_field)
          Rails.logger.info "item_info: #{item_info.inspect}, lego_nested_field: #{lego_nested_field.inspect}"

          level = lego_nested_field.name.split('_').last[-1].to_i
          item = Object.const_get(item_info[:mod]).find_by(id: item_info[:item_id])
          level1_field = item.flat_fields.find { |field| field.id.eql?(item_info[:field_id]) }
          level2_field = (level1_field.fields || []).first
          level3_field = level2_field && (level2_field.fields || []).first

          case level
          when 1
            level1_field.id
          when 2
            level2_field&.id
          when 3
            level3_field&.id
          end
        end

        def find_item_field(field_meta)
          item_id = field_meta[:item_id]
          field_id = field_meta[:field_id]

          item = Account.current.catalog_items.find_by(id: item_id)
          return if item.blank?

          item.flat_fields.find { |field| field.id.eql?(field_meta[:field_id]) }
        end

        # Resolve the field used for building choice hashes. Only used when meta has :model_class and no :item_field
        # (item_field fields use find_item_field in fetch_api_name_id_mapper instead).
        def resolve_field_for_choices(meta, business_object)
          return nil unless meta.key?(:model_class) && meta[:item_field].blank?

          case meta[:model_class]
          when 'ServiceCatalog::ReferenceFormField'
            ServiceCatalog::ReferenceForm.find_shared_field(meta[:field_id].to_s, workspace: business_object.workspace)
          when 'ServiceCatalog::ReferenceFormFieldChoice'
            # Choice has no picklist_values; we need the parent field. Try find_shared_field first, else find choice and use item_form_field.
            ServiceCatalog::ReferenceForm.find_shared_field(meta[:field_id].to_s, workspace: business_object.workspace) ||
              (Object.const_get(meta[:model_class]).find_by(account_id: Account.current.id, workspace_id: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, business_object.workspace_id], id: meta[:field_id])&.then { |c| c.respond_to?(:item_form_field) ? c.item_form_field : nil })
          else
            Object.const_get(meta[:model_class]).find_by(account_id: Account.current.id, workspace_id: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, business_object.workspace_id], id: meta[:field_id])
          end
        end

        def fetch_lookup_entity_mapper(business_object)
          lego_fields = business_object.lego_fields
          lego_fields.each_with_object({}) do |field, entity_hash|
            entity_hash[field.name.to_sym] = field.related_entity_id if field.type.eql?(FIELD_TYPES[:relationship]) && field.field_options.key?('custom_object_id')
          end
        end

        def fetch_lego_ids(lego_display_ids, lego_entity_id)
          lego_display_ids.compact!
          lookup_records = fetch_paginated_lego_records(lego_entity_id, nil, { bo_display_id: lego_display_ids.uniq, page_size: IM_RECORD_PAGE_SIZE, bo_public_api: true })
          return {} unless lookup_records.is_a?(LegoRecords)
          lookup_records.data.each_with_object({}) { |record, lego_id_hash| lego_id_hash[record.data[:bo_display_id].to_s] = record.id }
        end

        def fetch_lego_display_ids(lego_ids, lego_entity_id)
          lego_ids.compact!
          lookup_records = load_records_by_lego_display_id(lego_entity_id, lego_ids.uniq, ['bo_display_id'])
          return {} unless lookup_records.is_a?(LegoRecords)
          lookup_records.data.each_with_object({}) { |record, display_id_hash| display_id_hash[record.id] = record.data[:bo_display_id].to_s }
        end

        # For dropdown choices that are not AR relations (e.g. ReferenceFormFieldChoice); use key_attr/value_attr for hash keys/values.
        def picklist_values_to_h(collection, key_attr:, value_attr:)
          collection.map { |pv| [pv.public_send(key_attr), pv.public_send(value_attr)] }.to_h
        end

        # ReferenceFormFieldChoice has no picklist_values; nested options come from dependent_ids and field.fields.
        def build_nested_choice_hashes_for_reference_form_field(field, choice_id_attr: :id)
          nested_choice_hashes = { level_one: {}, level_two: {}, level_three: {} }
          return nested_choice_hashes if field.blank? || !field.respond_to?(:picklist_values) || field.picklist_values.blank?
          return nested_choice_hashes unless field.respond_to?(:fields) && field.fields.present?

          level2_field = field.fields.first
          level3_field = level2_field&.fields&.first

          field.picklist_values.each do |pv|
            nested_choice_hashes[:level_one][pv.public_send(choice_id_attr).to_s] = pv.api_name
            dep_ids = pv.respond_to?(:dependent_ids) && pv.dependent_ids.is_a?(Hash) ? pv.dependent_ids.with_indifferent_access['choice'].to_a : []
            next if dep_ids.blank? || level2_field.blank?

            level2_field.choices.select { |c| dep_ids.include?(c.id) }.each do |sub|
              nested_choice_hashes[:level_two][sub.public_send(choice_id_attr).to_s] = sub.api_name
              sub_dep = sub.respond_to?(:dependent_ids) && sub.dependent_ids.is_a?(Hash) ? sub.dependent_ids.with_indifferent_access['choice'].to_a : []
              next if sub_dep.blank? || level3_field.blank?

              level3_field.choices.select { |c| sub_dep.include?(c.id) }.each do |third|
                nested_choice_hashes[:level_three][third.public_send(choice_id_attr).to_s] = third.api_name
              end
            end
          end
          nested_choice_hashes
        end
      end
    end
  end
end
# rubocop:enable all
# :nocov:
