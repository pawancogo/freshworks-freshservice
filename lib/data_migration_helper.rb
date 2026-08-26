# frozen_string_literal: true
module DataMigrationHelper
  include Task::FilterConstants
  include Ticket::TicketFieldsHelper

  def validate_ticket_fields
    source_ticket_fields = @source_workspace.all_ticket_custom_fields
    target_ticket_fields = @target_workspace.all_ticket_custom_fields
    return { ticket_fields: [], ticket_fields_diff: [] } if source_ticket_fields.blank? && target_ticket_fields.blank?
    field_label_changes = get_field_label_changes(source_ticket_fields, target_ticket_fields.index_by(&:api_name))
    missing_fields = compare_fields_with_fallback(source_ticket_fields, target_ticket_fields)
    dynamic_section = fetch_ticket_dynamic_section_fields(source_ticket_fields, target_ticket_fields).flatten
    { ticket_fields: missing_fields.map(&:label).concat(dynamic_section).uniq, ticket_fields_diff: field_label_changes }
  end

  def fetch_ticket_dynamic_section_fields(source_ticket_fields, target_ticket_fields)
    source_field_ids = fetch_ticket_ds_present_ids(source_ticket_fields)
    target_field_ids = fetch_ticket_ds_present_ids(target_ticket_fields)
    sf_dynamic_sections = fetch_dynamic_sections(source_field_ids)
    tf_dynamic_sections = fetch_dynamic_sections(target_field_ids)
    check_mismatch_field_choices(sf_dynamic_sections, tf_dynamic_sections)
  end

  # this method return all the ticket fields which has dynamic sections configured under that by checking (section_present = true)
  def fetch_ticket_ds_present_ids(ticket_fields)
    ticket_fields.select do |field| field.respond_to?(:field_type) && field.field_type != 'nested_field' &&
    field.respond_to?(:field_options) && !field.field_options.nil? && field.field_options['section_present'] end.map { |field| field.id }
  end

  # this method returns the dynamic sections hashes for the given ticket field ids
  def fetch_dynamic_sections(field_ids)
    dynamic_sections = []
    field_ids.each do |field_id|
      sections = Account.current.ticket_sections.includes(:section_fields, :section_picklist_mappings).select { |section| section.field_id == field_id }
      dynamic_sections.push(map_ticket_section_data(sections))
    end
    dynamic_sections.flatten
  end

  # this method returns the sectionFields object, sectionChoiceLabel for the given section.
  def map_ticket_section_data(sections)
    sections.map do |section|
      {
        sectionFields: section.section_fields.map { |field| Account.current.ticket_fields_from_cache.detect { |tf| tf.id == field.base_field_id } },
        sectionChoice: section.section_picklist_mappings.map { |mapping| find_ticket_field_section_choices(mapping.picklist_id)&.value },
        api_name: section.api_name,
        label: section.label

      }
    end
  end

  # this method returns the choices picklist object for the given picklist id
  def find_ticket_field_section_choices(picklist_id)
    Account.current.ticket_picklist_data_from_cache.values.flatten.find { |choice| choice.id == picklist_id }
  end

  # This method returns list of missing fields in target workspace only for catalog items that match in source workspace and target workspace
  def validate_sr_fields
    missing_fields, ci_name_changes = [], []
    total_item_ids = permissible_tickets.distinct.pluck(:item_id)
    total_item_ids.each_slice(20) do |item_ids|
      source_catalog_items = fetch_catalog_items(@source_workspace).where(id: item_ids)

      # get target catalog items with api match
      target_ci_api_match = fetch_catalog_items(@target_workspace).where(api_name: source_catalog_items.pluck(:api_name))

      # get a list of source catalog items without a match by api name
      target_ci_api_indexed = target_ci_api_match.index_by(&:api_name)
      remaining_source_ci = source_catalog_items.reject { |ci| target_ci_api_indexed[ci.api_name].present? }

      # get name match target ci which doesn't match with api_name
      target_ci_name_match = ci_name_match(remaining_source_ci)

      api_match_missing_cf, api_match_cf_name_change, missing_choices_field = catalog_item_changes(source_catalog_items - remaining_source_ci, target_ci_api_match, true)
      name_match_missing_cf, name_match_cf_name_change = catalog_item_changes(remaining_source_ci, target_ci_name_match)
      missing_fields.concat(api_match_missing_cf, name_match_missing_cf, missing_choices_field ? missing_choices_field.flatten : [])
      ci_name_changes.concat(api_match_cf_name_change, name_match_cf_name_change)
    end
    { sr_fields: missing_fields.uniq, service_item_diff: ci_name_changes }
  end

  def misc_data_fields
    {
      incident_not_enabled: !@target_workspace.incident_enabled?,
      destination_incident_type: @target_workspace.request_ticket_type.value
    }
  end

  # This method returns the target ci name match considering category
  def ci_name_match(source_catalog_items)
    not_matched_target_ci = []
    target_ci_name_match = fetch_catalog_items(@target_workspace).where(name: source_catalog_items.pluck(:name))
    target_ci_multi_category = target_ci_name_match.group_by(&:name).select { |_item_name, categories| categories.size > 1 }
    if target_ci_multi_category.present?
      # get source catalog item grouped by name and having array for category name
      source_ci_name_grouped = source_catalog_items.group_by(&:name).transform_values { |ci| ci.map { |each_ci| each_ci.category_name } }
      # check each target catalog item if the category is not matched with the source with same name
      target_ci_multi_category.each do |name, cis|
        source_ci_match = source_ci_name_grouped[name]
        rejected_cis = cis.reject { |ci| source_ci_match.include?(ci.category_name) }
        not_matched_target_ci.concat(rejected_cis)
      end
    end
    target_ci_name_match - not_matched_target_ci
  end

  # This method returns the missing fields and name changes
  def catalog_item_changes(source_catalog_items, target_catalog_items, api_match = false)
    ci_name_changes, missing_fields, df_missing_choices = [], [], []
    return [missing_fields, ci_name_changes] if source_catalog_items.blank? || target_catalog_items.blank?
    target_ci_indexed = api_match ? target_catalog_items.index_by(&:api_name) : target_catalog_items.index_by(&:name)
    source_catalog_items.each do |source_ci|
      target_ci = api_match ? target_ci_indexed[source_ci.api_name] : target_ci_indexed[source_ci.name]
      next if target_ci.blank? || (source_ci.loaned? != target_ci.loaned?)
      source_ci_name_changes, source_missed_cf, df_mismatch_choices = ci_field_diff(source_ci, target_ci, api_match)
      df_missing_choices.concat(df_mismatch_choices) if df_mismatch_choices.present?
      ci_name_changes << source_ci_name_changes if source_ci_name_changes.present?
      missing_fields.concat(source_missed_cf)
    end
    [missing_fields, ci_name_changes, df_missing_choices]
  end

  # This method returns the catalog item name changes, custom field name changes and the missing custom fields of each catalog item
  def ci_field_diff(source_ci, target_ci, ci_api_match)
    name_changes = {}
    source_fields = source_ci.custom_fields
    target_fields = target_ci.custom_fields
    field_label_changes = get_field_label_changes(source_fields, target_fields.index_by(&:api_name))
    name_changes = sr_diff(source_ci, target_ci, field_label_changes) if field_label_changes.present? || (ci_api_match && (source_ci.name != target_ci.name))
    source_missing_fields = compare_fields_with_fallback(source_fields, target_fields)
    source_ds_missing_fields = get_ds_choices_mismatch(source_fields, target_fields).flatten
    ds_missing_fields = source_ds_missing_fields.present? ? source_ds_missing_fields.map { |field_label| "#{@source_workspace.name} / #{source_ci.category_name} / #{source_ci.name} / #{field_label}" } : []
    missing_fields = source_missing_fields.present? ? source_missing_fields.map { |field| "#{@source_workspace.name} / #{source_ci.category_name} / #{source_ci.name} / #{field.label}" } : []
    [name_changes, missing_fields, ds_missing_fields]
  end

  # this method return the choices mismatch sectionFields in source and target dynamic sections.
  def get_ds_choices_mismatch(source_fields, target_fields)
    source_field_options = source_fields.collect do |field|
      {
        field_options: field.field_options,
        api_name: field.api_name,
        label: field.label
      }
    end
    target_field_options = target_fields.collect do |field|
      {
        field_options: field.field_options,
        api_name: field.api_name,
        label: field.label
      }
    end
    sf_section_info = parse_section_info(source_field_options)
    tf_section_info = parse_section_info(target_field_options)
    source_arr, target_arr = [], []
    sf_dynamic_sections = map_ci_fields_and_choices(sf_section_info, source_arr, source_fields)
    tf_dynamic_sections = map_ci_fields_and_choices(tf_section_info, target_arr, target_fields)
    check_mismatch_field_choices(sf_dynamic_sections, tf_dynamic_sections)
  end

  # the hash with sectionFields and sectionChoices collecting from sectionInfo,apiname,label  in dynamic fields
  def parse_section_info(field_options)
    field_options.flat_map do |info|
      section_info = JSON.parse(info[:field_options]['section_info'] || '[]').compact
      section_info.map do |field|
        {
          sectionFields: field['sectionFields'],
          sectionChoices: field['sectionChoices'],
          api_name: info[:api_name],
          label: info[:label]
        }
      end
    end
  end
  # this method constructs the hash with sectionFieldsLabel, sectionChoice object im_api_name and returns the array.
  def map_ci_fields_and_choices(section_info, arr, fields)
    section_info.each do |section_field|
      hash = {}
      hash[:sectionFields] = section_field[:sectionFields].map { |field_id| fields.find { |field| field.id == field_id } }
      hash[:sectionChoice] = section_field[:sectionChoices]
      hash[:api_name] = section_field[:api_name]
      hash[:label] = section_field[:label]

      arr << hash
    end
    arr
  end

  # this method returns the arr, that contains sectionFields which fields are matching but choices not match in source and target ws
  def check_mismatch_field_choices(sf_dynamic_sections, tf_dynamic_sections)
    arr = []
    sf_dynamic_sections.map do |source_hash|
      source_section_fields = source_hash[:sectionFields].compact
      matching_target = tf_dynamic_sections.find do |target_hash|
        source_hash[:sectionChoice].sort == target_hash[:sectionChoice].sort &&
          ( source_hash[:label] == target_hash[:label] || source_hash[:api_name] == target_hash[:api_name])
      end
      arr << source_section_fields.collect(&:label) and next unless matching_target
      missing_fields = check_field_match(source_section_fields, matching_target[:sectionFields])
      arr << missing_fields.collect(&:label) unless missing_fields.empty?
    end
    arr
  end

  # Method to compare fields with fallback for api_name and label
  def check_field_match(source_sec_fields, target_sec_fields)
    missing_fields = []
    source_sec_fields.each do |source_field|
      missing_fields << source_field unless target_sec_fields.any? { |target_field| source_field.api_name == target_field.api_name || source_field.label == target_field.label }
    end
    missing_fields
  end

  # This method compares source and target catalog item custom fields and returns the missing fields
  def compare_fields_with_fallback(source_fields, target_fields)
    api_name_not_matched_fields = compare_fields(source_fields, target_fields.index_by(&:api_name), true)
    remaining_target_fields = compare_fields(target_fields, (source_fields - api_name_not_matched_fields).index_by(&:api_name), true)
    api_name_not_matched_fields.present? ? compare_fields(api_name_not_matched_fields, remaining_target_fields.index_by(&:label)) : []
  end

  # This method returns source fields that do not match in the list of target fields based on conditions - field label, field_type and additional meta data for datetime/date_only, lookup
  def compare_fields(source_fields, target_fields, api_match = false)
    source_fields.reject do |source_field|
      target_field = api_match ? target_fields[source_field.api_name] : target_fields[source_field.label]
      source_field.try(:content_field?) || target_field && match_meta_data(source_field, target_field)
    end
  end

  def match_meta_data(source_field, target_field)
    return false if source_field.field_type != target_field.field_type
    return false unless source_field.try(:date_only?) == target_field.try(:date_only?)
    if source_field.try(:all_lookup_field?)
      return source_field.data_source == target_field.data_source unless source_field.data_source.to_s.starts_with?('bo_')
    end
    true
  end

  # This method returns the label changes of given source and target fields if there is a label change
  def get_field_label_changes(source_fields, target_fields)
    label_changes = []
    source_fields.each do |source_field|
      next if source_field.try(:content_field?)
      target_field = target_fields[source_field.api_name]
      is_type_match = target_field.present? && match_meta_data(source_field, target_field)
      label_changes << { old_name: source_field.label, new_name: target_field.label } if is_type_match && (source_field.label != target_field.label)
    end
    label_changes
  end

  def sr_diff(source_ci, target_ci, label_changes)
    {
      category_name: source_ci.category_name,
      old_name: source_ci.name,
      new_name: target_ci.name,
      field_diff: label_changes
    }
  end

  def fetch_catalog_items(workspace)
    workspace.catalog_items.active.includes(:category)
  end

  def permissible_tickets
    Account.current.tickets.permissible(User.current).where(where_conditions).joins(join_conditions)
  end

  def where_conditions
    @where_conditions ||= begin
                            @index_filter = Account.current.ticket_filters.new(Helpdesk::Filters::CustomTicketFilter::MODEL_NAME).deserialize_from_params({data_hash: params[cname][:filter]})
                            sql_conditions = @index_filter.sql_conditions
                            add_triggered_date_condition(sql_conditions)
                            sql_conditions
                          end
  end

  def add_triggered_date_condition(sql_conditions)
    sql_conditions[0].concat('and helpdesk_tickets.updated_at <= ?')
    sql_conditions.push(Time.zone.parse(params[cname][:triggered_at]))
  end

  def join_conditions
    all_joins = @index_filter.get_joins(where_conditions)
    all_joins[0].concat(@index_filter.requested_items_join)
  end

  def task_common_ff(task_common_ff_names)
    taskable_type = { label: 'Parent Type', name: 'taskable_type', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, choices: parent_mapping_id_by_key.except(101) }
    task_filtered_params = FormService::ItTaskFields.default_field_params.select { |field| task_common_ff_names.include?(field[:name]) } << taskable_type
    task_filtered_params.each do |field|
      field[:label] = 'Agent' if field[:name] == 'owner_id'
      field[:label] = 'Due by' if field[:name] == 'due_date'
      field[:field_type] = 'default' if field.delete(:default)
      field[:dom_type] = Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN.key(field.delete(:type)).to_s.gsub('custom_', '')
      if Account.current.restrict_open_mig?
        (field[:name] == 'status') ? field[:choices] = format_status_choices(field[:choices].select { |choice| choice[:value] == 'Completed' }) : field[:choices] ||= {}
      else
        (field[:name] == 'status') ? field[:choices] = format_status_choices(field[:choices]) : field[:choices] ||= {}
      end
    end
  end

  def format_status_choices(choices)
    choices.each_with_object({}) { |choice, hash| hash[choice[:id]] = choice[:value] }
  end
end
