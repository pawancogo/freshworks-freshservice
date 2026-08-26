# frozen_string_literal: true

require 'spec_helper'
require 'set'
require_relative '../../../lib/rbac/permission_adjacency'
require_relative '../../../lib/rbac/permission_registry'
require_relative '../../../lib/rbac/role_validation_error'
require_relative '../../../lib/rbac/role_validator'

RSpec.describe Rbac::RoleValidator, type: :lib do
  let(:test_schema) do
    {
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
      },
      tickets_edit: {
        module: 'tickets',
        operation: 'edit',
        dependencies: [
          { type: 'horizontal', target: 'tickets_create' }
        ]
      },
      tickets_delete: {
        module: 'tickets',
        operation: 'delete',
        dependencies: [
          { type: 'horizontal', target: 'tickets_edit' }
        ]
      },
      tickets_comments_view: {
        module: 'tickets.comments',
        operation: 'view',
        dependencies: [
          { type: 'parent_gated', target: 'tickets_view' }
        ]
      },
      tickets_comments_edit: {
        module: 'tickets.comments',
        operation: 'edit',
        dependencies: [
          { type: 'parent_corresponding', target: 'tickets_edit' },
          { type: 'horizontal', target: 'tickets_comments_view' }
        ]
      },
      problems_edit: {
        module: 'problems',
        operation: 'edit',
        dependencies: [
          { type: 'cross_parent', target: 'tickets_view' }
        ]
      },
      no_deps_perm: {
        module: 'test',
        operation: 'test'
      }
    }
  end

  let(:test_adjacency) do
    Rbac::PermissionAdjacency.compile(test_schema)
  end

  before do
    # Mock the PermissionRegistry to return test schema
    allow(Rbac::PermissionRegistry).to receive(:ensure_initialized!)
    allow(Rbac::PermissionRegistry).to receive(:schema).and_return(test_schema)
    allow(Rbac::PermissionRegistry).to receive(:adjacency).and_return(test_adjacency)
  end

  describe '#initialize' do
    it 'ensures PermissionRegistry is initialized' do
      expect(Rbac::PermissionRegistry).to receive(:ensure_initialized!)
      described_class.new
    end
  end

  describe '#validate!' do
    let(:validator) { described_class.new }

    context 'with valid permissions' do
      it 'returns true for permission without dependencies' do
        expect(validator.validate!(['tickets_view'])).to be true
      end

      it 'returns true for permission without dependencies (no_deps_perm)' do
        expect(validator.validate!(['no_deps_perm'])).to be true
      end

      it 'returns true when dependencies are satisfied by existing permissions' do
        expect(validator.validate!(['tickets_create'], ['tickets_view'])).to be true
      end

      it 'returns true when all dependencies are in granted permissions' do
        expect(validator.validate!(%w[tickets_view tickets_create])).to be true
      end

      it 'returns true when complex dependencies are satisfied' do
        existing = %w[tickets_view tickets_create tickets_edit]
        expect(validator.validate!(['tickets_delete'], existing)).to be true
      end

      it 'returns true when new permissions include required dependencies' do
        new_perms = %w[tickets_view tickets_create tickets_edit]
        expect(validator.validate!(new_perms)).to be true
      end
    end

    context 'with invalid permissions' do
      it 'raises RoleValidationError for unknown permission' do
        expect do
          validator.validate!(['unknown_permission'])
        end.to raise_error(Rbac::RoleValidationError) do |error|
          expect(error.invalid_permissions).to include(:unknown_permission)
          expect(error.message).to eq('Invalid role: dependency rules not satisfied')
        end
      end

      it 'raises RoleValidationError when dependency is missing' do
        expect do
          validator.validate!(['tickets_create'])
        end.to raise_error(Rbac::RoleValidationError) do |error|
          expect(error.invalid_permissions).to include(:tickets_create)
        end
      end

      it 'raises RoleValidationError when dependency is not in existing or granted' do
        expect do
          validator.validate!(['tickets_edit'], ['tickets_view'])
        end.to raise_error(Rbac::RoleValidationError) do |error|
          expect(error.invalid_permissions).to include(:tickets_edit)
        end
      end

      it 'raises RoleValidationError with multiple invalid permissions' do
        expect do
          validator.validate!(%w[tickets_delete unknown_perm])
        end.to raise_error(Rbac::RoleValidationError) do |error|
          expect(error.invalid_permissions).to include(:tickets_delete, :unknown_perm)
        end
      end
    end

    context 'with horizontal dependencies' do
      it 'validates basic view permission' do
        expect(validator.validate!(['tickets_view'])).to be true
      end

      it 'requires view for create' do
        expect do
          validator.validate!(['tickets_create'])
        end.to raise_error(Rbac::RoleValidationError)

        expect(validator.validate!(['tickets_create'], ['tickets_view'])).to be true
      end

      it 'requires create for edit' do
        expect do
          validator.validate!(['tickets_edit'], ['tickets_view'])
        end.to raise_error(Rbac::RoleValidationError)

        expect(validator.validate!(['tickets_edit'], %w[tickets_view tickets_create])).to be true
      end

      it 'requires edit for delete' do
        expect(validator.validate!(['tickets_delete'], %w[tickets_view tickets_create tickets_edit])).to be true
        expect do
          validator.validate!(['tickets_delete'], ['tickets_view'])
        end.to raise_error(Rbac::RoleValidationError)
      end
    end

    context 'with parent-gated dependencies' do
      it 'requires parent view permission' do
        expect do
          validator.validate!(['tickets_comments_view'])
        end.to raise_error(Rbac::RoleValidationError)

        expect(validator.validate!(['tickets_comments_view'], ['tickets_view'])).to be true
      end
    end

    context 'with parent-corresponding dependencies' do
      it 'requires corresponding parent permission' do
        existing_permissions = %w[tickets_view tickets_create tickets_edit tickets_comments_view]
        expect(validator.validate!(['tickets_comments_edit'], existing_permissions)).to be true

        existing_without_edit = %w[tickets_view tickets_create tickets_comments_view]
        expect do
          validator.validate!(['tickets_comments_edit'], existing_without_edit)
        end.to raise_error(Rbac::RoleValidationError)
      end
    end

    context 'with cross-parent dependencies' do
      it 'requires permission from another module' do
        expect do
          validator.validate!(['problems_edit'])
        end.to raise_error(Rbac::RoleValidationError)

        expect(validator.validate!(['problems_edit'], ['tickets_view'])).to be true
      end
    end

    context 'with only new permissions' do
      it 'validates complete permission sets' do
        new_permissions = %w[tickets_view tickets_create tickets_edit tickets_delete]
        expect(validator.validate!(new_permissions)).to be true
      end

      it 'raises error for invalid permission sets' do
        expect do
          validator.validate!(['tickets_delete'])
        end.to raise_error(Rbac::RoleValidationError) do |error|
          expect(error.invalid_permissions).to include(:tickets_delete)
        end
      end
    end

    context 'with mixed existing and new permissions' do
      it 'validates only new permissions against combined set' do
        existing = %w[tickets_view tickets_create]
        new_perms = ['tickets_edit']
        expect(validator.validate!(new_perms, existing)).to be true
      end

      it 'allows duplicate permissions' do
        existing = ['tickets_view']
        new_perms = %w[tickets_view tickets_create]
        expect(validator.validate!(new_perms, existing)).to be true
      end

      it 'validates when some new permissions are already in existing' do
        existing = %w[tickets_view tickets_create]
        new_perms = %w[tickets_create tickets_edit]
        expect(validator.validate!(new_perms, existing)).to be true
      end
    end

    context 'with string and symbol permissions' do
      it 'normalizes string permissions to symbols' do
        expect(validator.validate!(['tickets_view'])).to be true
      end

      it 'normalizes symbol permissions' do
        expect(validator.validate!([:tickets_view])).to be true
      end

      it 'normalizes mixed string and symbol permissions' do
        expect(validator.validate!([:tickets_view, 'tickets_create'])).to be true
      end
    end

    context 'with empty dependency edges' do
      it 'handles permissions with no dependencies' do
        # Test individual permissions with no dependencies
        expect(validator.validate!(['tickets_view'])).to be true
        expect(validator.validate!(['no_deps_perm'])).to be true

        # Test multiple permissions with no dependencies
        expect(validator.validate!(%w[tickets_view no_deps_perm])).to be true
      end

      it 'handles permissions with missing dependencies' do
        expect do
          validator.validate!(['tickets_create'])
        end.to raise_error(Rbac::RoleValidationError)

        expect do
          validator.validate!(%w[no_deps_perm tickets_create])
        end.to raise_error(Rbac::RoleValidationError)
      end

      it 'handles permissions not in dependency edges' do
        custom_edges = { tickets_create: [:tickets_view] }
        result = validator.send(:invalid_permissions_for, [:no_deps_perm], custom_edges, Set.new)
        expect(result).to be_empty
      end

    end

    context 'with transitive dependencies' do
      it 'builds dependency graph including transitive dependencies' do
        # tickets_delete depends on tickets_edit, which depends on tickets_create, which depends on tickets_view
        new_permissions = %w[tickets_view tickets_create tickets_edit tickets_delete]
        expect(validator.validate!(new_permissions)).to be true
      end

      it 'validates transitive dependencies across multiple levels' do
        # Grant all at once
        expect(validator.validate!(%w[tickets_view tickets_create tickets_edit tickets_delete])).to be true
      end
    end
  end

  describe 'RoleValidationError' do
    it 'stores invalid permissions' do
      error = Rbac::RoleValidationError.new('test message', [:perm1, :perm2])
      expect(error.message).to eq('test message')
      expect(error.invalid_permissions).to eq([:perm1, :perm2])
    end
  end
end
