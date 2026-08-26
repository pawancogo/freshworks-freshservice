# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Rbac::PermissionAdjacency, type: :lib do
  describe '.expand_dependency_target' do
    it 'returns target as symbol when type and target are present' do
      dep = { type: 'horizontal', target: 'tickets_view' }
      expect(described_class.expand_dependency_target(dep)).to eq(:tickets_view)
    end

    it 'returns nil when type is missing' do
      dep = { target: 'tickets_view' }
      expect(described_class.expand_dependency_target(dep)).to be_nil
    end

    it 'returns nil when target is missing' do
      dep = { type: 'horizontal' }
      expect(described_class.expand_dependency_target(dep)).to be_nil
    end

    it 'returns nil when both type and target are missing' do
      dep = {}
      expect(described_class.expand_dependency_target(dep)).to be_nil
    end

    it 'returns nil when type is nil' do
      dep = { type: nil, target: 'tickets_view' }
      expect(described_class.expand_dependency_target(dep)).to be_nil
    end

    it 'returns nil when target is nil' do
      dep = { type: 'horizontal', target: nil }
      expect(described_class.expand_dependency_target(dep)).to be_nil
    end
  end

  describe '.compile' do
    it 'builds adjacency list from schema with dependencies' do
      schema = {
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

      result = described_class.compile(schema)
      expect(result).to eq({
        tickets_create: [:tickets_view]
      })
      expect(result).to be_frozen
      expect(result[:tickets_create]).to be_frozen
    end

    it 'excludes permissions without dependencies' do
      schema = {
        tickets_view: {
          module: 'tickets',
          operation: 'view'
        },
        no_deps: {
          module: 'test',
          operation: 'test'
        }
      }

      result = described_class.compile(schema)
      expect(result).to eq({})
    end

    it 'excludes permissions with nil dependencies' do
      schema = {
        tickets_view: {
          module: 'tickets',
          operation: 'view',
          dependencies: nil
        }
      }

      result = described_class.compile(schema)
      expect(result).to eq({})
    end

    it 'excludes permissions with empty dependencies array' do
      schema = {
        tickets_view: {
          module: 'tickets',
          operation: 'view',
          dependencies: []
        }
      }

      result = described_class.compile(schema)
      expect(result).to eq({})
    end

    it 'filters out invalid dependencies with missing type or target' do
      schema = {
        tickets_create: {
          module: 'tickets',
          operation: 'create',
          dependencies: [
            { type: 'horizontal', target: 'tickets_view' },
            { type: 'horizontal' }, # missing target
            { target: 'other_perm' }, # missing type
            { type: nil, target: 'another_perm' } # nil type
          ]
        }
      }

      result = described_class.compile(schema)
      expect(result).to eq({
        tickets_create: [:tickets_view]
      })
    end

    it 'excludes permissions where all dependencies are invalid' do
      schema = {
        tickets_create: {
          module: 'tickets',
          operation: 'create',
          dependencies: [
            { type: 'horizontal' }, # missing target
            { target: 'other_perm' } # missing type
          ]
        }
      }

      result = described_class.compile(schema)
      expect(result).to eq({})
    end

    it 'removes duplicate targets' do
      schema = {
        tickets_create: {
          module: 'tickets',
          operation: 'create',
          dependencies: [
            { type: 'horizontal', target: 'tickets_view' },
            { type: 'parent_gated', target: 'tickets_view' }
          ]
        }
      }

      result = described_class.compile(schema)
      expect(result).to eq({
        tickets_create: [:tickets_view]
      })
    end

    it 'handles multiple valid dependencies' do
      schema = {
        tickets_comments_edit: {
          module: 'tickets.comments',
          operation: 'edit',
          dependencies: [
            { type: 'parent_corresponding', target: 'tickets_edit' },
            { type: 'horizontal', target: 'tickets_comments_view' }
          ]
        }
      }

      result = described_class.compile(schema)
      expect(result).to eq({
        tickets_comments_edit: [:tickets_edit, :tickets_comments_view]
      })
    end

    it 'handles complex schema with mixed permissions' do
      schema = {
        perm_no_deps: {
          module: 'test',
          operation: 'view'
        },
        perm_empty_deps: {
          module: 'test',
          operation: 'create',
          dependencies: []
        },
        perm_valid_deps: {
          module: 'test',
          operation: 'edit',
          dependencies: [
            { type: 'horizontal', target: 'perm_no_deps' }
          ]
        },
        perm_invalid_deps: {
          module: 'test',
          operation: 'delete',
          dependencies: [
            { type: 'horizontal' } # missing target
          ]
        }
      }

      result = described_class.compile(schema)
      expect(result).to eq({
        perm_valid_deps: [:perm_no_deps]
      })
    end

    it 'returns frozen empty hash for empty schema' do
      result = described_class.compile({})
      expect(result).to eq({})
      expect(result).to be_frozen
    end
  end
end
