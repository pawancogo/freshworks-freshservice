# frozen_string_literal: true

require 'spec_helper'

RSpec.describe CanUpdatable, type: :model do
  let(:account) { Account.current }
  let(:agent) { add_agent(account) }

  describe 'CanUpdatable configuration and parsing' do
    context 'when no key is specified in json_column' do
      it 'defaults to tracking_data (lines 50-51 - else branch)' do
        test_class = Class.new(ApplicationRecord) do
          self.table_name = 'itil_tasks'
          include CanUpdatable

          # Stub table_exists? to avoid actual DB check during class definition
          def self.table_exists?
            true
          end

          def self.column_names
            ['additional_data']
          end

          def self.reflect_on_association(name)
            nil
          end

          can_update json_column: 'additional_data',
                    columns: [:owner_id]
        end

        options = test_class.updatable_options
        expect(options[:key]).to eq(['tracking_data'])
      end
    end

    context 'when nested key path is specified (line 49 - then branch)' do
      it 'parses nested path correctly' do
        test_class = Class.new(ApplicationRecord) do
          self.table_name = 'itil_tasks'
          include CanUpdatable

          def self.table_exists?
            true
          end

          def self.column_names
            ['additional_data']
          end

          def self.reflect_on_association(name)
            nil
          end

          can_update json_column: 'additional_data.nested.key',
                    columns: [:owner_id]
        end

        options = test_class.updatable_options
        expect(options[:json_column]).to eq(:additional_data)
        expect(options[:key]).to eq(%w[nested key])
      end
    end

    context 'when entity is present' do
      it 'validates entity table and column existence (lines 76, 79)' do
        # Use actual ItTask model which has itil_task_additional_data association
        # This tests that when entity is present, it validates the association and its table
        expect(Itil::ItTask.updatable_options[:entity]).to eq(:itil_task_additional_data)
        expect(Itil::ItTask.updatable_options[:json_column]).to eq(:additional_data)

        # Verify the association exists (which covers line 76)
        expect(Itil::ItTask.reflect_on_association(:itil_task_additional_data)).to be_present

        # Verify entity class has the json column (covers line 79)
        entity_class = Itil::ItTask.reflect_on_association(:itil_task_additional_data).klass
        expect(entity_class.column_names).to include('additional_data')
      end

      it 'returns early when table does not exist (line 76 - early return)' do
        test_class = Class.new(ApplicationRecord) do
          self.table_name = 'non_existent_table'
          include CanUpdatable

          def self.table_exists?
            false  # Table doesn't exist
          end

          def self.column_names
            []
          end

          def self.reflect_on_association(name)
            nil  # Association not found
          end
        end

        # Should not raise error, just return early
        expect do
          test_class.class_eval do
            can_update entity: :some_entity,
                      json_column: 'some_column',
                      columns: [:test_field]
          end
        end.not_to raise_error
      end

      it 'returns early when association does not exist (line 76 - early return)' do
        test_class = Class.new(ApplicationRecord) do
          self.table_name = 'itil_tasks'
          include CanUpdatable

          def self.table_exists?
            true
          end

          def self.column_names
            ['additional_data']
          end

          def self.reflect_on_association(name)
            nil  # Association doesn't exist
          end
        end

        # Should not raise error, just return early
        expect do
          test_class.class_eval do
            can_update entity: :non_existent_association,
                      json_column: 'some_column',
                      columns: [:test_field]
          end
        end.not_to raise_error
      end

      it 'raises error when entity table does not exist (line 79)' do
        # Create mock entity class
        mock_entity_class = Struct.new(:table_name, :table_exists?, :column_names) do
          def table_exists?
            self[:table_exists?]
          end
        end.new('non_existent_table', false, [])

        mock_association = Struct.new(:klass).new(mock_entity_class)

        test_class = Class.new(ApplicationRecord) do
          self.table_name = 'itil_tasks'
          include CanUpdatable

          def self.table_exists?
            true
          end

          class << self
            attr_accessor :mock_association
          end

          def self.reflect_on_association(name)
            mock_association if name == :bad_entity
          end
        end

        test_class.mock_association = mock_association

        expect do
          test_class.class_eval do
            can_update entity: :bad_entity,
                      json_column: 'some_column',
                      columns: [:test_field]
          end
        end.to raise_error(ArgumentError, /Table .* or column .* missing/)
      end

      it 'raises error when entity column does not exist (line 79)' do
        # Create mock entity class with table that exists but column missing
        mock_entity_class = Struct.new(:table_name, :table_exists?, :column_names) do
          def table_exists?
            self[:table_exists?]
          end
        end.new('some_table', true, ['other_column'])

        mock_association = Struct.new(:klass).new(mock_entity_class)

        test_class = Class.new(ApplicationRecord) do
          self.table_name = 'itil_tasks'
          include CanUpdatable

          def self.table_exists?
            true
          end

          class << self
            attr_accessor :mock_association
          end

          def self.reflect_on_association(name)
            mock_association if name == :bad_entity
          end
        end

        test_class.mock_association = mock_association

        expect do
          test_class.class_eval do
            can_update entity: :bad_entity,
                      json_column: 'missing_column',
                      columns: [:test_field]
          end
        end.to raise_error(ArgumentError, /Table .* or column .* missing/)
      end
    end

    context 'when entity is not present' do
      it 'validates self table and column (lines 81-82)' do
        test_class = Class.new(ApplicationRecord) do
          self.table_name = 'itil_tasks'
          include CanUpdatable

          def self.table_exists?
            true
          end

          def self.column_names
            ['tracking_column']
          end

          def self.reflect_on_association(name)
            nil
          end

          can_update json_column: 'tracking_column',
                    columns: [:test_field]
        end

        options = test_class.updatable_options
        expect(options[:entity]).to be_nil
        expect(options[:json_column]).to eq(:tracking_column)
      end

      it 'raises error when self table does not exist (line 82)' do
        test_class = Class.new(ApplicationRecord) do
          self.table_name = 'non_existent_table'
          include CanUpdatable

          def self.table_exists?
            false
          end

          def self.column_names
            []
          end

          def self.reflect_on_association(name)
            nil
          end
        end

        expect do
          test_class.class_eval do
            can_update json_column: 'some_column',
                      columns: [:test_field]
          end
        end.to raise_error(ArgumentError, /Table .* or column .* missing/)
      end

      it 'raises error when self column does not exist (line 82)' do
        test_class = Class.new(ApplicationRecord) do
          self.table_name = 'itil_tasks'
          include CanUpdatable

          def self.table_exists?
            true
          end

          def self.column_names
            ['other_column']
          end

          def self.reflect_on_association(name)
            nil
          end
        end

        expect do
          test_class.class_eval do
            can_update json_column: 'missing_column',
                      columns: [:test_field]
          end
        end.to raise_error(ArgumentError, /Table .* or column .* missing/)
      end

      it 'raises error when both table and column are missing (line 82)' do
        test_class = Class.new(ApplicationRecord) do
          self.table_name = 'non_existent'
          include CanUpdatable

          def self.table_exists?
            false
          end

          def self.column_names
            []
          end

          def self.reflect_on_association(name)
            nil
          end
        end

        expect do
          test_class.class_eval do
            can_update json_column: 'missing_column',
                      columns: [:test_field]
          end
        end.to raise_error(ArgumentError, /Table .* or column .* missing/)
      end
    end
  end

  describe '#get_tracking_data' do
    let(:task) do
      Itil::ItTask.create!(
        title: 'Test',
        taskable_type: 'Journey',
        taskable_id: 1,
        owner_id: agent.id
      )
    end

    context 'when entity option is present (line 111 - then branch)' do
      it 'fetches tracking data from entity' do
        Itil::ItTaskAdditionalData.create!(
          task_id: task.id,
          account_id: account.id,
          additional_data: {
            'tracking_data' => {
              'tracking_owner_id' => 'manual'
            }
          }
        )
        task.reload

        tracking = task.get_tracking_data
        expect(tracking['tracking_owner_id']).to eq('manual')
      end
    end

    context 'when entity option is not present (line 111 - else branch)' do
      it 'uses self to fetch tracking data' do
        # Create a test class without entity option
        test_class = Class.new(ApplicationRecord) do
          self.table_name = 'itil_tasks'
          include CanUpdatable

          def self.table_exists?
            true
          end

          def self.column_names
            ['updatable']
          end

          def self.reflect_on_association(name)
            nil
          end

          # No entity specified - will use self
          can_update json_column: 'updatable',
                    columns: [:test_field]
        end

        instance = test_class.new
        # Mock the updatable column on self
        allow(instance).to receive(:updatable).and_return({
          'tracking_data' => {
            'tracking_test_field' => 'manual'
          }
        })

        tracking = instance.get_tracking_data
        expect(tracking['tracking_test_field']).to eq('manual')
      end
    end

    context 'when entity_record is nil (line 112)' do
      it 'returns empty hash' do
        # Mock entity returning nil
        allow(task).to receive(:itil_task_additional_data).and_return(nil)

        tracking = task.get_tracking_data
        expect(tracking).to eq({})
      end
    end

    context 'when json_data is not a Hash (line 115)' do
      it 'returns empty hash' do
        Itil::ItTaskAdditionalData.create!(
          task_id: task.id,
          account_id: account.id,
          additional_data: 'not a hash'
        )
        task.reload

        tracking = task.get_tracking_data
        expect(tracking).to eq({})
      end
    end
  end

  describe '#validate_can_update' do
    let(:task) do
      Itil::ItTask.create!(
        title: 'Test',
        taskable_type: 'Journey',
        taskable_id: 1,
        owner_id: agent.id
      )
    end

    context 'when should_validate_update returns false (line 123)' do
      it 'returns true without validation when source is not set' do
        # Task without source set (nil), so should_validate_update returns false
        task.source = nil
        result = task.send(:validate_can_update)
        expect(result).to be true
      end

      it 'returns true without validation when source is blank' do
        # Task with blank source, so should_validate_update returns false
        task.source = ''
        result = task.send(:validate_can_update)
        expect(result).to be true
      end
    end

    context 'when tracking state allows :any source (line 148, 151 - return branch)' do
      before do

        additional_data = Itil::ItTaskAdditionalData.find_or_create_by(
          task_id: task.id,
          account_id: account.id
        )
        additional_data.update!(
          additional_data: {
            'tracking_data' => {
              'tracking_owner_id' => 'none'
            }
          }
        )
        task.reload
      end

      it 'allows update from any source' do
        task.source = 'automation'
        new_owner = add_agent(account)
        task.owner_id = new_owner.id

        expect(task.valid?).to be true
      end
    end

    context 'when tracking key is missing (line 144 - else branch defaults to :none)' do
      before do

        # Create additional data WITHOUT the tracking_owner_id key
        additional_data = Itil::ItTaskAdditionalData.find_or_create_by(
          task_id: task.id,
          account_id: account.id
        )
        additional_data.update!(
          additional_data: {
            'tracking_data' => {}  # No tracking_owner_id key - will default to :none
          }
        )
        task.reload
      end

      it 'defaults current_state to :none which allows :any source' do
        task.source = 'manual'
        new_owner = add_agent(account)
        task.owner_id = new_owner.id

        # :none state allows :any source per default_updatable_rules
        expect(task.valid?).to be true
      end
    end

    context 'when source transition is not allowed (line 153 - error path)' do
      before do

        additional_data = Itil::ItTaskAdditionalData.find_or_create_by(
          task_id: task.id,
          account_id: account.id
        )
        additional_data.update!(
          additional_data: {
            'tracking_data' => {
              'tracking_owner_id' => 'manual'
            }
          }
        )
        task.reload
      end

      it 'adds validation error' do
        task.source = 'automation'
        new_owner = add_agent(account)
        task.owner_id = new_owner.id

        expect(task.valid?).to be false
        expect(task.errors[:owner_id]).to include(
          a_string_matching(/cannot be updated.*transitioning from 'manual' source to 'automation' source/)
        )
      end
    end
  end

  describe '#get_updatable_rules' do
    context 'when rule is a Symbol and method exists (line 164 - then branch)' do
      it 'calls the custom rule method' do
        test_class = Class.new(ApplicationRecord) do
          self.table_name = 'itil_tasks'
          include CanUpdatable

          def self.table_exists?
            true
          end

          def self.column_names
            ['updatable']
          end

          def self.reflect_on_association(name)
            nil
          end

          can_update json_column: 'updatable',
                    columns: [:test_field],
                    rule: :custom_rule_method

          def custom_rule_method
            { custom: [:rule] }
          end
        end

        instance = test_class.new
        allow(instance).to receive(:respond_to?).with(:custom_rule_method, true).and_return(true)
        allow(instance).to receive(:custom_rule_method).and_return({ custom: [:allowed] })

        rules = instance.send(:get_updatable_rules)
        expect(rules).to eq({ custom: [:allowed] })
      end
    end

    context 'when rule is a Symbol but method does not exist (line 164 - else branch)' do
      it 'falls back to default updatable_rule' do
        test_class = Class.new(ApplicationRecord) do
          self.table_name = 'itil_tasks'
          include CanUpdatable

          def self.table_exists?
            true
          end

          def self.column_names
            ['updatable']
          end

          def self.reflect_on_association(name)
            nil
          end

          can_update json_column: 'updatable',
                    columns: [:test_field],
                    rule: :nonexistent_method
        end

        instance = test_class.new
        rules = instance.send(:get_updatable_rules)
        # Should fall back to default rules when method doesn't exist
        expect(rules).to eq(instance.updatable_rule)
      end
    end

    context 'when rule is a Hash (lines 165-166)' do
      it 'returns the hash rule directly' do
        test_class = Class.new(ApplicationRecord) do
          self.table_name = 'itil_tasks'
          include CanUpdatable

          def self.table_exists?
            true
          end

          def self.column_names
            ['updatable']
          end

          def self.reflect_on_association(name)
            nil
          end

          can_update json_column: 'updatable',
                    columns: [:test_field],
                    rule: { custom_state: [:allowed] }
        end

        instance = test_class.new
        rules = instance.send(:get_updatable_rules)
        expect(rules).to eq({ custom_state: [:allowed] })
      end
    end
  end

  describe '#fetch_json_column_data' do
    let(:task) do
      Itil::ItTask.create!(
        title: 'Test',
        taskable_type: 'Journey',
        taskable_id: 1,
        owner_id: agent.id
      )
    end
    let(:options) { Itil::ItTask.updatable_options }

    context 'when entity option is present (line 173 - then branch)' do
      it 'fetches from entity' do
        Itil::ItTaskAdditionalData.create!(
          task_id: task.id,
          account_id: account.id,
          additional_data: {
            'tracking_data' => { 'tracking_owner_id' => 'manual' }
          }
        )
        task.reload

        data = task.send(:fetch_json_column_data, options)
        expect(data['tracking_owner_id']).to eq('manual')
      end
    end

    context 'when entity option is not present (line 173 - else branch)' do
      it 'fetches from self' do
        # Create options without entity
        options_without_entity = {
          entity: nil,
          json_column: :updatable,
          key: ['tracking_data']
        }

        # Mock a task with updatable column on self
        allow(task).to receive(:updatable).and_return({
          'tracking_data' => { 'tracking_test' => 'value' }
        })

        data = task.send(:fetch_json_column_data, options_without_entity)
        expect(data['tracking_test']).to eq('value')
      end
    end

    context 'when entity is nil (line 174)' do
      it 'returns empty hash' do
        allow(task).to receive(:itil_task_additional_data).and_return(nil)

        data = task.send(:fetch_json_column_data, options)
        expect(data).to eq({})
      end
    end

    context 'when json_data is not a hash (line 177)' do
      it 'returns empty hash' do
        Itil::ItTaskAdditionalData.create!(
          task_id: task.id,
          account_id: account.id,
          additional_data: 'not a hash'
        )
        task.reload

        data = task.send(:fetch_json_column_data, options)
        expect(data).to eq({})
      end
    end
  end

  describe '#update_updatable' do
    let(:task) do
      Itil::ItTask.create!(
        title: 'Test',
        taskable_type: 'Journey',
        taskable_id: 1,
        owner_id: agent.id
      )
    end

    context 'when source is blank (line 184)' do
      it 'returns early without updating when source is empty string' do
        task.source = ''
        new_owner = add_agent(account)
        task.owner_id = new_owner.id

        initial_data = task.itil_task_additional_data&.additional_data&.dup || {}

        task.send(:update_updatable)

        final_data = task.itil_task_additional_data&.additional_data || {}
        expect(final_data).to eq(initial_data)
      end

      it 'returns early without updating when source is nil' do
        task.source = nil
        new_owner = add_agent(account)
        task.owner_id = new_owner.id

        initial_data = task.itil_task_additional_data&.additional_data&.dup || {}

        task.send(:update_updatable)

        final_data = task.itil_task_additional_data&.additional_data || {}
        expect(final_data).to eq(initial_data)
      end
    end

    context 'when options columns are blank (line 187)' do
      it 'returns early' do
        # Create a test scenario where columns are empty
        task.source = 'manual'
        allow(task.class).to receive(:updatable_options).and_return({
          entity: :itil_task_additional_data,
          json_column: :additional_data,
          key: ['tracking_data'],
          columns: []
        })

        expect { task.send(:update_updatable) }.not_to raise_error
      end
    end

    context 'when entity needs to be built (lines 189-190 - then branch)' do
      it 'builds new entity record when entity option is present' do
        new_task = Itil::ItTask.create!(
          title: 'New Task',
          taskable_type: 'Journey',
          taskable_id: 1,
          owner_id: agent.id
        )

        expect(new_task.itil_task_additional_data).to be_nil

        new_task.source = 'manual'
        new_owner = add_agent(account)
        new_task.owner_id = new_owner.id

        new_task.send(:update_updatable)

        expect(new_task.itil_task_additional_data).to be_present
      end
    end

    context 'when no entity option (line 189 - else branch)' do
      it 'uses self instead of entity' do
        # Create a test class without entity option
        test_class = Class.new(ApplicationRecord) do
          self.table_name = 'itil_tasks'
          include CanUpdatable

          def self.table_exists?
            true
          end

          def self.column_names
            ['updatable']
          end

          def self.reflect_on_association(name)
            nil
          end

          # No entity specified - will use self
          can_update json_column: 'updatable',
                    columns: [:test_field]
        end

        instance = test_class.new
        instance.source = 'manual'

        # Mock the test_field_changed? method
        allow(instance).to receive(:test_field_changed?).and_return(true)
        allow(instance).to receive(:updatable).and_return({})
        allow(instance).to receive(:updatable=)

        # This should use self instead of an entity (line 189 else branch)
        expect { instance.send(:update_updatable) }.not_to raise_error
      end
    end

    context 'when entity_record is nil (line 190)' do
      it 'returns early without error' do
        # Mock get_or_build_entity to return nil
        task.source = 'manual'
        new_owner = add_agent(account)
        task.owner_id = new_owner.id

        allow(task).to receive(:get_or_build_entity).and_return(nil)

        # Should return early without error when entity_record is nil
        expect { task.send(:update_updatable) }.not_to raise_error
      end
    end

    context 'when json_data is not a hash (line 208)' do
      it 'initializes as empty hash' do
        Itil::ItTaskAdditionalData.create!(
          task_id: task.id,
          account_id: account.id,
          additional_data: 'not a hash'
        )
        task.reload

        task.source = 'manual'
        new_owner = add_agent(account)
        task.owner_id = new_owner.id

        task.send(:update_updatable)

        json_data = task.itil_task_additional_data.additional_data
        expect(json_data).to be_a(Hash)
        expect(json_data.dig('tracking_data', 'tracking_owner_id')).to eq('manual')
      end
    end
  end

  describe '#navigate_to_parent_level' do
    let(:task) { Itil::ItTask.new }

    context 'with deeply nested key path (lines 227-228)' do
      it 'creates nested structure' do
        json_data = {}
        key_path = %w[level1 level2 level3 final]

        result = task.send(:navigate_to_parent_level, json_data, key_path)

        expect(json_data['level1']).to be_a(Hash)
        expect(json_data['level1']['level2']).to be_a(Hash)
        expect(json_data['level1']['level2']['level3']).to be_a(Hash)
        expect(result).to eq(json_data['level1']['level2']['level3'])
      end
    end

    context 'when intermediate levels exist (line 228)' do
      it 'reuses existing structure' do
        json_data = {
          'level1' => {
            'level2' => {
              'existing_key' => 'existing_value'
            }
          }
        }
        key_path = %w[level1 level2 final]

        result = task.send(:navigate_to_parent_level, json_data, key_path)

        expect(result['existing_key']).to eq('existing_value')
        expect(result).to eq(json_data['level1']['level2'])
      end
    end
  end
end
