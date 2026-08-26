# frozen_string_literal: true

class LegoRecordStore
  include Itil::BoLegoHelper
  include Itil::BusinessObject::BoConstants
  attr_reader :entities, :records, :metadata

  def initialize
    @enabled = false
    @entities = {}
    @records = {}
    @metadata = {
      created_at: Time.current,
      stats: {
        entities: 0,
        records: 0,
        store_entity_calls: 0,
        build_record_calls: 0,
        fetch_entity_calls: 0,
        fetch_record_calls: 0,
        where_calls: 0
      }
    }
  end

  def enable_local!
    @enabled = true
    self
  end

  def enabled?
    @enabled
  end

  def clear!
    @entities = {}
    @records = {}
  end
  def store_entity(entity_id:, name:, fields: [], **attributes)
    entity_id = entity_id.to_s
    raise StandardError, "Entity #{entity_id} already exists. Use overwrite: true to replace." if @entities.key?(entity_id) && !attributes[:overwrite]
    entity = dummy_lego_entity_data(
      id: entity_id.to_i,
      name: name,
      fields: fields,
      **attributes.except(:overwrite)
    ).with_indifferent_access

    @entities[entity_id] = entity
    Rails.logger.debug "[LegoRecordStore] Stored entity: #{entity_id} (#{name}) with #{fields.size} fields (call ##{@metadata[:stats][:store_entity_calls]})"
    entity
  end

  def find_entity(entity_id, raise_error: false)
    entity_id = entity_id.to_s
    entity = @entities[entity_id]
    Rails.logger.warn "[LegoRecordStore] Entity #{entity_id} NOT FOUND! Available entities: #{@entities.keys.inspect}" if entity.nil?
    entity
  end

  def delete_entity(entity_id)
    entity_id = entity_id.to_s
    @records.delete_if { |key, _| key.start_with?("#{entity_id}_") }
    @entities.delete(entity_id)
    Rails.logger.debug "[LegoRecordStore] Deleted entity: #{entity_id}"
  end

  def store_record(entity_id:, display_id:, data: {}, **attributes)
    entity_id = entity_id.to_s
    display_id = display_id.to_s
    key = "#{entity_id}_#{display_id}"
    unless @entities.key?(entity_id)
      Rails.logger.warn "[LegoRecordStore] Entity #{entity_id} not found, creating placeholder"
      store_entity(entity_id: entity_id, name: "Entity_#{entity_id}")
    end

    raise StandardError, "Record #{key} already exists. Use overwrite: true to replace." if @records.key?(key) && !attributes[:overwrite]

    record = {
      id: "#{entity_id}_#{display_id}",
      entity_id: entity_id.to_i,
      display_id: display_id.to_i,
      data: data,
      created_at: Time.current.iso8601,
      updated_at: Time.current.iso8601
    }.merge(attributes.except(:overwrite))

    @records[key] = record
    record
  end

  def find_record(entity_id:, display_id:, raise_error: false)
    entity_id = entity_id.to_s
    display_id = display_id.to_s
    key = "#{entity_id}_#{display_id}"
    record = @records[key]
    raise StandardError, "Record #{key} not found in store" if record.nil? && raise_error
    record
  end

  def find_records_for_entity(entity_id)
    entity_id = entity_id.to_s
    @records.select { |key, _| key.start_with?("#{entity_id}_") }.values
  end

  def query_records(entity_id:, conditions: {})
    entity_id = entity_id.to_s
    records = find_records_for_entity(entity_id)
    return records if conditions.empty?

    filtered = records.select do |record|
      conditions.all? do |key, value|
        record[:data][key] == value || record[:data][key.to_s] == value
      end
    end
    filtered
  end

  def delete_record(entity_id:, display_id:)
    entity_id = entity_id.to_s
    display_id = display_id.to_s
    key = "#{entity_id}_#{display_id}"
    @records.delete(key)
    true
  end

  def build_entity(entity_id:, name:, fields: [], **options)
    store_entity(entity_id: entity_id, name: name, fields: fields, **options)
  end

  def build_entity_with_meta_fields(entity_id:, name:, custom_fields: [], **options)
    meta_fields = [
      build_number_field('bo_display_id', label: 'Record ID', hint: "#{name}::bo_display_id", position: 1, visible: false),
      build_date_field('bo_created_at', label: 'Created At', hint: "#{name}::bo_created_at", position: 2, date_time: true, editable: false, visible: false),
      build_date_field('bo_updated_at', label: 'Updated At', hint: "#{name}::bo_updated_at", position: 3, date_time: true, visible: false),
      build_lookup_field('bo_created_by', source_type: :agent, label: 'Created By', hint: "#{name}::bo_created_by", position: 4, editable: false, visible: false),
      build_lookup_field('bo_updated_by', source_type: :agent, label: 'Updated By', hint: "#{name}::bo_updated_by", position: 5, visible: false),
      build_number_field('bo_attachments_count', label: 'Attachments', hint: "#{name}::bo_attachments_count", position: 6, visible: false)
    ]

    all_fields = meta_fields + custom_fields.map.with_index do |field, idx|
      field.merge(
        position: 6 + idx + 1,
        hint: field[:hint] || "#{name}::#{field[:name]}"
      )
    end

    build_entity(entity_id: entity_id, name: name, fields: all_fields, **options)
  end
  def build_text_field(name, label: nil, **options)
    dummy_entity_field_data(
      name: name,
      label: label || name.titleize,
      type: 'TEXT',
      **options
    ).with_indifferent_access
  end

  def build_number_field(name, label: nil, **options)
    dummy_entity_field_data(
      name: name,
      label: label || name.titleize,
      type: 'NUMBER',
      **options
    ).with_indifferent_access
  end

  def build_date_field(name, label: nil, date_time: false, **options)
    dummy_entity_field_data(
      name: name,
      label: label || name.titleize,
      type: date_time ? 'DATE_TIME' : 'DATE',
      **options
    ).with_indifferent_access
  end

  def build_dropdown_field(name, choices:, field_id: nil, label: nil, **options)
    normalized_choices = choices.is_a?(Array) ?
      choices.map.with_index { |c, i| c.is_a?(Hash) ? c : { 'id' => (i + 1).to_s, 'value' => c } } :
      choices
    resolved_field_id = field_id || rand(10000..99999)

    dummy_entity_field_data(
      name: name,
      label: label || name.titleize,
      type: 'DROPDOWN',
      choices: normalized_choices,
      field_options: {
        'field_type' => '2',
        'source_id' => '0',
        'field_id' => resolved_field_id.to_s
      },
      **options
    ).with_indifferent_access
  end

  def build_lookup_field(name, source_type:, label: nil, **options)
    source_id = LOOKUP_ID_BY_NAME[source_type]&.to_s

    unless source_id
      legacy_mapping = { owner: '2', requester: '1', agent: '2' }
      source_id = legacy_mapping[source_type] || '1'
      Rails.logger.warn "[LegoRecordStore] Unknown source_type: #{source_type}, using #{source_id}"
    end

    dummy_entity_field_data(
      name: name,
      label: label || name.titleize,
      type: 'AUTO_COMPLETE',
      field_options: {
        'field_type' => '1',
        'source_id' => source_id
      },
      **options
    ).with_indifferent_access
  end

  def build_nested_field(name, parent_choices:, child_fields:, field_id: nil, label: nil, **options)
    normalized_choices = parent_choices.is_a?(Array) ?
      parent_choices.map.with_index { |c, i| c.is_a?(Hash) ? c : { 'id' => (i + 1).to_s, 'value' => c } } :
      parent_choices
    resolved_field_id = field_id || rand(10000..99999)

    dummy_entity_field_data(
      name: name,
      label: label || name.titleize,
      type: 'AUTO_COMPLETE',
      choices: normalized_choices,
      fields: child_fields,
      field_options: {
        'field_type' => '4',
        'source_id' => '0',
        'field_id' => resolved_field_id.to_s
      },
      **options
    ).with_indifferent_access
  end
  def build_record(entity_id:, display_id:, data: {}, **options)
    @metadata[:stats][:build_record_calls] += 1
    enriched_data = {
      'bo_display_id' => display_id.to_s,
      'bo_created_at' => (options[:created_at] || Time.current).to_s,
      'bo_updated_at' => (options[:updated_at] || Time.current).to_s,
      'bo_created_by' => (options[:created_by] || '1').to_s,
      'bo_updated_by' => (options[:updated_by] || '1').to_s,
      'bo_attachments_count' => (options[:attachments_count] || 0).to_s
    }.merge(data.stringify_keys)

    record_data = dummy_entity_records_data(
      entity_id: entity_id,
      id: display_id,
      data: enriched_data
    ).with_indifferent_access

    key = "#{entity_id}_#{display_id}"
    @records[key] = record_data
    @metadata[:stats][:records] = @records.size

    Rails.logger.debug "[LegoRecordStore] ✓ Stored record: #{key} (call ##{@metadata[:stats][:build_record_calls]})"
    record_data
  end

  def bulk_build_records(entity_id:, records: [])
    idx = 0
    while idx < records.length
      record_data = records[idx]
      build_record(
        entity_id: entity_id,
        display_id: idx + 1,
        data: record_data
      )
      idx += 1
    end
  end

  def build_locations_entity(entity_id: 100)
    build_entity_with_meta_fields(
      entity_id: entity_id,
      name: 'Locations',
      custom_fields: [
        build_number_field('location_id', label: 'Location ID'),
        build_text_field('name', label: 'Location Name'),
        build_text_field('city', label: 'City'),
        build_dropdown_field('priority_level',
          choices: %w[low normal high],
          label: 'Priority Level',
          field_id: 1001
        ),
        build_text_field('region', label: 'Region'),
        build_text_field('address', label: 'Address'),
        build_text_field('country', label: 'Country')
      ]
    )
  end

  def build_service_item_approvals_entity(entity_id: 101)
    build_entity_with_meta_fields(
      entity_id: entity_id,
      name: 'Service Item Approvals',
      custom_fields: [
        build_lookup_field('item_name', source_type: :service_item),
        build_lookup_field('approver', source_type: :requester),
        build_text_field('vendor_information'),
        build_lookup_field('agent_group', source_type: :group),
        build_nested_field(
          'category',
          parent_choices: %w[Hardware Software Services],
          child_fields: [
            build_text_field('category_dd1'),
            build_text_field('category_dd2'),
            build_text_field('category_dd3')
          ],
          field_id: 1101
        )
      ]
    )
  end

  private

  def default_field_options
    {
      required: false,
      editable: true,
      visible: true,
      deleted: false,
      filterable: true,
      searchable: true,
      position: 0
    }
  end
end
