# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::BusinessObjectConfiguration, type: :helper, instance_management: true do
  def update_api_name_attribute(model)
    model.update(title: Faker::Name.name)
  end
    before do
        allow(Lego::LegoEntity).to receive(:find).and_return(business_object.lego_entity)
    end

    include_examples :ConfigurationActions, {module_name: 'BusinessObjectConfiguration', _partial_status: false, _dependencies: false, global: true }

    before do
      allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    end

    it 'should remove the lookup fields during initial sync' do
      model_hash = module_handler.export(@business_object).deep_symbolize_keys
      @target_account.make_current
      @target_workspace.make_current
      status, _imported_model_id, _imported_model = module_handler.import(nil, @business_object.api_name, model_hash, { first_pass: true })
      expect(status).to eq(InstanceManagement::ConfigSetItem.statuses[:partially_completed])
    end

    it 'should add the lookup fields in the retry' do
      model_hash = module_handler.export(@business_object).deep_symbolize_keys
      dup_hash = model_hash.deep_dup
      @target_account.make_current
      @target_workspace.make_current
      _status, _imported_model_id, _imported_model = module_handler.import(nil, @business_object.api_name, model_hash, { first_pass: true })
      imported_bo = @target_workspace.business_objects.where(api_name: @business_object.api_name).first
      allow(module_handler).to receive(:resolve).and_return(imported_bo.id)
      module_handler.import_status = nil
      status, _imported_model_id, _imported_model = module_handler.import(imported_bo, @business_object.api_name, dup_hash, { first_pass: false })
      expect(status).to eq(InstanceManagement::ConfigSetItem.statuses[:completed])
    end

    it 'should add the lookup fields when global_bo is enabled' do
      model_hash = module_handler.export(@business_object).deep_symbolize_keys
      dup_hash = model_hash.deep_dup
      @target_account.make_current
      @target_workspace.make_current
      _status, _imported_model_id, _imported_model = module_handler.import(nil, @business_object.api_name, model_hash, { first_pass: true })
      imported_bo = @target_workspace.business_objects.where(api_name: @business_object.api_name).first
      allow(module_handler).to receive(:resolve).and_return(imported_bo.id)
      module_handler.import_status = nil
      status, _imported_model_id, _imported_model = module_handler.import(imported_bo, @business_object.api_name, dup_hash, { first_pass: false })
      expect(status).to eq(InstanceManagement::ConfigSetItem.statuses[:completed])
    end

    it 'should not add the lookup fields in the first sync' do
      model_hash = module_handler.export(@business_object).deep_symbolize_keys
      @target_account.make_current
      @target_workspace.make_current
      status, _imported_model_id, _imported_model = module_handler.import(@business_object, @business_object.api_name, model_hash, { first_pass: true })
      expect(status).to eq(InstanceManagement::ConfigSetItem.statuses[:partially_completed])
    end

    it 'should not add the lookup fields if it is not resolved' do
      model_hash = module_handler.export(@business_object).deep_symbolize_keys
      @target_account.make_current
      @target_workspace.make_current
      allow(module_handler).to receive(:resolve).and_return(nil)
      status, _imported_model_id, _imported_model = module_handler.import(nil, @business_object.api_name, model_hash, { first_pass: false })
      expect(status).to eq(InstanceManagement::ConfigSetItem.statuses[:completed])
    end

    it 'should return internal url for dynamic model' do
      model = new_model_data_from_source
      instance_config = Account.current.instance_configurations.find_by(entity_api_name: model.api_name, module_type: 'BusinessObjectConfiguration')
      internal_url = described_class.new.internal_url(instance_config)
      expect(internal_url).to be_eql("/ws/#{model.workspace_id}/a/admin/custom_objects/#{model.id}")
    end

    it 'should validate transform item_data and source_date' do
      module_handler = described_class.new

      field_options = { catalog_item_id: Account.current.catalog_items.maximum(:id) + 1, field_id:  Faker::Name.name }
      module_handler.safe_send(:transform_item_data, field_options)

      field_options = { source_id: Itil::BusinessObject::LegoUtil::DD_SOURCE_ID_BY_NAME[:ticket], field_id: Faker::Name.name }
      module_handler.safe_send(:transform_source_data, field_options)

      field_options = { source_id: Itil::BusinessObject::LegoUtil::DD_SOURCE_ID_BY_NAME[:change], field_id: Faker::Name.name }
      module_handler.safe_send(:transform_source_data, field_options)

      field_options = { source_id: Itil::BusinessObject::LegoUtil::DD_SOURCE_ID_BY_NAME[:problem], field_id: Faker::Name.name }
      module_handler.safe_send(:transform_source_data, field_options)

      field_options = { source_id: Itil::BusinessObject::LegoUtil::DD_SOURCE_ID_BY_NAME[:release], field_id: Faker::Name.name }
      module_handler.safe_send(:transform_source_data, field_options)

      field_options = { source_id: Itil::BusinessObject::LegoUtil::DD_SOURCE_ID_BY_NAME[:requester], field_id: Faker::Name.name }
      module_handler.safe_send(:transform_source_data, field_options)

      expect(field_options[:source_id]).to eq(Itil::BusinessObject::LegoUtil::DD_SOURCE_ID_BY_NAME[:requester])

      field_options = { source_id: Itil::BusinessObject::LegoUtil::DD_SOURCE_ID_BY_NAME[:service_catalog_shared_fields], field_id: SecureRandom.uuid }
      module_handler.safe_send(:transform_source_data, field_options)
      expect(field_options[:source_id]).to eq(Itil::BusinessObject::LegoUtil::DD_SOURCE_ID_BY_NAME[:service_catalog_shared_fields])
    end

    it 'should export bo with requester lookup' do
      bo = create_bo_with_requester_lookup
      module_handler.export(bo).deep_symbolize_keys
    end

    it 'should not modify identity field in the target custom object' do
      allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
      test_instance = InstanceManagement::Modules::BusinessObjectConfiguration.new

      id1 = SecureRandom.uuid
      id2 = SecureRandom.uuid
      n1 = Faker::Lorem.characters(number: 15)
      n2 = Faker::Lorem.characters(number: 15)

      src_entity_data = {form_options: {fs_identity_fields: n1}, fields: [{id: id1, name: n1}, {id: id2, name: n2}]}
      efs = [OpenStruct.new(id: id1, name: n1), OpenStruct.new(id: id2, name: n2)]
      tgt_entity = OpenStruct.new(fields: efs, form_options: {'fs_identity_fields' => n2})

      expect do
        test_instance.safe_send(:reconcile_id_and_primary_fields, src_entity_data, tgt_entity)
      end.to raise_error(::InstanceManagement::Exceptions::ImportValidationException)

      src_entity_data = {form_options: {fs_identity_fields: n1}, fields: [{id: id1, name: n1}, {id: id2, name: n2}]}
      efs = [OpenStruct.new(id: id1, name: n1), OpenStruct.new(id: id2, name: n2)]
      tgt_entity = OpenStruct.new(fields: efs, form_options: {'fs_identity_fields' => n1})

      expect do
        test_instance.safe_send(:reconcile_id_and_primary_fields, src_entity_data, tgt_entity)
      end.not_to raise_error(::InstanceManagement::Exceptions::ImportValidationException)

      src_entity_data = {form_options: {}, fields: [{id: id1, name: n1}]}
      efs = [OpenStruct.new(id: id1, name: n1), OpenStruct.new(id: id2, name: n2)]
      tgt_entity = OpenStruct.new(fields: efs, form_options: {'fs_identity_fields' => n2})

      expect do
        test_instance.safe_send(:reconcile_id_and_primary_fields, src_entity_data, tgt_entity)
      end.not_to raise_error(::InstanceManagement::Exceptions::ImportValidationException)
    end

    it 'should maintain _primary attribute in the target custom object' do
      allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(false)
      test_instance = InstanceManagement::Modules::BusinessObjectConfiguration.new

      id1 = SecureRandom.uuid
      id2 = SecureRandom.uuid
      n1 = Faker::Lorem.characters(number: 15)
      n2 = Faker::Lorem.characters(number: 15)
      k = :_primary

      # s: [a(x) b] | t: [a b(x)]
      src_entity_data = {form_options: {fs_identity_fields: n1}, fields: [{id: id1, name: n1}, {id: id2, name: n2, field_options: {k => true}}]}
      efs = [OpenStruct.new(id: id1, name: n1, field_options: {k.to_s => true}), OpenStruct.new(id: id2, name: n2, field_options: {})]
      tgt_entity = OpenStruct.new(fields: efs)

      test_instance.safe_send(:reconcile_id_and_primary_fields, src_entity_data, tgt_entity)

      f1 = src_entity_data[:fields].detect { |f| f[:id] == id1 }
      f2 = src_entity_data[:fields].detect { |f| f[:id] == id2 }
      expect(f1.key?(:field_options)).to be_truthy
      expect(f1[:field_options].key?(k)).to be_truthy
      expect(f2.key?(:field_options)).to be_truthy
      expect(f2[:field_options].key?(k)).to be_falsey

      # s: [a(x) b] | t: [a b]
      src_entity_data = {form_options: {fs_identity_fields: n1}, fields: [{id: id1, name: n1}, {id: id2, name: n2, field_options: {k => true}}]}
      efs = [OpenStruct.new(id: id1, name: n1, field_options: {}), OpenStruct.new(id: id2, name: n2, field_options: {})]
      tgt_entity = OpenStruct.new(fields: efs)

      test_instance.safe_send(:reconcile_id_and_primary_fields, src_entity_data, tgt_entity)

      f1 = src_entity_data[:fields].detect { |f| f[:id] == id1 }
      f2 = src_entity_data[:fields].detect { |f| f[:id] == id2 }
      expect(f1.key?(:field_options)).to be_truthy
      expect(f1[:field_options].key?(k)).to be_falsey
      expect(f2.key?(:field_options)).to be_truthy
      expect(f2[:field_options].key?(k)).to be_falsey

      # s: [a b]    | t: [a(x) b]
      src_entity_data = {form_options: {fs_identity_fields: n1}, fields: [{id: id1, name: n1}, {id: id2, name: n2}]}
      efs = [OpenStruct.new(id: id1, name: n1, field_options: {k.to_s => true}), OpenStruct.new(id: id2, name: n2, field_options: {})]
      tgt_entity = OpenStruct.new(fields: efs)

      test_instance.safe_send(:reconcile_id_and_primary_fields, src_entity_data, tgt_entity)

      f1 = src_entity_data[:fields].detect { |f| f[:id] == id1 }
      f2 = src_entity_data[:fields].detect { |f| f[:id] == id2 }
      expect(f1.key?(:field_options)).to be_truthy
      expect(f1[:field_options].key?(k)).to be_truthy
      expect(f2.key?(:field_options)).to be_truthy
      expect(f2[:field_options].key?(k)).to be_falsey

      # s: [b(x)]   | t: [a(x), b]
      src_entity_data = {form_options: {fs_identity_fields: n1}, fields: [{id: id2, name: n2, field_options: {k => true}}]}
      efs = [OpenStruct.new(id: id1, name: n1, field_options: {k.to_s => true}), OpenStruct.new(id: id2, name: n2, field_options: {})]
      tgt_entity = OpenStruct.new(fields: efs)

      test_instance.safe_send(:reconcile_id_and_primary_fields, src_entity_data, tgt_entity)

      f2 = src_entity_data[:fields].detect { |f| f[:id] == id2 }
      expect(f2.key?(:field_options)).to be_truthy
      expect(f2[:field_options].key?(k)).to be_falsey
    end

    it 'should test verify_all_configurations method' do
      allow_any_instance_of(Itil::BusinessObject).to receive(:lego_fields).and_return([])
      described_class.new.safe_send(:verify_all_configurations)
    end

    it 'should throw validation error on duplicate custom object names' do
      model_hash = module_handler.export(@business_object).deep_symbolize_keys
      @target_account.make_current
      @target_workspace.make_current
      allow_any_instance_of(Itil::BusinessObject).to receive(:invalid?).and_return(true)
      allow_any_instance_of(Itil::BusinessObject).to(receive(:errors).and_return(name: 'Name is already taken'))
      expect do
        module_handler.import(nil, @business_object.api_name, model_hash, { first_pass: true })
      end.to raise_error(InstanceManagement::Exceptions::ImportValidationException, 'Validation Failed: Name has already been taken')
    end

    it 'should add stale catalog item and catalog item field to skiplist' do
      test_instance = LegoFieldTransformer.new
      fo = {'catalog_item_id' => Faker::Number.number(digits: 5), 'field_id' => Faker::Lorem.characters(number: 5)}
      allow(test_instance).to receive(:add_to_skip_resolve_api_name)
      test_instance.safe_send(:transform_item_data, fo)
      expect(test_instance).to have_received(:add_to_skip_resolve_api_name).twice
    end

    private

    def successful_import_model
        business_object
    end

    def expected_keys
        %i[title description id_field fields form_options]
    end

    def update_attribute_value
        [:title, Faker::Name.name]
    end

    def new_model_data_from_source
        create_business_object
    end

    def business_object
        @business_object ||= create_business_object
    end

    def create_business_object(options = {})
      @source_account.make_current
      @business_object = Account.current.business_objects.new(bo_params(options))

      field_types = %i(text data date_time paragraph auto_complete number)
      lego_entity = LegoEntityFaker.lego_entity(field_types)
      lego_fields = [lego_field_with_co_lookup]
      lego_entity.instance_variable_set('@fields', lego_entity.fields + lego_fields)
      lego_entity.save
      @business_object.lego_entity_id = lego_entity.id
      @business_object.save(validate: false)
      @business_object.instance_variable_set('@lego_entity', lego_entity)
      @business_object
    end

    def model_for_api_name(title = nil)
      create_business_object({title: title})
  	end

  	def api_name_attribute
  	  :title
  	end

  	def model_scoper
  	  Account.current.business_objects.where(workspace_id: Workspace.current.display_id)
    end

    def model_with_same_name(source_name)
      expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    def bo_params(options)
        {
            'title' => options[:title] || Faker::Name.name,
            'description' => Faker::Name.name,
            'id_field' => true
        }
    end

    def lego_field_with_co_lookup
      LegoEntityFaker.lego_entity_field(:relationship, {
        'source_id' => Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:custom_object],
        'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete],
        'custom_object_id' => Faker::Number.number(digits: 2),
        'related_entity_id' => Faker::Number.number(digits: 5).to_i
      })
    end

    def max_name_length
      178
    end

    def create_bo_with_requester_lookup(options = {})
      @source_account.make_current
      bo = Account.current.business_objects.new(bo_params(options))

      field_types = %i(text data date_time paragraph auto_complete number)
      lego_entity = LegoEntityFaker.lego_entity(field_types)
      lego_fields = [lego_field_with_requester_lookup]
      lego_entity.instance_variable_set('@fields', lego_entity.fields + lego_fields)
      lego_entity.save
      bo.lego_entity_id = lego_entity.id
      bo.save
      bo.instance_variable_set('@lego_entity', lego_entity)
      bo
    end

    def lego_field_with_requester_lookup
      LegoEntityFaker.lego_entity_field(:relationship, {
        'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:requester],
        'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete],
        'lego_related_object_type' => 'NATIVE',
        'related_entity_id' => Itil::BusinessObject::BoConstants::LOOKUP_LEGO_ID_BY_ID[1],
        'field_id' => Faker::Number.number(digits: 2)
      })
    end
end
