# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe 'Custom Objects Records Clone', type: :helper, instance_management: true do
  include Ticket::TicketFieldsSpecHelper
	include Catalog::ItemHelper
	include TicketHelper

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it 'should export custom object records to s3' do
    allow_any_instance_of(InstanceManagement::Modules::Utils::CoRecordExporter).to receive(:upload_file_to_s3).and_return(true)
    business_object = create_bo_with_all_field_types
    lego_records = create_lego_records(business_object)
    lego_records.each { |record| record.symbolize_keys! }
    allow(Lego::LegoRecord).to receive(:where).and_return(LegoEntityFaker.lego_entity_records(business_object.lego_entity_id, lego_records))
    cloned_lr = lego_records.deep_dup

    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id
    }

    @source_account.make_current
    exporter = InstanceManagement::Modules::Utils::CoRecordExporter.new(params)
    dt_meta = exporter.send(:bo_fields_meta, business_object)
    transformed_lego_records = exporter.send(:transform_lego_records, lego_records, dt_meta, business_object)

    importer = InstanceManagement::Modules::Utils::CoRecordImporter.new(params)
    dr_meta = importer.send(:bo_fields_meta, business_object)
    relationship_entity_hash = importer.send(:fetch_lookup_entity_mapper, business_object)
    resolved_lege_records = importer.send(:resolve_entity_records, dr_meta, transformed_lego_records.deep_dup, business_object, relationship_entity_hash)

    tlr = transformed_lego_records.first
    rlr = resolved_lege_records.first
    alr = cloned_lr.first

    expect(compare_hash(rlr, alr)).to eq(true)
    expect(compare_hash(tlr, alr)).to eq(false)
  end

  it 'should export records to s3' do
    business_object = create_bo_with_all_field_types
    lego_records = create_lego_records(business_object)
    lego_stub_records = LegoEntityFaker.lego_entity_records(business_object.lego_entity_id, lego_records)
    allow(Lego::LegoRecord).to receive(:where).and_return(lego_stub_records)
    allow(Lego::LegoRecord).to receive(:bulk).and_return(lego_stub_records)
    allow_any_instance_of(InstanceManagement::Modules::Utils::CoRecordExporter).to receive(:upload_file_to_s3).and_return(true)
    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id
    }
    @source_account.make_current
    exporter = InstanceManagement::Modules::Utils::CoRecordExporter.new(params)
    exporter.send(:export_records, business_object)
  end

  it 'should export records to s3 return empty lookup fields' do
    business_object = create_bo_with_all_field_types
    lego_records = create_lego_records(business_object)
    lego_stub_records = LegoEntityFaker.lego_entity_records(business_object.lego_entity_id, lego_records)
    allow(Lego::LegoRecord).to receive(:where).and_return(lego_stub_records)
    allow(Lego::LegoRecord).to receive(:bulk).and_return({})
    allow_any_instance_of(InstanceManagement::Modules::Utils::CoRecordExporter).to receive(:upload_file_to_s3).and_return(true)
    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id
    }
    @source_account.make_current
    exporter = InstanceManagement::Modules::Utils::CoRecordExporter.new(params)
    exporter.send(:export_records, business_object)
  end

  it 'should import records to target account' do
    allow_any_instance_of(InstanceManagement::Modules::Utils::CoRecordImporter).to receive(:read_data_from_s3).and_return(true)
    stub_const('InstanceManagement::Modules::Utils::CoRecordImporter::MAX_WAIT_TIME', 1)
    business_object = create_bo_with_all_field_types
    lego_records = create_lego_records(business_object)
    allow(Lego::LegoEntity).to receive(:find).and_return(business_object.lego_entity)
    lego_stub_records = LegoEntityFaker.lego_entity_records(business_object.lego_entity_id, lego_records)
    allow(Lego::LegoRecord).to receive(:where).and_return(lego_stub_records)
    allow_any_instance_of(Catalog::Item).to receive(:flat_fields).and_return({})
    records_file = create_temp_file(lego_records)
    allow(File).to receive(:open).and_return(records_file)
    allow(File).to receive(:read).and_return(lego_records)
    allow(CloudAdapter::Storage).to receive(:store).and_return(true)
    allow(SidekiqWorker).to receive(:enqueue).and_return(Faker::Number.number)
    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id,
      api_name_lego_entiy_hsh: {}
    }
    @source_account.make_current
    allow(@source_account).to receive(:co_lookup_field_type?).and_return(true)
    importer = InstanceManagement::Modules::Utils::CoRecordImporter.new(params)
    allow(importer).to receive(:upsert_job_statuses).and_return(false)
    importer.instance_variable_set('@relationship_fields', { business_object.id => [] })
    importer.send(:execute, @source_account.business_objects.pluck(&:api_name))
  end

  it 'should not import records if redis key is present' do
    allow_any_instance_of(InstanceManagement::Modules::Utils::CoRecordImporter).to receive(:read_data_from_s3).and_return(true)
    business_object = create_bo_with_all_field_types
    lego_records = create_lego_records(business_object)
    allow(BaseRedis).to receive(:smembers).and_return([business_object.api_name])
    records_file = create_temp_file(lego_records)
    allow(File).to receive(:open).and_return(records_file)
    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id,
      api_name_lego_entiy_hsh: {}
    }
    import_key = Itil::RedisKeys::IM_CO_RECORD_IMPORT % {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id
    }
    importer = InstanceManagement::Modules::Utils::CoRecordImporter.new(params)
    importer.instance_variable_set('@relationship_fields', { business_object.id => [] })
    importer.send(:update_relationship_records, { business_object.id => [] }, { business_object.id => [] })
  end

  it 'should import records without lookup fields to target account' do
    allow_any_instance_of(InstanceManagement::Modules::Utils::CoRecordImporter).to receive(:read_data_from_s3).and_return(true)
    stub_const('InstanceManagement::Modules::Utils::CoRecordImporter::MAX_WAIT_TIME', 1)
    business_object = create_bo_with_all_field_types
    lego_records = create_lego_records(business_object)
    allow(Lego::LegoEntity).to receive(:find).and_return(business_object.lego_entity)
    lego_stub_records = LegoEntityFaker.lego_entity_records(business_object.lego_entity_id, lego_records)
    allow(Lego::LegoRecord).to receive(:where).and_return(lego_stub_records)
    allow_any_instance_of(Catalog::Item).to receive(:flat_fields).and_return({})
    records_file = create_temp_file(lego_records)
    allow(File).to receive(:open).and_return(records_file)
    allow(File).to receive(:read).and_return(lego_records)
    allow(CloudAdapter::Storage).to receive(:store).and_return(true)
    allow(SidekiqWorker).to receive(:enqueue).and_return(Faker::Number.number)
    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id,
      api_name_lego_entiy_hsh: {}
    }
    @source_account.make_current
    allow(@source_account).to receive(:co_lookup_field_type?).and_return(true)
    importer = InstanceManagement::Modules::Utils::CoRecordImporter.new(params)
    allow(importer).to receive(:upsert_job_statuses).and_return(false)
    importer.send(:execute, @source_account.business_objects.pluck(&:api_name))
  end

  it 'should import records for non lookup fields custom object to target account' do
    allow_any_instance_of(InstanceManagement::Modules::Utils::CoRecordImporter).to receive(:read_data_from_s3).and_return(true)
    stub_const('InstanceManagement::Modules::Utils::CoRecordImporter::MAX_WAIT_TIME', 1)
    business_object = create_bo_with_all_field_types
    lego_records = create_lego_records(business_object)
    business_object.lego_entity.fields.pop
    business_object.lego_entity.instance_variable_set('@fields', business_object.lego_entity.fields)
    allow(Lego::LegoEntity).to receive(:find).and_return(business_object.lego_entity)
    lego_stub_records = LegoEntityFaker.lego_entity_records(business_object.lego_entity_id, lego_records)
    allow(Lego::LegoRecord).to receive(:where).and_return(lego_stub_records)
    allow_any_instance_of(Catalog::Item).to receive(:flat_fields).and_return({})
    records_file = create_temp_file(lego_records)
    allow(File).to receive(:open).and_return(records_file)
    allow(File).to receive(:read).and_return(lego_records)
    allow(CloudAdapter::Storage).to receive(:store).and_return(true)
    allow(SidekiqWorker).to receive(:enqueue).and_return(Faker::Number.number)
    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id,
      api_name_lego_entiy_hsh: {}
    }
    @source_account.make_current
    allow(@source_account).to receive(:co_lookup_field_type?).and_return(true)
    importer = InstanceManagement::Modules::Utils::CoRecordImporter.new(params)
    allow(importer).to receive(:upsert_job_statuses).and_return(false)
    allow(importer).to receive(:write_records_to_csv).and_return(1)
    importer.instance_variable_set('@relationship_fields', Hash.new { |h, k| h[k] = Array.new })
    importer.send(:execute, @source_account.business_objects.pluck(&:api_name))
  end

  it 'should update records to target account with empty lego records' do
    allow_any_instance_of(InstanceManagement::Modules::Utils::CoRecordImporter).to receive(:read_data_from_s3).and_return(true)
    stub_const('InstanceManagement::Modules::Utils::CoRecordImporter::UPSERT_CSV_MAX_RECORDS', 0)
    business_object = create_bo_with_all_field_types
    lego_records = create_lego_records(business_object)
    allow(Lego::LegoEntity).to receive(:find).and_return(business_object.lego_entity)
    LegoEntityFaker.lego_entity_records(business_object.lego_entity_id, lego_records)
    allow(Lego::LegoRecord).to receive(:where).and_return({})
    records_file = create_temp_file(lego_records)
    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id
    }

    @source_account.make_current
    importer = InstanceManagement::Modules::Utils::CoRecordImporter.new(params)
    importer.path_info[:records_file_path] = records_file.path
    importer.send(:update_all_records, business_object)
  end

  it 'should export records meta with sr dep fields' do
    allow_any_instance_of(InstanceManagement::Modules::Utils::CoRecordImporter).to receive(:read_data_from_s3).and_return(true)
    stub_const('InstanceManagement::Modules::Utils::CoRecordImporter::MAX_WAIT_TIME', 1)
    business_object = create_bo_with_sr_fields
    lego_records = create_lego_records(business_object)
    lego_records.each { |record| record.symbolize_keys! }
    allow(Lego::LegoRecord).to receive(:where).and_return(LegoEntityFaker.lego_entity_records(business_object.lego_entity_id, lego_records))

    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id,
      api_name_lego_entiy_hsh: {}
    }
    @source_account.make_current

    exporter = InstanceManagement::Modules::Utils::CoRecordExporter.new(params)
    exporter.send(:bo_fields_meta, business_object)
  end

  it 'should update records to target account' do
    allow_any_instance_of(InstanceManagement::Modules::Utils::CoRecordImporter).to receive(:read_data_from_s3).and_return(true)
    business_object = create_bo_with_all_field_types
    lego_records = create_lego_records(business_object)
    allow(Lego::LegoEntity).to receive(:find).and_return(business_object.lego_entity)
    lego_stub_records = LegoEntityFaker.lego_entity_records(business_object.lego_entity_id, lego_records)
    allow(Lego::LegoRecord).to receive(:where).and_return(lego_stub_records)
    records_file = create_temp_file(lego_records)
    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id
    }

    @source_account.make_current
    importer = InstanceManagement::Modules::Utils::CoRecordImporter.new(params)
    importer.path_info[:records_file_path] = records_file.path
    importer.send(:update_all_records, business_object)
  end

  it 'should check upsert_job_statuses' do
    business_object = create_bo_with_all_field_types
    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id
    }
    @source_account.make_current
    importer = InstanceManagement::Modules::Utils::CoRecordImporter.new(params)
    job_id = SecureRandom.hex(16)
    importer.upsert_job_info = { business_object.lego_entity_id => job_id }
    importer.send(:upsert_job_statuses)
  end

  it 'should mandate/unmandete field - flag enabled' do
    business_object = create_bo_with_all_field_types
    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id
    }

    @source_account.make_current
    allow(@source_account).to receive(:co_lookup_field_type?).and_return(true)
    importer = InstanceManagement::Modules::Utils::CoRecordImporter.new(params)
    importer.send(:mandate_fields, business_object.lego_entity, [business_object.lego_entity.fields.last.name])
    business_object.lego_entity.fields.last.required = false
    importer.instance_variable_set('@relationship_fields', Hash.new { |h, k| h[k] = Array.new })
    importer.send(:unmandate_fields, business_object.lego_entity, business_object.id, Hash.new { |h, k| h[k] = Array.new })
  end

  it 'should mandate/unmandete field - flag disabled' do
    business_object = create_bo_with_all_field_types
    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id
    }

    @source_account.make_current
    importer = InstanceManagement::Modules::Utils::CoRecordImporter.new(params)
    importer.send(:unmandate_fields, business_object.lego_entity, business_object.id, Hash.new { |h, k| h[k] = Array.new })
  end

  it 'should not populate_api_names if fields are blank' do
    lego_entity = Lego::LegoEntity.new
    result = lego_entity.populate_api_names
    expect(result).to be_nil
  end

  it 'should not populate_api_names if one of the fields is blank' do
    business_object = create_bo_with_all_field_types
    workspace = @source_account.workspaces.find_by(display_id: business_object.workspace_id)&.make_current
    lego_entity = business_object.lego_entity
    result = lego_entity.populate_api_names
    expect(result).to be_eql(lego_entity.fields)
    lego_entity_field = result[0]
    expect(lego_entity_field.im_visibility).to be_eql(false)
    expect(lego_entity_field.config_module_type).to be_eql(:LegoFieldConfiguration)
    expect(lego_entity_field.im_parent).to be_eql(business_object)
    expect(lego_entity_field.workspace).to be_eql(workspace)
    expect(lego_entity_field.business_object).to be_eql(business_object)
  end

  it 'should validate all the callbacks' do
    allow(Lego::LegoEntity).to receive(:bulk_handle_configuration).and_return(true)
    business_object = create_bo_with_all_field_types
    lego_entity = business_object.lego_entity
    lego_entity_id = Faker::Number.number(digits: 5)
    @source_account.workspaces.find_by(display_id: business_object.workspace_id)&.make_current
    lego_entity.populate_api_names
    lego_entity.populate_api_names
    lego_entity.update_business_object
    lego_entity.populate_field_configurations
    lego_entity.id = lego_entity_id
    lego_entity.instance_variable_set('@bo', nil)
    lego_entity.populate_field_configurations
    lego_entity.update_business_object
    lego_entity.delete_field_configurations
    business_object.remove_lego_field_configuration
    expect(lego_entity.id).to be_eql(lego_entity_id)
  end

  it 'should validate fetch_depedent_field_id' do
    business_object = create_bo_with_sr_fields
    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id
    }

    @source_account.make_current
    exporter = InstanceManagement::Modules::Utils::CoRecordExporter.new(params)
    meta = exporter.bo_fields_meta(business_object)

    result = meta.find do |_k, v|
      v[:nested_field]
    end
    expect(result.present?).to be_eql(true)
  end

  it 'should validate exporter initialize_choices_hash' do
    business_object = create_bo_with_all_field_types
    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id
    }

    @source_account.make_current
    exporter = InstanceManagement::Modules::Utils::CoRecordExporter.new(params)
    meta = exporter.bo_fields_meta(business_object)
    exporter.initialize_choices_hash(meta, business_object)

    expect(exporter.instance_variable_get('@choice_hash').blank?).to be_eql(true)
  end

  it 'should validate importer initialize_choices_hash' do
    business_object = create_bo_with_all_field_types
    params = {
      source_account_id: @source_account.id,
      target_account_id: @target_account.id
    }

    @source_account.make_current
    importer = InstanceManagement::Modules::Utils::CoRecordImporter.new(params)
    meta = importer.bo_fields_meta(business_object)
    importer.initialize_choices_hash(meta, business_object)

    expect(importer.instance_variable_get('@choice_hash').blank?).to be_eql(true)
  end

  describe 'BusinessObjectsHelper fetch_field_meta and fetch_lego_field_meta (model_field guard)' do
    it 'fetch_field_meta returns meta when field is blank (guard branch)' do
      params = { source_account_id: @source_account.id, target_account_id: @target_account.id }
      @source_account.make_current
      exporter = InstanceManagement::Modules::Utils::CoRecordExporter.new(params)
      meta = { mod: 'SomeMod', fetch_by: :id }
      result = exporter.send(:fetch_field_meta, nil, meta)
      expect(result).to eq(meta)
    end

    it 'fetch_field_meta runs case when field is present (else branch)' do
      params = { source_account_id: @source_account.id, target_account_id: @target_account.id }
      @source_account.make_current
      exporter = InstanceManagement::Modules::Utils::CoRecordExporter.new(params)
      meta = { mod: 'Helpdesk::PicklistValue', fetch_by: :display_id }
      field = double('field', field_type: 'default_status', is_a?: false, picklist_values: [])
      allow(field).to receive(:is_a?).with(Helpdesk::TicketField).and_return(true)
      result = exporter.send(:fetch_field_meta, field, meta)
      expect(result).to include(mod: 'Helpdesk::TicketStatus', fetch_by: :status_id)
    end

    it 'bo_fields_meta completes without error when drop_down has source_id 6 and find_by returns nil (model_field.blank? branch)' do
      params = { source_account_id: @source_account.id, target_account_id: @target_account.id }
      @source_account.make_current
      business_object = create_bo_with_all_field_types
      lego_entity = business_object.lego_entity
      shared_fields_dd = LegoEntityFaker.lego_entity_field(:auto_complete, {
        'field_id' => 99_999,
        'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:service_catalog_shared_fields],
        'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]
      })
      lego_entity.instance_variable_set('@fields', lego_entity.fields + [shared_fields_dd])
      allow(Itil::CustomFormField).to receive(:find_by).and_return(nil)

      exporter = InstanceManagement::Modules::Utils::CoRecordExporter.new(params)
      expect { exporter.bo_fields_meta(business_object) }.not_to raise_error

      meta = exporter.bo_fields_meta(business_object)
      field_meta = meta[shared_fields_dd.name.to_sym]
      expect(field_meta).to be_present
      expect(field_meta).not_to have_key(:field_type)
      expect(field_meta).not_to have_key(:model_class)
    end

    it 'bo_fields_meta sets field_type when model_field is present (model_field.present? branch)' do
      params = { source_account_id: @source_account.id, target_account_id: @target_account.id }
      @source_account.make_current
      business_object = create_bo_with_all_field_types
      lego_entity = business_object.lego_entity
      change_dd = LegoEntityFaker.lego_entity_field(:auto_complete, {
        'field_id' => 1,
        'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:change],
        'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]
      })
      lego_entity.instance_variable_set('@fields', lego_entity.fields + [change_dd])
      model_field = double('CustomFormField', field_type: 'custom_dropdown', type: 'Itil::CustomFormField', id: 1, picklist_values: [])
      allow(Itil::CustomFormField).to receive(:find_by).and_return(model_field)

      exporter = InstanceManagement::Modules::Utils::CoRecordExporter.new(params)
      meta = exporter.bo_fields_meta(business_object)

      field_meta = meta[change_dd.name.to_sym]
      expect(field_meta).to be_present
      expect(field_meta[:field_type]).to eq('custom_dropdown')
      expect(field_meta[:model_class]).to eq('Itil::CustomFormField')
      expect(field_meta[:field_id]).to eq(1)
    end
  end

  describe 'CoRecordExporter#fetch_api_name_id_mapper (non-queryable mod guards)' do
    it 'returns empty hash when field_meta[:mod] is blank' do
      params = { source_account_id: @source_account.id, target_account_id: @target_account.id }
      @source_account.make_current
      exporter = InstanceManagement::Modules::Utils::CoRecordExporter.new(params)
      business_object = create_bo_with_all_field_types
      field_meta = { mod: '', fetch_by: :id }
      result = exporter.send(:fetch_api_name_id_mapper, :some_field, [1, 2], business_object, field_meta)
      expect(result).to eq({})
    end

    it 'returns empty hash when scope does not respond to :where (e.g. choice mod without ActiveRecord .where)' do
      params = { source_account_id: @source_account.id, target_account_id: @target_account.id }
      @source_account.make_current
      exporter = InstanceManagement::Modules::Utils::CoRecordExporter.new(params)
      business_object = create_bo_with_all_field_types
      non_queryable_klass = Class.new
      field_meta = { mod: 'NonQueryableChoiceClass', fetch_by: :display_id }
      stub_const('NonQueryableChoiceClass', non_queryable_klass)
      result = exporter.send(:fetch_api_name_id_mapper, :shared_dd_field, ['uuid-1'], business_object, field_meta)
      expect(result).to eq({})
    end
  end

  def compare_hash(hsh1, hsh2)
    hsh1.each do |k, v|
      return false unless hsh2[k].to_s.eql?(v.to_s)
    end
    true
  end

  def create_bo_with_all_field_types
    bo_params = {
      'title' => Faker::Name.name,
      'description' => Faker::Name.name,
      'id_field' => true
    }
    business_object = Account.current.business_objects.new(bo_params)
    lego_entity = create_lego_entity_with_all_fields
    business_object.lego_entity_id = lego_entity.id
    business_object.save
    business_object.instance_variable_set('@lego_entity', lego_entity)
    business_object
  end

  def create_lego_entity_with_all_fields
    field_types = %i(text number)
    lego_entity = LegoEntityFaker.lego_entity(field_types)
    lego_fields = [
      lego_field_with_change_cat_dd,
      lego_field_with_sr_drop,
      lego_field_with_sr_lookup,
      lego_field_with_agent_lookup,
      lego_field_with_co_lookup
    ]
    lego_entity.instance_variable_set('@fields', lego_entity.fields + lego_fields)
    lego_entity
  end

  def create_bo_with_sr_fields
    bo_params = {
      'title' => Faker::Name.name,
      'description' => Faker::Name.name,
      'id_field' => true
    }
    business_object = Account.current.business_objects.new(bo_params)
    lego_entity = create_lego_entity_with_sr_dep
    business_object.lego_entity_id = lego_entity.id
    business_object.save
    business_object.instance_variable_set('@lego_entity', lego_entity)
    business_object
  end

  def create_lego_entity_with_sr_dep
    field_types = %i(text number)
    lego_entity = LegoEntityFaker.lego_entity(field_types)
    lego_fields = [
      lego_field_with_sr_dep
    ]
    lego_entity.instance_variable_set('@fields', lego_entity.fields + lego_fields)
    lego_entity
  end

  def lego_field_with_change_cat_dd
    change_field = Account.current.change_fields.category_field
    lego_field = LegoEntityFaker.lego_entity_field(:section, {
      'field_id' => change_field.id,
      'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:change],
      'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:category_dep_dd]
    })

    lego_field.instance_variable_set('@fields', [
      LegoEntityFaker.lego_entity_field(:auto_complete, {}),
      LegoEntityFaker.lego_entity_field(:auto_complete, {}),
      LegoEntityFaker.lego_entity_field(:auto_complete, {})
    ])
    lego_field
  end

  def lego_field_with_sr_drop
    category = create_service_category(nil, account_id: @source_account.id)
		catalog_item = create_service_item_with_all_custom_fields(category.id)
    sr_field = catalog_item.fields.find { |field| field.field_type.eql?('custom_dropdown') }
    LegoEntityFaker.lego_entity_field(:section, {
      'catalog_item_id' => catalog_item.id,
      'field_id' => sr_field.id,
      'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:service_item],
      'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]
    })
  end

  def lego_field_with_sr_dep
    category = create_service_category(nil, account_id: @source_account.id)
    catalog_item = create_service_item_with_all_custom_fields(category.id)
    sr_field = catalog_item.fields.find { |field| field.field_type.eql?('custom_dropdown') }
    lego_field = LegoEntityFaker.lego_entity_field(:section, {
      'catalog_item_id' => catalog_item.id,
      'field_id' => sr_field.id,
      'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:service_item],
      'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]
    })

    lego_field.instance_variable_set('@fields', [
      LegoEntityFaker.lego_entity_field(:auto_complete, {
        'catalog_item_id' => catalog_item.id,
        'field_id' => sr_field.id,
        'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:service_item],
        'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]
      }),
      LegoEntityFaker.lego_entity_field(:auto_complete, {
        'catalog_item_id' => catalog_item.id,
        'field_id' => sr_field.id,
        'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:service_item],
        'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]
      })
    ])
    lego_field
  end

  def lego_field_with_sr_lookup
    LegoEntityFaker.lego_entity_field(:auto_complete, {
      'source_id' => Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:service_item],
      'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete]
    })
  end

  def lego_field_with_agent_lookup
    LegoEntityFaker.lego_entity_field(:relationship, {
      'source_id' => Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:agent],
      'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete],
      'lego_related_object_type' => 'NATIVE',
      'related_entity_id' => Itil::BusinessObject::BoConstants::LOOKUP_LEGO_ID_BY_ID[1]
    })
  end

  def lego_field_with_co_lookup
    LegoEntityFaker.lego_entity_field(:relationship, {
      'source_id' => Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:custom_object],
      'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete],
      'custom_object_id' => Faker::Number.number(digits: 2),
      'related_entity_id' => Faker::Number.number(digits: 5).to_i
    })
  end

  def create_lego_records(business_object)
    record = {}
    business_object.lego_fields.each do |lego_field|
      if lego_field.field_options.blank?
        record[lego_field.name] = lego_field.type.eql?('NUMBER') ? Faker::Number.number(digits: 2).to_i : Faker::Lorem.word
      elsif lego_field.type.eql?('RELATIONSHIP') && lego_field.field_options.key?('custom_object_id')
        record[lego_field.name] = "#{Faker::Number.number(digits: 2)}_#{Faker::Number.number(digits: 1)}"
      else
        record.merge!(fetch_field_record(lego_field))
      end
    end
    [record]
  end

  def fetch_field_record(field)
    record = {}
    case field.field_options.dig('field_type').to_i
    when Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete]
      result = Object.const_get(Itil::BusinessObject::BoConstants::LOOKUP_MOD_BY_ID[field.field_options.dig('source_id').to_i]).find_by(account: @source_account.id)
      record[field.name] = result.id
    when Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]
      if field.field_options.dig('catalog_item_id').present?
        item = @source_account.catalog_items.find_by(id: field.field_options.dig('catalog_item_id'))
        item_field = item.fields.find { |i| i.id.eql?(field.field_options.dig('field_id')) }
        result = item_field.choices.first
        record[field.name] = result.id.to_s
      else
        result = Object.const_get(Itil::BusinessObject::BoConstants::LOOKUP_MOD_BY_IDDD_CHOICE_MOD_BY_ID[field.field_options.dig('source_id').to_i]).find_by(account: @source_account.id, pickable_id: field.field_options.dig('field_id'))
        record[field.name] = result.display_id.to_s
      end
    when Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:dependent_dd], Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:category_dep_dd]
      mod = Itil::BusinessObject::BoConstants::DD_CHOICE_MOD_BY_ID[field.field_options.dig('source_id').to_i]
      model_class = mod.eql?('Helpdesk::PicklistValue') ? Helpdesk::TicketField : Itil::CustomFormField
      model_field = model_class.find_by(id: field.field_options.dig('field_id'))

      choice1 = model_field.picklist_values.first
      choice2 = choice1&.picklist_values&.first
      choice3 = choice2&.picklist_values&.first

      n_fields = field.fields
      record[n_fields.first.name] = choice1&.id&.to_s
      record[n_fields.second.name] = choice2&.id&.to_s
      record[n_fields.third.name] = choice3&.id&.to_s
    end
    record
  end

  def create_temp_file(lego_records)
    temp_file = Tempfile.new("export_records")
    File.open(temp_file, 'w') do |file|
      file.write(lego_records.to_json)
    end
    temp_file
  end
end
