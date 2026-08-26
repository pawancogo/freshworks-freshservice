# frozen_string_literal: true
module Itil::BoLegoHelper
  # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def dummy_entity_field_data(**overrides)
    {
      'id' => overrides[:id] || SecureRandom.uuid,
      'name' => overrides[:name] || Faker::Lorem.characters(number: 10),
      'label' => overrides[:label] || Faker::Lorem.characters(number: 10),
      'type' => overrides[:type] || 'TEXT',
      'position' => overrides[:position] || 1,
      'required' => overrides[:required] || false,
      'editable' => overrides[:editable] || true,
      'visible' => (overrides[:visible].nil? ? true : overrides[:visible]),
      'deleted' => overrides[:deleted] || false,
      'field_options' => overrides[:field_options] || {},
      'filterable' => overrides[:filterable] || true,
      'searchable' => overrides[:searchable] || false,
      'choices' => overrides[:choices] || [],
      'parent_id' => overrides[:parent_id] || nil,
      'link' => overrides[:link] || nil,
      'placeholder' => overrides[:placeholder] || nil,
      'hint' => overrides[:hint] || nil,
      'fields' => overrides[:fields] || []
    }
  end

  def dummy_lego_entity_data(**overrides)
    prefix = Faker::Number.number(digits: 5)
    {
        'name' => overrides[:name] || "#{Faker::Lorem.characters(number: 5)}_#{prefix}",
        'prefix' => overrides[:prefix] || "#{prefix}",
        'title' => overrides[:title] || Faker::Lorem.characters(number: 10),
        'description' => overrides[:description] || nil,
        'deleted' => overrides[:description] || false,
        'id' => overrides[:id] || Faker::Number.number(digits: 6),
        'form_options' => overrides[:form_options] || {},
        'fields' => overrides[:fields] || []
    }
  end

  def dummy_entity_records_data(**overrides)
    ent_id = overrides[:entity_id] || Faker::Number.number(digits: 6)
    id = overrides[:id] || Faker::Number.number(digits: 2)
    {
      'id' => "#{ent_id}_#{id}",
      'entity_id' => ent_id,
      'data' => overrides[:data] || {}
    }
  end

  def create_test_bo
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    dummy_bo = create_business_object(local_ent_data)
    identity_field = dummy_entity_field_data(name: 'identity', label: 'identity', type: 'TEXT', position: 2)
    number_field = dummy_entity_field_data(name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1)
    dropdown_field = dummy_entity_field_data(name: 'bo_dropdown', label: 'Dropdown', type: 'AUTO_COMPLETE', position: 3, field_options: { field_type: '2' })
    enum_dropdown_field = dummy_entity_field_data(name: 'priority', label: 'Priority', type: 'DROPDOWN', position: 4,
      field_options: { 'source_id' => '0', 'field_id' => Account.current.ticket_fields.detect { |field| field.name.eql?('priority') }.id, field_type: '2' })
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(identity_field, number_field, dropdown_field, enum_dropdown_field, create_dummy_entity_lookup_fields(dummy_bo.id), create_dummy_entity_nested_field)
    local_ent_data['fields'].flatten!
    local_entity = Lego::LegoEntity.new(local_ent_data)
    [dummy_bo, local_entity]
  end

  def create_business_object(local_entity)
    Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_entity['id']
      business_object.title = local_entity['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.workspace_id = local_entity['workspace_id'] if local_entity['workspace_id']
      business_object.save
    end
  end

  def create_dummy_entity_lookup_fields(bo_id)
    lookup_fields = []
    Itil::BusinessObject::BoConstants::LOOKUP_NAME_BY_ID.each do |id, name|
      lookup_fields << dummy_entity_field_data(
        name: "#{name}_lookup",
        label: "#{name}_lookup",
        type: 'AUTO_COMPLETE',
        position: 2,
        field_options: {
          'custom_object_id' => bo_id.to_s,
          'field_type' => '1',
          'source_id' => id.to_s
        }
      )
    end
    lookup_fields
  end

  def create_dummy_entity_nested_field
    dummy_entity_field_data(name: 'category', label: 'category', type: 'AUTO_COMPLETE', position: 2,
      field_options: {
        'field_type' => '4',
        'source_id' => '0',
        'field_id' => '13'
      },
      choices: [
        {'id' => '4',
          'value' => 'choice_1'
        },
        {'id' => '2',
          'value' => 'choice_2'
        }
      ],
      fields: [
        dummy_entity_field_data(
          name: 'category_1',
          label: 'category_1',
          type: 'AUTO_COMPLETE',
          position: 2,
          field_options: {
            'field_type' => 1,
            'source_id' => '13'
          }
        )
      ]
    )
  end

  def lego_entity_object
    entity_field_data = [{name: 'bo_created_by', type: 'AUTO_COMPLETE', field_options: {"field_type": '1', "source_id": '1'}}, {name: 'bo_updated_by', type: 'AUTO_COMPLETE', field_options: {"field_type": '1', "source_id": '1'}}, {name: 'bo_created_at', type: 'DATE_TIME', field_options: {}}, {name: 'bo_updated_at', type: 'DATE_TIME', field_options: {}}, {name: 'bo_display_id', type: 'NUMBER', field_options: {}}, {name: 'text', type: 'TEXT', field_options: {}}, {name: 'para', type: 'PARAGRAPH', field_options: {}}, {name: 'number', type: 'NUMBER', field_options: {}}]
    local_ent_data = dummy_lego_entity_data
    local_ent_data['fields'] = []

    entity_field_data.each do |entity_val|
      entity_val[:field_options].with_indifferent_access
      local_ent_data['fields'].push(dummy_entity_field_data(**entity_val))
    end

    Lego::LegoEntity.new(local_ent_data)
  end

  def record_stub
    local_records_data = [
      dummy_entity_records_data(data: {bo_created_by: '20', bo_display_id: 1, identity: 'identity', para: 'world', bo_updated_at: '2023-01-31T11:20:13.962Z', text: 'hello', bo_updated_by: '20', bo_created_at: '2023-01-31T11:20:13.962Z'})
    ]
    LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_records_data.first['entity_id'].to_i
    )
  end
  # rubocop:enable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
end
