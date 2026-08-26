# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ActivitiesLog::Transformers::Modules::LoopBlockNodesTransformer, type: :unit do
  let(:test_class) do
    Class.new do
      include ActivitiesLog::Transformers::Modules::LoopBlockNodesTransformer
      include ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer

      # Mock methods from WorkflowNodesTransformer
      def node_initialise(changes, operation)
        @humanized_changes = {}
        @changes = changes.dig(:content, :changes)
        @properties = changes.dig(:content, :properties)
        @operation = operation
        module_type = changes.dig(:content, :properties, :module_type)
        @module_type = module_type&.to_sym || :ticket
      end

      def get_linkage_info(action, node_type)
        prev_node_hash = @properties[:prev_node] || {}
        return if prev_node_hash.blank? && action == :create

        prev_node_type = prev_node_hash[:node_type]
        return unless prev_node_type.to_s != 'reader'

        case action
        when :create
          @humanized_changes[:sub_contents] << "The #{@properties[:prev_node][:node_type]} \"#{@properties[:prev_node][:name]}\" links to this #{node_type}"
        when :delete
          @humanized_changes[:sub_contents] << "Deleting #{node_type} linkage information"
        end
      end

      def get_next_node_linkage_on_create(node_type)
        next_node_hash = @properties[:next_node]
        return if next_node_hash.blank?

        next_node_type = next_node_hash[:node_type]
        return if next_node_type.to_s == 'reader'

        @humanized_changes[:sub_contents] << "This #{node_type} links to #{@properties[:next_node][:node_type]} \"#{@properties[:next_node][:name]}\""
      end

      def get_node_name(node_name, node_type)
        return if node_name.blank?
        # node_name comes as an array [old_value, new_value] from @changes.delete(:name)
        name_value = node_name.is_a?(Array) ? node_name[1] : node_name
        @humanized_changes[:sub_contents] << "Node name: #{name_value}"
      end

      def get_node_description(node_description, node_type)
        return if node_description.blank?
        # node_description comes from @changes.dig("workflow_changes", "description")
        # which returns the array [old_value, new_value] directly
        desc_value = node_description.is_a?(Array) ? node_description[1] : node_description
        @humanized_changes[:sub_contents] << "Node description: #{desc_value}"
      end

      def subflow_trans(key, options = {})
        case key
        when 'create.title'
          "added loop block \"#{options[:subflow_name]}\""
        when 'update.title'
          "changed loop block \"#{options[:subflow_name]}\""
        when 'destroy.title'
          "deleted loop block \"#{options[:subflow_name]}\""
        else
          key
        end
      end
    end
  end

  let(:transformer) { test_class.new }

  # Mock I18n translations
  before do
    allow(I18n).to receive(:t) do |key, options = {}|
      case key
      when 'audit_log.workflow.loop_block.create.title'
        "added loop block \"#{options[:loop_block_name]}\""
      when 'audit_log.workflow.loop_block.update.title'
        "changed loop block \"#{options[:loop_block_name]}\""
      when 'audit_log.workflow.loop_block.destroy.title'
        "deleted loop block \"#{options[:loop_block_name]}\""
      when 'audit_log.workflow.loop_block.create.loop_type'
        "Loop type: #{options[:loop_type]}"
      when 'audit_log.workflow.loop_block.create.for_loop'
        "For Loop"
      when 'audit_log.workflow.loop_block.create.do_while_loop'
        "Do While Loop"
      when 'audit_log.workflow.loop_block.create.for_loop_content.data_source'
        "Data source: #{options[:loop_data_source]}"
      when 'audit_log.workflow.loop_block.create.do_while_loop_content.number_of_iteration'
        "Number of iterations: #{options[:loop_iteration_count]}"
      when 'audit_log.workflow.loop_block.create.do_while_loop_content.execution_interval'
        "Execution interval: #{options[:loop_execution_interval]}"
      else
        key
      end
    end
  end

  describe '#workflow_loop_block_create' do
    # Happy Scenario: Creating a for_loop type loop block
    context 'when creating a for_loop type loop block' do
      let(:base_changes) do
        {
          content: {
            changes: {
              name: [nil, 'Test Loop Block'],
              "workflow_changes" => { "description" => [nil, 'Loop block description'] }
            },
            properties: {
              node_name: 'Test Loop Block',
              module_type: 'ticket',
              loop_block: {
                type: 'for_loop',
                data_source: 'tickets.assignee'
              },
              prev_node: { name: 'Previous Action', node_type: 'action' },
              next_node: { name: 'Next Action', node_type: 'action' }
            }
          }
        }
      end

      it 'initializes the transformer correctly' do
        transformer.workflow_loop_block_create(base_changes)

        expect(transformer.instance_variable_get(:@operation)).to eq(:create)
        expect(transformer.instance_variable_get(:@changes)).to eq(base_changes[:content][:changes])
        expect(transformer.instance_variable_get(:@properties)).to eq(base_changes[:content][:properties])
      end

      it 'sets the correct title for loop block creation' do
        result = transformer.workflow_loop_block_create(base_changes)

        expect(result[:content]).to eq('added loop block "Test Loop Block"')
      end

      it 'includes sub_contents array' do
        result = transformer.workflow_loop_block_create(base_changes)

        expect(result[:sub_contents]).to be_an(Array)
        expect(result[:sub_contents]).not_to be_empty
      end

      it 'includes loop type information in sub_contents' do
        result = transformer.workflow_loop_block_create(base_changes)

        expect(result[:sub_contents]).to include('Loop type: For Loop')
      end

      it 'includes data source information for for_loop type' do
        result = transformer.workflow_loop_block_create(base_changes)

        expect(result[:sub_contents]).to include('Data source: tickets.assignee')
      end

      it 'includes reader output token in loop data source audit line', testID: %w[
        61822673 61822674 61822675 61822676 61822677 61822678 61822679 61822680 61822681 61822682 61822683 61822684 61822685 61822686
        61822687 61822688 61822689 61822690 61822691 61822692 61822693 61822694 61822695 61822696 61822697 61822698 61822699 61822700
        61822701 61822702 61822703 61822704 61822705
      ] do
        reader_ds = base_changes.deep_dup
        reader_ds[:content][:properties][:loop_block][:data_source] = 'R1.assignee'
        result = transformer.workflow_loop_block_create(reader_ds)

        expect(result[:sub_contents]).to include('Data source: R1.assignee')
      end

      it 'includes linkage information' do
        result = transformer.workflow_loop_block_create(base_changes)

        expect(result[:sub_contents]).to include('The action "Previous Action" links to this loop_block')
        expect(result[:sub_contents]).to include('This loop_block links to action "Next Action"')
      end

      it 'includes node name and description' do
        result = transformer.workflow_loop_block_create(base_changes)

        expect(result[:sub_contents]).to include('Node name: Test Loop Block')
        expect(result[:sub_contents]).to include('Node description: Loop block description')
      end
    end

    # Happy Scenario: Creating a do_while_loop type loop block
    context 'when creating a do_while_loop type loop block' do
      let(:do_while_changes) do
        {
          content: {
            changes: {
              name: [nil, 'Do While Loop'],
              "workflow_changes" => { "description" => [nil, 'Do while description'] }
            },
            properties: {
              node_name: 'Do While Loop',
              module_type: 'ticket',
              loop_block: {
                type: 'do_while_loop',
                attempts: 5,
                interval: 60
              },
              prev_node: { name: 'Previous Condition', node_type: 'condition' }
            }
          }
        }
      end

      it 'includes loop type information' do
        result = transformer.workflow_loop_block_create(do_while_changes)

        expect(result[:sub_contents]).to include('Loop type: Do While Loop')
      end

      it 'includes number of iterations for do_while_loop type' do
        result = transformer.workflow_loop_block_create(do_while_changes)

        expect(result[:sub_contents]).to include('Number of iterations: 5')
      end

      it 'includes execution interval for do_while_loop type' do
        result = transformer.workflow_loop_block_create(do_while_changes)

        expect(result[:sub_contents]).to include('Execution interval: 60')
      end
    end

    # Edge Case: Creating loop block without loop_block properties
    context 'when creating loop block without loop_block properties' do
      let(:minimal_changes) do
        {
          content: {
            changes: {
              name: [nil, 'Minimal Loop']
            },
            properties: {
              node_name: 'Minimal Loop',
              module_type: 'ticket'
            }
          }
        }
      end

      it 'handles missing loop_block properties gracefully' do
        result = transformer.workflow_loop_block_create(minimal_changes)

        expect(result[:content]).to eq('added loop block "Minimal Loop"')
        expect(result[:sub_contents]).to be_an(Array)
        expect(result[:sub_contents]).to include('Node name: Minimal Loop')
      end
    end
  end

  describe '#workflow_loop_block_update' do
    # Happy Scenario: Updating loop block name and description
    context 'when updating loop block name and description' do
      let(:update_changes) do
        {
          content: {
            changes: {
              name: ['Old Loop Name', 'New Loop Name'],
              "workflow_changes" => { "description" => ['Old description', 'New description'] }
            },
            properties: {
              node_name: 'New Loop Name',
              module_type: 'ticket'
            }
          }
        }
      end

      it 'initializes the transformer with update operation' do
        transformer.workflow_loop_block_update(update_changes)

        expect(transformer.instance_variable_get(:@operation)).to eq(:update)
      end

      it 'sets the correct title for loop block update' do
        result = transformer.workflow_loop_block_update(update_changes)

        expect(result[:content]).to eq('changed loop block "New Loop Name"')
      end

      it 'includes updated node name and description' do
        result = transformer.workflow_loop_block_update(update_changes)

        expect(result[:sub_contents]).to include('Node name: New Loop Name')
        expect(result[:sub_contents]).to include('Node description: New description')
      end
    end

    # Edge Case: Updating loop block with minimal changes
    context 'when updating loop block with minimal changes' do
      let(:minimal_update_changes) do
        {
          content: {
            changes: {},
            properties: {
              node_name: 'Unchanged Loop',
              module_type: 'ticket'
            }
          }
        }
      end

      it 'handles minimal updates gracefully' do
        result = transformer.workflow_loop_block_update(minimal_update_changes)

        expect(result[:content]).to eq('changed loop block "Unchanged Loop"')
        expect(result[:sub_contents]).to be_an(Array)
      end
    end
  end

  describe '#workflow_loop_block_destroy' do
    # Happy Scenario: Destroying loop block with linkage information
    context 'when destroying loop block with linkage information' do
      let(:destroy_changes) do
        {
          content: {
            changes: {},
            properties: {
              node_name: 'Loop to Delete',
              module_type: 'ticket',
              prev_node: { name: 'Previous Node', node_type: 'action' }
            }
          }
        }
      end

      it 'initializes the transformer with destroy operation' do
        transformer.workflow_loop_block_destroy(destroy_changes)

        expect(transformer.instance_variable_get(:@operation)).to eq(:destroy)
      end

      it 'sets the correct title for loop block destruction' do
        result = transformer.workflow_loop_block_destroy(destroy_changes)

        expect(result[:content]).to eq('deleted loop block "Loop to Delete"')
      end

      it 'includes linkage deletion information' do
        result = transformer.workflow_loop_block_destroy(destroy_changes)

        expect(result[:sub_contents]).to include('Deleting loop_block linkage information')
      end
    end
  end

  describe '#get_loop_block_title' do
    # Happy Scenario: Getting title for different operations
    context 'when getting title for create operation' do
      before do
        transformer.instance_variable_set(:@operation, :create)
        transformer.instance_variable_set(:@properties, { node_name: 'Test Loop' })
        transformer.instance_variable_set(:@humanized_changes, {})
      end

      it 'sets the correct create title' do
        transformer.get_loop_block_title

        expect(transformer.instance_variable_get(:@humanized_changes)[:content]).to eq('added loop block "Test Loop"')
      end
    end

    context 'when getting title for update operation' do
      before do
        transformer.instance_variable_set(:@operation, :update)
        transformer.instance_variable_set(:@properties, { node_name: 'Updated Loop' })
        transformer.instance_variable_set(:@humanized_changes, {})
      end

      it 'sets the correct update title' do
        transformer.get_loop_block_title

        expect(transformer.instance_variable_get(:@humanized_changes)[:content]).to eq('changed loop block "Updated Loop"')
      end
    end

    # Edge Case: Getting title with nil node name
    context 'when node name is nil' do
      before do
        transformer.instance_variable_set(:@operation, :create)
        transformer.instance_variable_set(:@properties, { node_name: nil })
        transformer.instance_variable_set(:@humanized_changes, {})
      end

      it 'handles nil node name gracefully' do
        transformer.get_loop_block_title

        expect(transformer.instance_variable_get(:@humanized_changes)[:content]).to eq('added loop block ""')
      end
    end
  end

  describe '#loop_block_trans' do
    # Happy Scenario: Translation method functionality
    it 'calls I18n.t with correct key and options' do
      expect(I18n).to receive(:t).with('audit_log.workflow.loop_block.test.key', test: 'value')

      transformer.loop_block_trans('test.key', test: 'value')
    end

    it 'calls I18n.t with correct key and no options' do
      expect(I18n).to receive(:t).with('audit_log.workflow.loop_block.simple.key')

      transformer.loop_block_trans('simple.key')
    end
  end

  describe '#transform_changes_for_loop_block' do
    # Happy Scenario: Transforming changes for for_loop type
    context 'when transforming changes for for_loop type' do
      before do
        transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
        transformer.instance_variable_set(:@properties, {
          loop_block: {
            type: 'for_loop',
            data_source: 'tickets.priority'
          }
        })
      end

      it 'adds loop type information to sub_contents' do
        transformer.transform_changes_for_loop_block

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents).to include('Loop type: For Loop')
      end

      it 'adds data source information for for_loop' do
        transformer.transform_changes_for_loop_block

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents).to include('Data source: tickets.priority')
      end
    end

    # Happy Scenario: Transforming changes for do_while_loop type
    context 'when transforming changes for do_while_loop type' do
      before do
        transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
        transformer.instance_variable_set(:@properties, {
          loop_block: {
            type: 'do_while_loop',
            attempts: 3,
            interval: 30
          }
        })
      end

      it 'adds loop type information to sub_contents' do
        transformer.transform_changes_for_loop_block

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents).to include('Loop type: Do While Loop')
      end

      it 'adds number of iterations for do_while_loop' do
        transformer.transform_changes_for_loop_block

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents).to include('Number of iterations: 3')
      end

      it 'adds execution interval for do_while_loop' do
        transformer.transform_changes_for_loop_block

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        expect(sub_contents).to include('Execution interval: 30')
      end
    end

    # Edge Case: Transforming changes without loop_block properties
    context 'when loop_block properties are missing' do
      before do
        transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
        transformer.instance_variable_set(:@properties, {})
      end

      it 'handles missing loop_block properties gracefully' do
        expect { transformer.transform_changes_for_loop_block }.not_to raise_error

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        # When properties are missing, it still adds the loop_type entry but with nil type
        expect(sub_contents.length).to eq(1)
        expect(sub_contents.first).to include('Loop type:')
      end
    end

    # Edge Case: Transforming changes with unknown loop type
    context 'when loop type is unknown' do
      before do
        transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
        transformer.instance_variable_set(:@properties, {
          loop_block: {
            type: 'unknown_loop_type'
          }
        })
      end

      it 'handles unknown loop type gracefully' do
        transformer.transform_changes_for_loop_block

        sub_contents = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
        # With unknown loop type, it will use the translation key as-is
        expect(sub_contents.length).to eq(1)
        expect(sub_contents.first).to include('audit_log.workflow.loop_block.create.unknown_loop_type')
      end
    end
  end
end
