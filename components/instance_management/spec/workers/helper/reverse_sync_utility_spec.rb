# frozen_string_literal: true

require_relative '../../spec_helper'

describe InstanceManagement::Helper::ReverseSyncUtility, instance_management: true do

  before_all do
    @tmp_current_account = Account.current
    @source_cloned_instance = @source_account.cloned_instance
    @target_cloned_instance = @target_account.cloned_instance
    @source_account.reload.cloned_instance.update(cloned_account_id: @source_account.id, clone_type: 2, parent_account_id: @source_account.id, source_account_id: @source_account.id, status: :completed)
    @target_account.reload.cloned_instance.update(cloned_account_id: @target_account.id, clone_type: 2, parent_account_id: @source_account.id, source_account_id: @source_account.id, status: :completed)
  end

  after(:all) do
    @source_cloned_instance.save(validate: false)
    @target_cloned_instance.save(validate: false)
    @source_account.reload
    @target_account.reload
    @tmp_current_account.reload.make_current
  end

  context 'User IM reverse sync' do
    it 'should validate when user is deactivated' do
      allow_any_instance_of(Account).to receive(:default_friendly_email).and_return('default@example.com')
      @source_account.make_current
      src_test_agent = add_agent(@source_account)
      @target_account.make_current
      trg_test_agent = add_agent(@target_account)
      trg_test_agent.api_name = src_test_agent.api_name
      trg_test_agent.save(validate: false)
      @source_account.make_current

      described_class.new({
        operation: :deactivate_user,
        model_name: 'User',
        entity_api_name: src_test_agent.api_name,
        current_user_email: nil
      }).perform

      described_class.new({
        operation: :deactivate_user,
        model_name: 'User',
        entity_api_name: src_test_agent.api_name,
        current_user_email: @target_account.admin_task_agents.first.email
      }).perform

      @target_account.make_current
      trg_test_agent.reload
      expect(trg_test_agent.deleted?).to eq(true)
      @source_account.make_current
    end
  end

  context 'Exception handling' do
    it 'should log and report exception when im_reverse_sync raises an error' do
      @source_account.make_current
      test_error = StandardError.new('Test error message')
      test_backtrace = %w[line1 line2 line3]
      test_error.set_backtrace(test_backtrace)

      # Stub im_reverse_sync to raise an exception - this will be called via safe_send on User instances
      allow_any_instance_of(User).to receive(:im_reverse_sync).and_raise(test_error)

      # Allow all info calls (like SQL logs) and verify the exception message is logged
      exception_logged = false
      allow(Rails.logger).to receive(:info) do |message|
        exception_logged = true if message.to_s.match?(/Exception occurred in im_reverse_sync for account id - \d+ - Message : Test error message Backtrace :/)
      end

      # Expect NewRelic::Agent.notice_error to be called with the exception and custom params
      expect(NewRelic::Agent).to receive(:notice_error).with(
        test_error,
        hash_including(
          custom_params: hash_including(
            description: a_string_matching(/Exception occurred in im_reverse_sync for account id - \d+/)
          )
        )
      ).at_least(:once)

      utility = described_class.new({
        operation: :test_operation,
        model_name: 'User',
        entity_api_name: 'test_api_name',
        current_user_email: nil,
        entity_hash: {}
      })

      utility.perform

      # Verify the exception was logged
      expect(exception_logged).to eq(true)
    end
  end

  context 'when model_name is not present' do
    it 'should use Account.current when model_class_name is nil' do
      @source_account.make_current

      # Expect any Account instance to receive safe_send with im_reverse_sync
      # (Account.current changes inside switch_account_and_run block)
      expect_any_instance_of(Account).to receive(:safe_send).with(
        :im_reverse_sync,
        :test_operation,
        'test_api_name',
        {}
      ).at_least(:once)

      utility = described_class.new({
        operation: :test_operation,
        model_name: nil,
        entity_api_name: 'test_api_name',
        current_user_email: nil,
        entity_hash: {}
      })

      utility.perform
    end

    it 'should use Account.current when model_class_name is blank' do
      @source_account.make_current

      # Expect any Account instance to receive safe_send with im_reverse_sync
      # (Account.current changes inside switch_account_and_run block)
      expect_any_instance_of(Account).to receive(:safe_send).with(
        :im_reverse_sync,
        :test_operation,
        'test_api_name',
        {}
      ).at_least(:once)

      utility = described_class.new({
        operation: :test_operation,
        model_name: '',
        entity_api_name: 'test_api_name',
        current_user_email: nil,
        entity_hash: {}
      })

      utility.perform
    end
  end
end
