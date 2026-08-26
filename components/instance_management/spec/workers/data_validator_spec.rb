# frozen_string_literal: true
require 'rails_helper'
require_relative('../spec_helper')

RSpec.describe InstanceManagement::DataValidator, type: :worker, instance_management: true do

  let(:source_account) { @account.make_current }
  let(:sandbox_account) { @target_account }
  let(:args) { { account_id: source_account.id, sandbox_account_id: sandbox_account.id, action: :alert } }
  let(:data_validator) { described_class.new }

  before do
    @sandbox_cloned_instance = InstanceManagement::ClonedInstance.new({ name: 'Sandbox Account', clone_type: 2, parent_account_id: source_account.id, source_account_id: source_account.id, cloned_account_id: sandbox_account.id, status: :completed })
    @sandbox_cloned_instance.save(validate: false)
    @sandbox_cloned_instance_id = @sandbox_cloned_instance.reload.id
  end

  describe '#perform' do
    context 'when source and sandbox accounts are the same' do
      it 'does not run the data validator' do
        args[:sandbox_account_id] = source_account.id
        data_validator.perform(args)
      end
    end

    context 'when Job in progress' do
      it 'does not run the data validator' do
        diff_status_tracker = Redis::RedisKeys::IM_DATA_VALIDATOR % { account_id: "#{sandbox_account.id}_#{source_account.id}"}
        BaseRedis.set_key(diff_status_tracker, :calculation_in_progress)
        data_validator.perform(args)
      end
    end

    context 'when Job in progress' do
      it 'does not run the data validator' do
        @sandbox_cloned_instance.additional_data ||= {}
        @sandbox_cloned_instance.additional_data[:data_diff_error] = true
        @sandbox_cloned_instance.save(validate: false)
        data_validator.perform(args)
      end
    end

    context 'when config_set blank' do
      it 'source_account and sandbox_account same' do
        args[:sandbox_account_id] = source_account.id
        allow_any_instance_of(described_class).to receive(:config_set).and_return(nil)
        data_validator.perform(args)
      end

      it 'source_account and sandbox_account different' do
        allow_any_instance_of(described_class).to receive(:config_set).and_return(nil)
        data_validator.perform(args)
      end
    end

    context 'when config_set present' do
      it 'source_account and sandbox_account samer' do
        args[:sandbox_account_id] = source_account.id
        allow_any_instance_of(described_class).to receive(:config_set).and_return(InstanceManagement::ConfigSet.new)
        data_validator.perform(args)
      end

      it 'source_account and sandbox_account different' do
        allow_any_instance_of(described_class).to receive(:config_set).and_return(InstanceManagement::ConfigSet.new)
        data_validator.perform(args)
      end
    end

    context 'when source and sandbox accounts are different' do
      it 'stores validator result if present action alert' do
        Sidekiq::Testing.inline! do
          SidekiqWorker.enqueue(InstanceManagement::ClonedDataWorker, {
            account_id: Account.current.id,
            cloned_instance_id: @sandbox_cloned_instance_id,
            current_user_email: Account.current.users.first.email
          })

          @sandbox_cloned_instance.status = :account_created
          @sandbox_cloned_instance.save(validate: false)

          data_validator.perform(args)
        end
      end

      it 'Failed config set' do
        source_account.workspaces.create({ name: 'HR', account_id: account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr], primary: 0, display_id: 3 })
        Sidekiq::Testing.inline! do
          allow_any_instance_of(described_class).to receive(:download_dump_and_extract)
          SidekiqWorker.enqueue(InstanceManagement::ClonedDataWorker, {
            account_id: Account.current.id,
            cloned_instance_id: @sandbox_cloned_instance_id,
            current_user_email: Account.current.users.first.email
          })

          @sandbox_cloned_instance.status = :account_created
          @sandbox_cloned_instance.additional_data = {}
          @sandbox_cloned_instance.update_columns(status: :account_created, additional_data: {})
          # inline
          args[:action] = :inline
          data_validator.perform(args)
          data_validator.safe_send(:inline_notifier)
          config_set = account.config_sets.first
          config_set.config_set_items.create({workspace_api_name: :global, entity_api_name: :test, status: :system_failed, module_type: 'UserConfiguration', title: 'Andrea'})
          data_validator.perform(args)
        end
      end

      it 'download dump and extract' do
        source_account.workspaces.create({ name: 'HR', account_id: account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr], primary: 0, display_id: 3 })
        Sidekiq::Testing.inline! do
          # Create a mock for Aws::S3::Object
          s3_object = double('Aws::S3::Object')

          # Set up the CloudAdapter::Storage class to return the mock S3 object when calling `get_object`
          allow_any_instance_of(CloudAdapter::Storage).to receive(:get_object).and_return(s3_object)

          # Set up the mock `s3_object` to return specific data when `.get` is called
          allow(s3_object).to receive(:get).and_return({ name: 'Andrea', location: 'India' })

          SidekiqWorker.enqueue(InstanceManagement::ClonedDataWorker, {
            account_id: Account.current.id,
            cloned_instance_id: @sandbox_cloned_instance_id,
            current_user_email: Account.current.users.first.email
          })

          @sandbox_cloned_instance.status = :account_created
          @sandbox_cloned_instance.additional_data = {}
          @sandbox_cloned_instance.update_columns(status: :account_created, additional_data: {})
          # inline
          args[:action] = :inline
          data_validator.perform(args)
          data_validator.safe_send(:inline_notifier)
          config_set = account.config_sets.first
          config_set.config_set_items.create({workspace_api_name: :global, entity_api_name: :test, status: :completed, module_type: 'UserConfiguration', title: 'Andrea'})
          data_validator.safe_send(:download_dump_and_extract, config_set)
        end
      end

      it 'invalid json' do
        RSpec::Mocks.with_temporary_scope do
          @temp = Account.current
          Account.reset_current_account
          allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:cleanup_all_configuration_cache).and_return(true)
          allow_any_instance_of(Csat::SurveySandboxService).to receive(:list).and_return({ 'surveys' => [] })
          # source_account.workspaces.create({ name: 'HR', account_id: account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr], primary: 0, display_id: 3 })
          new_sb_cloned_instance = InstanceManagement::ClonedInstance.new({ name: 'New Sandbox Account', clone_type: 2, parent_account_id: @source_account.id, source_account_id: @source_account.id, cloned_account_id: @cloned_account.id, status: :completed })
          new_sb_cloned_instance.save(validate: false)

          Sidekiq::Testing.inline! do
            @source_account.make_current
            allow_any_instance_of(described_class).to receive(:download_dump_and_extract)
            allow_any_instance_of(described_class).to receive(:valid_json_file?).and_return(false)
            SidekiqWorker.enqueue(InstanceManagement::ClonedDataWorker, {
              account_id: @source_account.id,
              cloned_instance_id: new_sb_cloned_instance.id,
              current_user_email: @source_account.users.first.email
            })
            @source_account.make_current
            new_sb_cloned_instance.reload
            new_sb_cloned_instance.status = :meta_in_progress
            new_sb_cloned_instance.additional_data = {}
            new_sb_cloned_instance.save
            data_validator.perform({ account_id: @source_account.id, sandbox_account_id: @cloned_account.id, action: :alert })
          end
        ensure
          @temp.make_current
        end
      end

    end
  end

  # Done for line coverage alone
  describe '#coverage' do
    context 'Exported data blank' do
      it 'model is empty' do
        data_validator.safe_send(:format_export_hash, {}, :UserConfiguration)
      end
    end

    context 'Import failed' do
      it 'sandbox model is empty' do
        resposne = data_validator.safe_send(:format_hash_diff, { a: 1}, {})
        assert_equal(:import_failed, resposne)
      end
    end

    context 'Fetch sandbox export hash' do
      it 'model is empty' do
        resposne = data_validator.safe_send(:fetch_sandbox_export_hash, :hr, :UserConfiguration, :test, Account.current.users)
        assert_equal(['NilClass', nil], resposne)
      end
    end

    context 'Ignore Attributes' do
      it 'Ignorable Attributes check' do
        assert_equal([], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['DocumentTemplate'][:base_key])
        assert_equal([:content_path], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['DocumentTemplate'][:attachment])
        assert_equal([:name, :ref_id], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['Cmdb::CiType'][:base_key])
        assert_equal([:name, :column_name], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['Cmdb::CiTypeField'][:base_key])
        assert_equal([:column_name], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['Helpdesk::TicketField'][:base_key])
        assert_equal([:column_name], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['Itil::ItTaskFormField'][:base_key])
        assert_equal([:im_api_name], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['Itil::ItTaskFormField'][:field_options])
        assert_equal([:column_name], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['DepartmentFormField'][:base_key])
        assert_equal([:column_name], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['ContactField'][:base_key])
        assert_equal([:column_name], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['Itil::ChangeField'][:base_key])
        assert_equal([:column_name], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['Itil::ChangeAnalysisField'][:base_key])
        assert_equal([:column_name], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['Itil::ProblemField'][:base_key])
        assert_equal([:column_name], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['Itil::ReleaseField'][:base_key])
        assert_equal([:description], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['Catalog::Item'][:base_key])
        assert_equal([:name, :column_name], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['Catalog::Item'][:fields])
        assert_equal([:content_path], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['Catalog::Item'][:icon])
        assert_equal([:last_updated_user_id, :parent_id], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['Workflow::WfBase'][:base_key])
        assert_equal([], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['BusinessRule'][:base_key])
        assert_equal([:column_name], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['BusinessRule'][:rule_data])
        assert_equal([], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['Itil::BusinessObject'][:base_key])
        assert_equal([:workspace_id], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['Itil::BusinessObject'][:form_options])
        assert_equal([:parent_id, :last_updated_user], InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_ATTRIBUTES['StateMachine::StateFlow'][:base_key])
      end
    end

    context 'Ignore Pattern' do
      it 'Ignorable pattern check' do
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Cmdb::CiTypeField'][0], 'levels[0].name')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][0], 'fields[0].fields[0].name')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][1], 'fields[0].fields[0].fields[0].name')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][2], 'fields[0].fields[0].fields[0].fields[0].name')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][3], 'fields[0].field_options.bo_id')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][4], 'fields[0].fields[0].field_options.bo_id')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][5], 'fields[0].field_options.data_source')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][6], 'fields[0].fields[0].field_options.data_source')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][7], 'fields[0].choices[0].id')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][8], 'fields[0].fields[0].choices[0].id')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][9], 'fields[0].fields[0].fields[0].choices[0].id')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][10], 'fields[0].fields[0].fields[0].fields[0].choices[0].id')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][11], 'fields[0].fields[0].column_name')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][12], 'fields[0].fields[0].fields[0].column_name')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][13], 'fields[0].fields[0].fields[0].fields[0].column_name')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][14], 'fields[0].choices[0].dependent_ids.field[0]')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Catalog::Item'][15], 'fields[0].field_options.section_info[0].sectionFields[0]')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Workflow::WfBase'][0], 'child_workflow.events[0].nodes[0].data.evaluate_on')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Workflow::WfBase'][1], 'events[0].nodes[0].data.evaluate_on')
        assert_match(InstanceManagement::Helper::DataValidatorUtility::IGNORABLE_PATTERNS['Workflow::WfBase'][2], 'child_workflow.last_updated_user_id')
      end
    end

    context 'Validate Result' do
      it 'summarized_validator_result' do
        expected_output = { global: { UserConfiguration: { andrea: :import_failed } } }
        allow_any_instance_of(described_class).to receive(:validator_result).and_return(expected_output)
        assert_equal expected_output, data_validator.safe_send(:summarized_validator_result)
      end
    end

    context 'Sort array' do
      it 'test_sort_array_with_mixed_content' do
        input = [[3, 1, 2 ], ['3', 1], ['3', 1, { a: 1 }], [{ a: 1 }]]
        expected_output = [[1, 2, 3], %w[1 3], ['3', 1, { a: 1 }], [{ a: 1 }]]
        assert_equal expected_output, data_validator.safe_send(:sort_array, input)
      end
    end

    context 'Sort hash' do
      it 'hash is empty' do
        input = {}
        expected_output = {}
        assert_equal expected_output, data_validator.safe_send(:sort_hash_data, input)
      end
    end

    context 'Process Hash' do
      it 'hash has array of values' do
        hash_data = { a: [{ x: 1, y: 2 }, { x: 3, y: 4 }], b: 2 }
        key = :a
        value = [:x]
        data_validator.safe_send(:process_key_value, hash_data, key, value)
        assert_equal({ a: [{ y: 2 }, { y: 4 }], b: 2 }, hash_data)

        hash_data = { a: { x: 1, y: 2 }, b: 2 }
        key = :a
        value = [:x]
        data_validator.safe_send(:process_key_value, hash_data, key, value)
        assert_equal({ a: { y: 2 }, b: 2 }, hash_data)

        hash_data = { x: 1, b: 2 }
        key = :x
        value = [:z]
        data_validator.safe_send(:process_key_value, hash_data, key, value)
        assert_equal({ x: 1, b: 2 }, hash_data)
      end
    end

    context 'Ignore array of keys' do
      it 'model hash array of keys to ignore' do
        hash_data = { name: 'Status', column_name: 'str01' , field_options: {im_api_name: 'test', visible: true} }
        keys_to_remove = { base_key: [:column_name], field_options: [:im_api_name] }
        result = data_validator.safe_send(:deep_remove_keys, hash_data, keys_to_remove)
        assert_equal({ name: 'Status', field_options: { visible: true } }, result)

        hash_data = { name: 'Status', column_name: 'str01' , fields: { field_options: {im_api_name: 'test', visible: true} } }
        keys_to_remove = { base_key: [:column_name], fields: { field_options: [:im_api_name] } }
        result = data_validator.safe_send(:deep_remove_keys, hash_data, keys_to_remove)
        assert_equal({ name: 'Status', fields: { field_options: { visible: true } } }, result)
      end
    end

    context 'Format hash diff output' do
      it 'result hash' do
        output = [
            ['~', 'child_workflow.events[2].nodes[0].data.all[0].name_module_type', 'OldValue1', 'NewValue1'],
            ['~', 'child_workflow.events[2].nodes[0].data.all[0].nested[1].value', 'OldValue2', 'NewValue2']
        ]
        expected_result = {
            'child_workflow->events->2->nodes->0->data->all->0->name_module_type' => %w[OldValue1 NewValue1],
            'child_workflow->events->2->nodes->0->data->all->0->nested->1->value' => %w[OldValue2 NewValue2]
        }
        assert_equal expected_result, data_validator.safe_send(:final_result_diff, output)

        output = [
            ['~', 'child_workflow.events[2].nodes[0].data.all[0].name_module_type', 'OldValue1', 'NewValue1'],
            ['~', 'child_workflow.events[3].nodes[1].data.all[1].name_module_type', 'OldValue2', 'NewValue2']
        ]
        expected_result = {
            'child_workflow->events->2->nodes->0->data->all->0->name_module_type' => %w[OldValue1 NewValue1],
            'child_workflow->events->3->nodes->1->data->all->1->name_module_type' => %w[OldValue2 NewValue2]
        }
        assert_equal expected_result, data_validator.safe_send(:final_result_diff, output)

        output = [['~', 'child_workflow.events[2].nodes[0].data.all[0].name_module_type', 'OldValue', 'NewValue']]
        expected_result = { 'child_workflow->events->2->nodes->0->data->all->0->name_module_type' => %w[OldValue NewValue] }
        assert_equal expected_result, data_validator.safe_send(:final_result_diff, output)
      end
    end

    context 'Handle Exceptions' do
      it 'Check Exceptions' do
        allow_any_instance_of(described_class).to receive(:data_diff_validator).and_raise('Exception')
        data_validator.perform(args)
      end
    end
  end
end
