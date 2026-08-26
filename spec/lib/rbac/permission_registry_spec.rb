# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Rbac::PermissionRegistry, type: :lib do
  let(:test_schema_path) { Rails.root.join('tmp/test_rbac_permission_schema.json') }
  let(:test_schema_content) do
    {
      permissions: {
        tickets_view: {
          module: 'tickets',
          operation: 'view'
        },
        tickets_create: {
          module: 'tickets',
          operation: 'create',
          dependencies: [
            { type: 'horizontal', target: 'tickets_view' }
          ]
        }
      }
    }
  end

  before do
    # Reset class instance variables before each test
    described_class.instance_variable_set(:@initialized, nil)
    described_class.instance_variable_set(:@schema, nil)
    described_class.instance_variable_set(:@adjacency, nil)

    # Create test schema file
    FileUtils.mkdir_p(File.dirname(test_schema_path))
    File.write(test_schema_path, test_schema_content.to_json)
  end

  after do
    # Clean up test file
    FileUtils.rm_f(test_schema_path)

    # Reset class instance variables after each test
    described_class.instance_variable_set(:@initialized, nil)
    described_class.instance_variable_set(:@schema, nil)
    described_class.instance_variable_set(:@adjacency, nil)
  end

  describe '.initialize!' do
    it 'loads schema from default path when no path is provided' do
      stub_const('AccountConstants::RBAC_PERMISSION_SCHEMA_PATH', test_schema_path)

      described_class.initialize!

      expect(described_class.schema).to be_a(Hash)
      expect(described_class.schema[:tickets_view]).not_to be_nil
      expect(described_class.initialized?).to be true
    end

    it 'loads schema from custom path when provided' do
      described_class.initialize!(test_schema_path)

      expect(described_class.schema).to eq({
        tickets_view: {
          module: 'tickets',
          operation: 'view'
        },
        tickets_create: {
          module: 'tickets',
          operation: 'create',
          dependencies: [
            { type: 'horizontal', target: 'tickets_view' }
          ]
        }
      })
    end

    it 'compiles adjacency list from schema' do
      described_class.initialize!(test_schema_path)

      expect(described_class.adjacency).to be_a(Hash)
      expect(described_class.adjacency[:tickets_create]).to eq([:tickets_view])
    end

    it 'sets initialized flag to true' do
      expect(described_class.initialized?).to be false

      described_class.initialize!(test_schema_path)

      expect(described_class.initialized?).to be true
    end

    it 'raises error when schema is missing permissions root' do
      invalid_schema_path = Rails.root.join('tmp/invalid_rbac_schema.json')
      File.write(invalid_schema_path, { data: {} }.to_json)

      expect do
        described_class.initialize!(invalid_schema_path)
      end.to raise_error('Schema missing :permissions root')

      FileUtils.rm_f(invalid_schema_path)
    end

    it 'raises error when permissions is not a hash' do
      invalid_schema_path = Rails.root.join('tmp/invalid_rbac_schema_array.json')
      File.write(invalid_schema_path, { permissions: [] }.to_json)

      expect do
        described_class.initialize!(invalid_schema_path)
      end.to raise_error('Schema missing :permissions root')

      FileUtils.rm_f(invalid_schema_path)
    end

    it 'raises error when permissions is nil' do
      invalid_schema_path = Rails.root.join('tmp/invalid_rbac_schema_nil.json')
      File.write(invalid_schema_path, { permissions: nil }.to_json)

      expect do
        described_class.initialize!(invalid_schema_path)
      end.to raise_error('Schema missing :permissions root')

      FileUtils.rm_f(invalid_schema_path)
    end
  end

  describe '.initialized?' do
    it 'returns false when not initialized' do
      expect(described_class.initialized?).to be false
    end

    it 'returns true when initialized' do
      described_class.initialize!(test_schema_path)
      expect(described_class.initialized?).to be true
    end

    it 'returns false when @initialized is nil' do
      described_class.instance_variable_set(:@initialized, nil)
      expect(described_class.initialized?).to be false
    end
  end

  describe '.ensure_initialized!' do
    it 'initializes when not already initialized' do
      stub_const('AccountConstants::RBAC_PERMISSION_SCHEMA_PATH', test_schema_path)

      expect(described_class.initialized?).to be false

      described_class.ensure_initialized!

      expect(described_class.initialized?).to be true
      expect(described_class.schema).not_to be_nil
    end

    it 'does not reinitialize when already initialized' do
      described_class.initialize!(test_schema_path)
      original_schema = described_class.schema

      # Modify the file
      File.write(test_schema_path, { permissions: { different: {} } }.to_json)

      described_class.ensure_initialized!

      # Schema should be the same (not reloaded)
      expect(described_class.schema).to eq(original_schema)
    end
  end

  describe '.schema' do
    it 'returns the loaded schema' do
      described_class.initialize!(test_schema_path)

      schema = described_class.schema
      expect(schema).to be_a(Hash)
      expect(schema[:tickets_view]).to eq({
        module: 'tickets',
        operation: 'view'
      })
    end
  end

  describe '.adjacency' do
    it 'returns the compiled adjacency list' do
      described_class.initialize!(test_schema_path)

      adjacency = described_class.adjacency
      expect(adjacency).to be_a(Hash)
      expect(adjacency[:tickets_create]).to eq([:tickets_view])
    end
  end
end
