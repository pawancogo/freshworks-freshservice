# frozen_string_literal: true

# Provide the mixin so the class under test can include it
module LookupDataHelperMethods; end unless defined?(LookupDataHelperMethods)

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/show_business_rule/entity_meta_data"

RSpec.describe ItilBusinessRule::Services::ShowBusinessRule::EntityMetaData, type: :unit do
  let(:field_value_hash) do
    {
      'assets' => [1, 2],
      'vendors' => [3],
      'workspace_id' => [10],
      'workspace_ids' => [10, 20]
    }
  end

  subject(:service) { described_class.new(field_value_hash: field_value_hash) }

  before do
    stub_const('Workspace', Class.new) unless defined?(Workspace)
    stub_const('Workspace::Services::PublicInterface', class_double('Workspace::Services::PublicInterface').as_stubbed_const)

    workspace_interface_instance = instance_double('Workspace::Services::PublicInterface')
    allow(Workspace::Services::PublicInterface).to receive(:new).and_return(workspace_interface_instance)

    allow(workspace_interface_instance).to receive(:load_multiple_workspaces) do |workspace_ids:|
      workspaces = [
        double('Workspace', name: 'WS1', state_name: 'Active', display_id: 10),
        double('Workspace', name: 'WS2', state_name: 'Inactive', display_id: 20)
      ]
      workspaces.select { |w| workspace_ids.include?(w.display_id) }
    end

    # Stub strategy helper flag
    helper = Module.new
    def helper.fetch(key); (key == :include_workspace_details?) ? true : nil; end
    stub_const('WorkspaceStrategies::Helpers::BusinessRule', helper)

    # Stub constants for entity fields
    stub_const('ItilBusinessRule::Constants::META_ENTITY_FIELDS_HASH', {
      'assets' => { entity_keys: %w[assets], options: { view: :x } },
      'vendors' => { entity_keys: %w[vendors], options: { view: :y } }
    })

    # Stub mixin method on any instance so all examples/instances see it
    allow_any_instance_of(ItilBusinessRule::Services::ShowBusinessRule::EntityMetaData)
      .to receive(:entity_metadata_for_record_ids)
      .and_return({})
    allow_any_instance_of(ItilBusinessRule::Services::ShowBusinessRule::EntityMetaData)
      .to receive(:entity_metadata_for_record_ids)
      .with('assets', anything, anything)
      .and_return({ 1 => { name: 'A1' }, 2 => { name: 'A2' } })
    allow_any_instance_of(ItilBusinessRule::Services::ShowBusinessRule::EntityMetaData)
      .to receive(:entity_metadata_for_record_ids)
      .with('vendors', anything, anything)
      .and_return({ 3 => { name: 'V3' } })
  end

  it 'builds detailed_info including entity and workspace metadata' do
    result = service.detailed_info
    expect(result[:assets]).to eq({ 1 => { name: 'A1' }, 2 => { name: 'A2' } })
    expect(result[:vendors]).to eq({ 3 => { name: 'V3' } })
    expect(result[:workspace_id]).to eq({ 10 => { name: 'WS1', state: 'Active' } })
    expect(result[:workspace_ids]).to eq({ 10 => { name: 'WS1', state: 'Active' }, 20 => { name: 'WS2', state: 'Inactive' } })
  end

  it 'omits workspace state when include_workspace_details? is false' do
    helper = Module.new
    def helper.fetch(key); false; end
    stub_const('WorkspaceStrategies::Helpers::BusinessRule', helper)

    result = service.detailed_info
    expect(result[:workspace_id]).to eq({ 10 => { name: 'WS1' } })
    expect(result[:workspace_ids]).to eq({ 10 => { name: 'WS1' }, 20 => { name: 'WS2' } })
  end

  it 'skips workspace_details when workspace_id blank' do
    svc = described_class.new(field_value_hash: field_value_hash.merge('workspace_id' => []))
    result = svc.detailed_info
    expect(result).not_to have_key(:workspace_id)
  end

  it 'skips workspace_ids_details when workspace_ids blank' do
    svc = described_class.new(field_value_hash: field_value_hash.merge('workspace_ids' => []))
    result = svc.detailed_info
    expect(result).not_to have_key(:workspace_ids)
  end

  describe '#workspace_ids_details' do
    it 'populates workspace_ids with workspace information' do
      entity_meta_detail_hash = {}
      service.send(:workspace_ids_details, entity_meta_detail_hash, true)

      expect(entity_meta_detail_hash[:workspace_ids]).to eq({
        10 => { name: 'WS1', state: 'Active' },
        20 => { name: 'WS2', state: 'Inactive' }
      })
    end

    it 'handles empty workspace_ids array' do
      svc = described_class.new(field_value_hash: { 'workspace_ids' => [] })
      entity_meta_detail_hash = {}
      svc.send(:workspace_ids_details, entity_meta_detail_hash, false)

      expect(entity_meta_detail_hash[:workspace_ids]).to be_nil
    end

    it 'omits state when include_workspace_details is false' do
      entity_meta_detail_hash = {}
      service.send(:workspace_ids_details, entity_meta_detail_hash, false)

      expect(entity_meta_detail_hash[:workspace_ids]).to eq({
        10 => { name: 'WS1' },
        20 => { name: 'WS2' }
      })
    end
  end

  it 'only slices entity data for requested ids' do
    fv = field_value_hash.merge('assets' => [2])
    svc = described_class.new(field_value_hash: fv)
    # re-stub the entity_metadata_for_record_ids for this instance
    svc.singleton_class.class_eval do
      # rubocop:disable Cop/CopDisableFinder, Lint/UnusedBlockArgument
      define_method(:entity_metadata_for_record_ids) do |entity_name, ids, blueprint_options:|
        { 1 => { name: 'A1' }, 2 => { name: 'A2' } }
      end
      # rubocop:enable Cop/CopDisableFinder, Lint/UnusedBlockArgument
    end
    res = svc.detailed_info
    expect(res[:assets]).to eq({ 2 => { name: 'A2' } })
  end

  describe '#populate_all_meta_fields_data (unit)' do
    it 'sets key when field_value_hash[key] present (positive flow for line 32)' do
      svc = described_class.new(field_value_hash: { 'assets' => [1, 2] })
      entity_meta = {}
      options = { include_workspace_data: true }

      # Ensure entity fields hash only contains assets for this test
      stub_const('ItilBusinessRule::Constants::META_ENTITY_FIELDS_HASH', {
        'assets' => { entity_keys: %w[assets], options: {} }
      })

      allow(svc).to receive(:entity_metadata_for_record_ids).with('assets', [1, 2], blueprint_options: hash_including({})).and_return({ 1 => { name: 'A1' }, 2 => { name: 'A2' } })

      svc.send(:populate_all_meta_fields_data, entity_meta, options)
      expect(entity_meta[:assets]).to eq({ 1 => { name: 'A1' }, 2 => { name: 'A2' } })
    end

    it 'does not set key when field_value_hash[key] blank (negative flow for line 32)' do
      svc = described_class.new(field_value_hash: { 'vendors' => [] })
      entity_meta = {}
      options = { include_workspace_data: true }

      stub_const('ItilBusinessRule::Constants::META_ENTITY_FIELDS_HASH', {
        'vendors' => { entity_keys: %w[vendors], options: {} }
      })

      allow(svc).to receive(:entity_metadata_for_record_ids).with('vendors', [], blueprint_options: hash_including({})).and_return({ 3 => { name: 'V3' } })

      svc.send(:populate_all_meta_fields_data, entity_meta, options)
      expect(entity_meta).not_to have_key(:vendors)
    end
  end
end
