# frozen_string_literal: true
require 'spec_helper'

RSpec.describe PublicBusinessObjectsControllerHelper do
  include Itil::BoLegoHelper

  before do
    @test_instance = Object.new.extend(PublicBusinessObjectsControllerHelper)
    @test_instance.extend(Itil::BusinessObject::Helpers)
    @local_entity = create_test_entity
    allow_any_instance_of(Itil::BusinessObject::DropdownValueResolver).to receive(:valid_dep_dd?).and_return(true)
    allow(@test_instance).to receive(:get_lego_entity).and_return(@local_entity)
  end

  it 'should test valid_dep_dd_values' do
    allow(@test_instance).to receive(:get_lego_entity).and_return(@local_entity)
    val_hash = {'category' => '2'}
    response = @test_instance.safe_send(:valid_dep_dd_values?, val_hash)
    expect(response).to be(true)
  end
  it 'should test valid_lookup_values' do
    allow(@test_instance).to receive(:get_lego_entity).and_return(@local_entity)
    allow(@test_instance).to receive(:params).and_return({ business_object: { data: { 'name_lookup' => '2' }}})
    allow(@test_instance).to receive(:cname).and_return(:business_object)
    val_hash = {'name_lookup' => '2'}
    response = @test_instance.safe_send(:valid_lookup_values?, val_hash)
    expect(response).to be(false)
  end
  it 'should test process_record_response' do
    allow(@test_instance).to receive(:get_lego_entity).and_return(@local_entity)
    val_hash = {'name_lookup' => '2'}
    response = @test_instance.safe_send(:process_record_response, val_hash)
    expect(response.keys).to include('name_lookup')
  end

  it 'should test process_record_response with dropdown values' do
    allow(@test_instance).to receive(:get_lego_entity).and_return(@local_entity)
    val_hash = { 'name_lookup' => '2', 'name_lookup_relationship' => 1, 'name_dropdown' => 'Low' }
    @test_instance.safe_send(:resolve_dropdown_values, val_hash)
  end

  it 'should test valid_lookup_values' do
    allow(@test_instance).to receive(:get_lego_entity).and_return(@local_entity)
    allow_any_instance_of(Itil::BusinessObject::DropdownValueResolver).to receive(:valid_lookup?).and_return(2)
    allow(@test_instance).to receive(:params).and_return({ business_object: { data: { 'name_lookup' => '2' }}})
    allow(@test_instance).to receive(:cname).and_return(:business_object)
    val_hash = {'name_lookup' => '2'}
    response = @test_instance.safe_send(:valid_lookup_values?, val_hash)
    expect(response).to be(true)
  end

  it 'should test process_record_response with relationship field' do
    allow(@test_instance).to receive(:get_lego_entity).and_return(@local_entity)
    update_params = {
          data: {
              "bo_created_at": '2021-12-04',
              "bo_created_by": Faker::Lorem.characters(number: 20),
              "bo_display_id": 2,
              "identity": Faker::Lorem.characters(number: 20),
              "name_lookup_relationship": "_0-2",
              "agents_lookup": 1
          },
        id: 1
      }
    lego_record = Lego::LegoRecord.new({entity_id: @local_entity.id.to_i, data: update_params[:data]})
    allow(Lego::LegoRecord).to receive(:find).and_return(lego_record)
    allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
    val_hash = { 'name_lookup_relationship' => '_0-2', 'agents_lookup' => 1 }
    response = @test_instance.safe_send(:process_record_response, val_hash)
    expect(response['name_lookup_relationship']).to be(2)
    expect(response['agents_lookup']).to be_eql('1')
  end

  it 'should test process_record_response with relationship field negative case' do
    allow(@test_instance).to receive(:get_lego_entity).and_return(@local_entity)
    allow(Lego::LegoRecord).to receive(:find).and_return(false)
    allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
    val_hash = {'name_lookup_relationship' => '_0-2'}
    response = @test_instance.safe_send(:process_record_response, val_hash)
    expect(response['name_lookup_relationship']).to be('_0-2')
  end
  # rubocop:disable  Metrics/AbcSize
  # rubocop:disable Metrics/MethodLength
  def create_test_entity
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )

    identity_field = dummy_entity_field_data(
    name: 'identity',
    label: 'identity',
    type: 'TEXT',
    position: 2
    )
    number_field = dummy_entity_field_data(
      name: 'bo_display_id',
      label: 'Record ID',
      type: 'NUMBER',
      position: 1
    )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      identity_field,
      number_field
    )
    lookup_field = dummy_entity_field_data(
        name: 'name_lookup',
        label: 'name_lookup',
        type: 'AUTO_COMPLETE',
        position: 2,
        field_options: {
          'field_type' => '1',
          'source_id' => '2'
        }
      )
    local_ent_data['fields'].push(lookup_field)
    relationship_field = dummy_entity_field_data(
        name: 'name_lookup_relationship',
        label: 'name_lookup_relationship',
        type: 'RELATIONSHIP',
        related_entity_id: 1,
        relationship_name: 'relationship_lookup',
        child_relationship_name: 'inv_relationship_lookup',
        position: 3,
        field_options: {
          'custom_object_id' => 1,
          'field_type' => '1',
          'source_id' => '-1'
        }
      )
    local_ent_data['fields'].push(relationship_field)
    native_relationship_field = dummy_entity_field_data(
        name: 'agents_lookup',
        label: 'agents_lookup',
        type: 'RELATIONSHIP',
        related_entity_id: 1,
        relationship_name: 'agents_relationship_lookup',
        child_relationship_name: 'inv_agents_relationship_lookup',
        position: 3,
        field_options: {
          'field_type' => '1',
          'source_id' => '3'
        }
      )
    local_ent_data['fields'].push(native_relationship_field)
    dropdown_field = dummy_entity_field_data(
        name: 'name_dropdown',
        label: 'name_dropdown',
        type: 'AUTO_COMPLETE',
        choices: [],
        position: 4,
        field_options: {
          'field_type' => '2',
        }
      )
    local_ent_data['fields'].push(dropdown_field)
    section_field = dummy_entity_field_data(
      name: 'category',
      label: 'category',
      type: 'AUTO_COMPLETE',
      position: 2,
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
    local_ent_data['fields'].push(section_field)
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_entity
  end
  # rubocop:enable  Metrics/AbcSize
  # rubocop:enable Metrics/MethodLength
end
