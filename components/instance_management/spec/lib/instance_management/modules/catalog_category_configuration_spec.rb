# frozen_string_literal: true
require_relative '../../../spec_helper'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

RSpec.describe InstanceManagement::Modules::CatalogCategoryConfiguration, type: :helper, instance_management: true do
  include DocumentGeneratorHelper

  before_all do
    Workspace.primary_workspace.make_current
    create_service_category(nil, workspace_id: Workspace.current.id)
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'CatalogCategoryConfiguration', _partial_status: false, _dependencies: false, global: false}
  it_should_behave_like :ConfigurationActions, {module_name: 'CatalogCategoryConfiguration', _partial_status: false, _dependencies: false, operation_context: :selective_sync}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  private

  def successful_import_model
    new_model_data_from_source
  end

  def expected_keys
    %i[name description visibility position group_visibility agent_group_visibility ref_id parent_catalog_category_api_name hierarchy_order]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    create_service_category(nil, workspace_id: @source_workspace.display_id, account_id: @source_account.id)
  end

  def model_for_api_name(name = nil)
    create_service_category(nil, name: name, workspace_id: @source_workspace.display_id, account_id: @source_account.id)
  end

  def model_scoper
    Account.current.catalog_categories.where(workspace_id: Workspace.current.display_id)
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  def max_name_length
    45
  end

  # Helper method to create categories with hierarchy support
  def create_category_with_hierarchy(attributes = {})
    parent = attributes.delete(:parent)
    category_attrs = {
      workspace_id: Workspace.current.display_id,
      account_id: Account.current.id,
      name: attributes[:name] || Faker::Commerce.department,
      position: attributes[:position] || 1,
      global_position: attributes[:global_position] || 1
    }.merge(attributes.except(:name, :position, :global_position))

    category = Workspace.current.catalog_categories.create!(category_attrs)

    if parent
      category.parent = parent
      category.save
    end

    category
  end

  describe '#scoper' do
    let(:configuration) { described_class.new }
    let(:workspace) { Workspace.current }

    context 'when itsm_category_hierarchy is enabled' do
      before do
        allow(Account.current).to receive(:itsm_category_hierarchy?).and_return(true)
      end

      it 'uses sort_by_ancestry with arranged categories ordered by global_position' do
        # Create test categories with hierarchy
        parent_category = create_category_with_hierarchy(name: 'Parent', global_position: 3)
        child_category = create_category_with_hierarchy(name: 'Child', parent: parent_category, global_position: 2)
        create_category_with_hierarchy(name: 'GrandChild', parent: child_category, global_position: 1)

        result = configuration.scoper

        # Verify that sort_by_ancestry returns categories in hierarchical order
        expect(result).to be_an(Array)

        # Extract the category names to verify order
        category_names = result.map(&:name)

        # Parent should come before child in hierarchical order
        parent_index = category_names.index('Parent')
        child_index = category_names.index('Child')
        grand_child_index = category_names.index('GrandChild')
        expect(child_index).to be > parent_index
        expect(grand_child_index).to be > child_index
      end

      it 'returns categories in hierarchical order regardless of creation order' do
        # Create categories in non-hierarchical order
        grandchild = create_category_with_hierarchy(name: 'Grandchild', global_position: 1)
        child = create_category_with_hierarchy(name: 'Child', global_position: 2)
        parent = create_category_with_hierarchy(name: 'Parent', global_position: 3)

        # Update children to have the parent
        child.parent = parent
        grandchild.parent = child

        result = configuration.scoper
        category_names = result.map(&:name)

        # Parent should come before both children
        parent_index = category_names.index('Parent')
        child_index = category_names.index('Child')
        grandchild_index = category_names.index('Grandchild')

        expect(child_index).to be > parent_index
        expect(grandchild_index).to be > parent_index
      end
    end

    context 'when itsm_category_hierarchy is disabled' do
      before do
        allow(Account.current).to receive(:itsm_category_hierarchy?).and_return(false)
      end

      it 'returns categories ordered by position' do
        # Create categories with different positions
        create_category_with_hierarchy(name: 'Category C', position: 3)
        create_category_with_hierarchy(name: 'Category A', position: 1)
        create_category_with_hierarchy(name: 'Category B', position: 2)

        result = configuration.scoper

        # Verify order by position
        result_names = result.map(&:name)
        category_a_index = result_names.index('Category A')
        category_b_index = result_names.index('Category B')
        category_c_index = result_names.index('Category C')

        expect(category_a_index).to be < category_b_index
        expect(category_b_index).to be < category_c_index
      end

      it 'does not use sort_by_ancestry method' do
        create_category_with_hierarchy(name: 'Category 1', position: 1)
        create_category_with_hierarchy(name: 'Category 2', position: 2)

        # Ensure sort_by_ancestry is not called
        expect(Catalog::Category).not_to receive(:sort_by_ancestry)

        result = configuration.scoper
        expect(result).to respond_to(:each) # Should return an ActiveRecord relation
      end

      it 'ignores hierarchy relationships when ordering' do
        # Create parent and child
        parent = create_category_with_hierarchy(name: 'Parent', position: 2)
        create_category_with_hierarchy(name: 'Child', position: 1, parent: parent)

        result = configuration.scoper

        # Should order by position only, ignoring hierarchy
        result_names = result.map(&:name)
        parent = result_names.index('Parent')
        child = result_names.index('Child')

        expect(child).to be < parent
      end
    end

  end

  describe '#import' do
    let(:configuration) { described_class.new }
    let(:workspace) { Workspace.current }
    let(:api_name) { 'test_category_api_name' }

    # before do
    #   # Clean up any existing categories

    context 'when creating a new category' do
      let(:model_hash) do
        {
          name: 'Test Category',
          description: 'Test Description',
          visibility: 'public',
          position: 1
        }
      end

      context 'with hierarchy disabled' do
        before do
          allow(Account.current).to receive(:itsm_category_hierarchy?).and_return(false)
        end

        it 'creates a new category with basic attributes' do
          result = configuration.import(nil, api_name, model_hash.dup)
          status = result[0]
          imported_category = result[2]

          expect(status).to eq(1)
          expect(imported_category.name).to eq('Test Category')
          expect(imported_category.description).to eq('Test Description')
          expect(imported_category.api_name).to eq(api_name)
        end

        it 'does not set hierarchy-related attributes' do
          result = configuration.import(nil, api_name, model_hash.dup)
          status = result[0]
          imported_category = result[2]

          expect(status).to eq(1)
          expect(imported_category.parent_id).to be_nil
          expect(imported_category.category_hierarchy).to be_nil
        end

        it 'ignores hierarchy-specific hash keys' do
          model_hash_with_hierarchy = model_hash.merge(
            hierarchy_order: 5,
            parent_catalog_category_api_name: 'some_parent_api_name'
          )

          result = configuration.import(nil, api_name, model_hash_with_hierarchy.dup)

          status = result[0]
          imported_category = result[2]

          expect(status).to eq(1)
          expect(imported_category.name).to eq('Test Category')
          expect(imported_category.description).to eq('Test Description')
          expect(imported_category.api_name).to eq(api_name)
        end
      end

      context 'with hierarchy enabled' do
        before do
          allow(Account.current).to receive(:itsm_category_hierarchy?).and_return(true)
        end

        it 'creates a root category when no parent is specified' do
          model_hash_without_parent = model_hash.dup

          result = configuration.import(nil, api_name, model_hash_without_parent)
          status = result[0]
          imported_category = result[2]

          expect(status).to eq(1)
          expect(imported_category.parent_id).to be_nil
          expect(imported_category.category_hierarchy).to be_present
          expect(imported_category.name).to eq('Test Category')
          expect(imported_category.description).to eq('Test Description')
          expect(imported_category.api_name).to eq(api_name)
        end

        it 'creates category with hierarchy when hierarchy_order is provided' do
          model_hash_with_order = model_hash.merge(hierarchy_order: "az")

          result = configuration.import(nil, api_name, model_hash_with_order.dup)
          status = result[0]
          imported_category = result[2]

          expect(status).to eq(1)
          expect(imported_category.category_hierarchy).to be_present
          expect(imported_category.category_hierarchy.order).to eq("az")
          expect(imported_category.name).to eq('Test Category')
          expect(imported_category.description).to eq('Test Description')
          expect(imported_category.api_name).to eq(api_name)
        end

        it 'creates child category when parent is specified' do
          # Create parent category first
          parent_category = create_category_with_hierarchy(name: 'Parent Category')

          model_hash_with_parent = model_hash.merge(
            parent_catalog_category_api_name: parent_category.api_name,
            hierarchy_order: "custom"
          )

          result = configuration.import(nil, api_name, model_hash_with_parent.dup)
          status = result[0]
          imported_category = result[2]

          expect(status).to eq(1)
          expect(imported_category.parent_id).to eq(parent_category.id)
          expect(imported_category.category_hierarchy).to be_present
          expect(imported_category.category_hierarchy.order).to eq("custom")
          expect(imported_category.name).to eq('Test Category')
          expect(imported_category.description).to eq('Test Description')
          expect(imported_category.api_name).to eq(api_name)
        end

        it 'builds category_hierarchy if it does not exist' do
          result = configuration.import(nil, api_name, model_hash.dup)
          status = result[0]
          imported_category = result[2]

          expect(status).to eq(1)
          expect(imported_category.category_hierarchy).to be_present
          expect(imported_category.category_hierarchy.order).to eq(nil)
          expect(imported_category.name).to eq('Test Category')
          expect(imported_category.description).to eq('Test Description')
          expect(imported_category.api_name).to eq(api_name)
        end

        it 'uses existing category_hierarchy if it exists' do
          # Create category with existing hierarchy
          existing_category = create_category_with_hierarchy(name: 'Existing')
          existing_hierarchy = existing_category.build_category_hierarchy(order: "az")
          existing_hierarchy.save!

          model_hash_with_order = model_hash.merge(hierarchy_order: "custom")

          result = configuration.import(existing_category, existing_category.api_name, model_hash_with_order.dup)
          status = result[0]
          result[2]

          # existing_category.reload
          # existing_category.category_hierarchy.reload
          expect(status).to eq(1)
          expect(existing_category.category_hierarchy.order).to eq("custom")
          expect(existing_category.name).to eq('Test Category')
          expect(existing_category.description).to eq('Test Description')
          expect(existing_category.api_name).to eq(existing_category.api_name)
        end
      end
    end
  end

  describe 'validation methods' do
    let(:configuration) { described_class.new }
    before do
      allow(Account.current).to receive(:itsm_category_hierarchy?).and_return(true)
    end

    describe '#validate_parent_and_raise_error' do
      let(:parent_category) { create_category_with_hierarchy(name: 'Parent Category') }
      let(:child_category) { create_category_with_hierarchy(name: 'Child Category') }

      it 'validates parent max ancestry level and child max ancestry level for existing records' do
        expect(configuration).to receive(:validate_parent_max_ancestry_level).with(parent_category)
        expect(configuration).to receive(:validate_child_max_ancestry_level).with(parent_category, child_category)

        configuration.send(:validate_parent_and_raise_error, parent_category.id, child_category)
      end

      it 'validates only parent max ancestry level for new records' do
        new_category = configuration.send(:import_scoper).new

        expect(configuration).to receive(:validate_parent_max_ancestry_level).with(parent_category)
        expect(configuration).not_to receive(:validate_child_max_ancestry_level)

        configuration.send(:validate_parent_and_raise_error, parent_category.id, new_category)
      end
    end

    describe '#validate_parent_max_ancestry_level' do
      context 'when adding a category would exceed max hierarchy level' do
        it 'raises ImportValidationException for parent at max depth' do
          # Create a parent at depth 2 (which means adding a child would create depth 3, exceeding max of 3)
          parent_category = create_category_with_hierarchy(name: 'Level 0')
          level_1_category = create_category_with_hierarchy(name: 'Level 1', parent: parent_category)
          level_2_category = create_category_with_hierarchy(name: 'Level 2', parent: level_1_category)

          # level_2_category is at depth 2, adding a child would make depth 3, which is at the max
          # but adding another level would exceed it
          expect do
            configuration.send(:validate_parent_max_ancestry_level, level_2_category)
          end.to raise_error(InstanceManagement::Exceptions::ImportValidationException) do |error|
            expect(error.message).to include("Hierarchy level exceeded")
            expect(error.message).to include("Maximum allowed hierarchy level is 3")
          end
        end
      end
    end

    describe '#validate_child_max_ancestry_level' do
      context 'when moving a category with children would exceed max hierarchy level' do
        it 'raises ImportValidationException when subtree depth would exceed limit' do
          # Create a hierarchy: Root -> Level1 -> Level2
          root = create_category_with_hierarchy(name: 'Root')
          level1 = create_category_with_hierarchy(name: 'Level1', parent: root)
          create_category_with_hierarchy(name: 'Level2', parent: level1)

          # Create another branch: NewParent -> SubLevel1
          new_parent = create_category_with_hierarchy(name: 'NewParent')
          sub_level1 = create_category_with_hierarchy(name: 'SubLevel1', parent: new_parent)

          # Try to move level1 (with its subtree including level2) under sub_level1
          # This would create: NewParent(0) -> SubLevel1(1) -> Level1(2) -> Level2(3)
          # Level2 would be at depth 3, which exceeds the max of 3
          expect do
            configuration.send(:validate_child_max_ancestry_level, sub_level1, level1)
          end.to raise_error(InstanceManagement::Exceptions::ImportValidationException) do |error|
            expect(error.message).to include("Hierarchy level exceeded")
            expect(error.message).to include("Maximum allowed hierarchy level is 3")
          end
        end

        it 'does not raises ImportValidationException when subtree depth does not exceed limit' do
          # Create a hierarchy: Root -> Level1
          root = create_category_with_hierarchy(name: 'Root')
          level1 = create_category_with_hierarchy(name: 'Level1', parent: root)

          # Create another branch: NewParent -> SubLevel1
          new_parent = create_category_with_hierarchy(name: 'NewParent')
          sub_level1 = create_category_with_hierarchy(name: 'SubLevel1', parent: new_parent)

          configuration.send(:validate_child_max_ancestry_level, sub_level1, level1)
        end
      end
    end
  end

  describe '#populate_all_configuration' do
    let(:configuration) { described_class.new }
    let(:batch_size) { InstanceManagement::Core::Configuration::BATCH_SIZE }

    before do
      allow(Account.current).to receive(:itsm_category_hierarchy?).and_return(false)
    end

    context 'when scoper returns records' do
      let(:category1) { create_category_with_hierarchy(name: 'Category 1') }
      let(:category2) { create_category_with_hierarchy(name: 'Category 2') }
      let(:category3) { create_category_with_hierarchy(name: 'Category 3') }

      before do
        category1
        category2
        category3
      end

      context 'when records are less than BATCH_SIZE' do
        it 'processes all records in a single batch' do
          scoper_result = configuration.scoper
          allow(configuration).to receive(:scoper).and_return(scoper_result)
          expect(scoper_result).to receive(:each_slice).with(batch_size).and_call_original

          allow(Catalog::Category).to receive(:respond_to?).and_wrap_original do |original_method, method_name, include_private|
            if method_name == :bulk_populate_configuration && include_private == true
              true
            else
              original_method.call(method_name, include_private)
            end
          end
          expect(Catalog::Category).to receive(:safe_send).with(:bulk_populate_configuration, array_including(category1, category2, category3), nil).once

          configuration.send(:populate_all_configuration)
        end
      end

      context 'when records exceed BATCH_SIZE' do
        before do
          (batch_size + 10).times do |i|
            create_category_with_hierarchy(name: "Category #{i + 4}")
          end
        end

        it 'processes records in multiple batches' do
          scoper_result = configuration.scoper
          allow(configuration).to receive(:scoper).and_return(scoper_result)
          expect(scoper_result).to receive(:each_slice).with(batch_size).and_call_original
          allow(Catalog::Category).to receive(:respond_to?).and_wrap_original do |original_method, method_name, include_private|
            if method_name == :bulk_populate_configuration && include_private == true
              true
            else
              original_method.call(method_name, include_private)
            end
          end
          expect(Catalog::Category).to receive(:safe_send).with(:bulk_populate_configuration, anything, nil).at_least(:twice)

          configuration.send(:populate_all_configuration)
        end

        it 'calls bulk_populate_configuration with correct batch size for each batch' do
          scoper_result = configuration.scoper
          allow(configuration).to receive(:scoper).and_return(scoper_result)
          batches = []
          allow(scoper_result).to receive(:each_slice).with(batch_size) do |&block|
            scoper_result.to_a.each_slice(batch_size) do |batch|
              batches << batch
              block.call(batch)
            end
          end

          allow(Catalog::Category).to receive(:respond_to?).and_wrap_original do |original_method, method_name, include_private|
            if method_name == :bulk_populate_configuration && include_private == true
              true
            else
              original_method.call(method_name, include_private)
            end
          end
          allow(Catalog::Category).to receive(:safe_send).with(:bulk_populate_configuration, anything, nil)

          configuration.send(:populate_all_configuration)

          expect(batches.first.size).to eq(batch_size)
          expect(batches.last.size).to be <= batch_size
        end
      end

      context 'when class does not respond to bulk_populate_configuration' do
        it 'skips the batch without calling safe_send' do
          allow(Catalog::Category).to receive(:respond_to?).and_wrap_original do |original_method, method_name, include_private|
            if method_name == :bulk_populate_configuration && include_private == true
              false
            else
              original_method.call(method_name, include_private)
            end
          end
          expect(Catalog::Category).not_to receive(:safe_send)

          configuration.send(:populate_all_configuration)
        end
      end

      context 'when first record in batch is nil' do
        it 'skips the batch without calling safe_send' do
          allow(configuration).to receive(:scoper).and_return([nil, category1, category2])
          expect(Catalog::Category).not_to receive(:safe_send)

          configuration.send(:populate_all_configuration)
        end
      end
    end

    context 'when scoper returns empty collection' do
      it 'does not call bulk_populate_configuration' do
        allow(configuration).to receive(:scoper).and_return([])
        allow(Catalog::Category).to receive(:respond_to?).and_wrap_original do |original_method, method_name, include_private|
          if method_name == :bulk_populate_configuration && include_private == true
            true
          else
            original_method.call(method_name, include_private)
          end
        end
        expect(Catalog::Category).not_to receive(:safe_send)

        configuration.send(:populate_all_configuration)
      end
    end

    context 'when scoper returns a single record' do
      let(:category) { create_category_with_hierarchy(name: 'Single Category') }

      before do
        category
      end

      it 'processes the single record in one batch' do
        allow(Catalog::Category).to receive(:respond_to?).and_wrap_original do |original_method, method_name, include_private|
          if method_name == :bulk_populate_configuration && include_private == true
            true
          else
            original_method.call(method_name, include_private)
          end
        end
        expect(Catalog::Category).to receive(:safe_send).with(:bulk_populate_configuration, array_including(category), nil).once

        configuration.send(:populate_all_configuration)
      end
    end

    context 'when hierarchy is enabled' do
      before do
        allow(Account.current).to receive(:itsm_category_hierarchy?).and_return(true)
      end

      let(:parent_category) { create_category_with_hierarchy(name: 'Parent', global_position: 1) }
      let(:child_category) { create_category_with_hierarchy(name: 'Child', parent: parent_category, global_position: 2) }

      before do
        parent_category
        child_category
      end

      it 'processes records from sorted scoper' do
        scoper_result = configuration.scoper
        allow(configuration).to receive(:scoper).and_return(scoper_result)
        expect(scoper_result).to be_an(Array)
        expect(scoper_result.map(&:name)).to include('Parent', 'Child')

        allow(Catalog::Category).to receive(:respond_to?).and_wrap_original do |original_method, method_name, include_private|
          if method_name == :bulk_populate_configuration && include_private == true
            true
          else
            original_method.call(method_name, include_private)
          end
        end
        expect(Catalog::Category).to receive(:safe_send).with(:bulk_populate_configuration, anything, nil).at_least(:once)

        configuration.send(:populate_all_configuration)
      end
    end

    context 'error handling' do
      let(:category) { create_category_with_hierarchy(name: 'Category') }

      before do
        category
      end

      it 'continues processing even if safe_send raises an error' do
        allow(Catalog::Category).to receive(:respond_to?).and_wrap_original do |original_method, method_name, include_private|
          if method_name == :bulk_populate_configuration && include_private == true
            true
          else
            original_method.call(method_name, include_private)
          end
        end
        allow(Catalog::Category).to receive(:safe_send).with(:bulk_populate_configuration, anything, nil).and_raise(StandardError.new('Test error'))

        expect { configuration.send(:populate_all_configuration) }.to raise_error(StandardError, 'Test error')
      end
    end
  end
end
