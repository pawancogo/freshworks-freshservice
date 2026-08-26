# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::Core::DetachedAccountCloner, type: :lib, instance_management: true do
  describe '#clone' do
    let(:cloner) { described_class.new }
    let(:account) { Account.current }
    let(:user) { User.first }
    let(:clone_params) do
      {
        account_id: account.id,
        agent_email: user.email,
        target_domain: 'test-domain',
        different_dest_pod: false
      }
    end

    before do
      allow(Sharding).to receive(:select_shard_of).and_yield
      allow(Account).to receive(:fetch_by_id).with(account.id).and_return(account)
      allow(account).to receive(:make_current).and_return(account)
      allow(Rails.logger).to receive(:info)
      allow(Rails.logger).to receive(:error)
    end

    context 'when im_detached_clone is not enabled' do
      before do
        allow(account).to receive(:im_detached_clone?).and_return(false)
        allow(account).to receive(:enable_im_detached_clone!)
      end

      context 'and enable_im_detached_clone! succeeds' do
        before do
          allow(account).to receive(:im_detached_clone?).and_return(false, true) # First false, then true after enable
          allow(cloner).to receive(:enqueue_detach_clone_job)
        end

        it 'should enable im_detached_clone and proceed with cloning' do
          expect(account).to receive(:enable_im_detached_clone!)
          expect(cloner).to receive(:enqueue_detach_clone_job)

          cloner.clone(clone_params)
        end
      end

      context 'and enable_im_detached_clone! fails' do
        before do
          allow(account).to receive(:im_detached_clone?).and_return(false, false) # Remains false after enable attempt
        end

        it 'should log error and return early' do
          expect(account).to receive(:enable_im_detached_clone!)
          expect(Rails.logger).to receive(:error).with("Clone process aborted: im_detached_clone not enabled for #{account.id}")
          expect(cloner).not_to receive(:enqueue_detach_clone_job)

          result = cloner.clone(clone_params)
          expect(result).to be_nil
        end
      end
    end

    context 'when im_detached_clone is already enabled' do
      before do
        allow(account).to receive(:im_detached_clone?).and_return(true)
        allow(cloner).to receive(:enqueue_detach_clone_job)
      end

      it 'should not try to enable it again and proceed with cloning' do
        expect(account).not_to receive(:enable_im_detached_clone!)
        expect(cloner).to receive(:enqueue_detach_clone_job)

        cloner.clone(clone_params)
      end
    end

    context 'when target_domain is nil' do
      before do
        clone_params[:target_domain] = nil
        allow(account).to receive(:im_detached_clone?).and_return(true)
        allow(cloner).to receive(:enqueue_detach_clone_job)
      end

      it 'should default to "fs-test"' do
        expect(cloner).to receive(:enqueue_detach_clone_job).with(
          account,
          user.email,
          'fs-test',
          false,
          clone_params[:request_params]
        )

        cloner.clone(clone_params)
      end
    end

    it 'should log the account_id' do
      allow(account).to receive(:im_detached_clone?).and_return(true)
      allow(cloner).to receive(:enqueue_detach_clone_job)

      expect(Rails.logger).to receive(:info).with("Account_id: #{account.id}")

      cloner.clone(clone_params)
    end
  end

  describe '#enqueue_detach_clone_job (private method testing)' do
    let(:cloner) { described_class.new }
    let(:account) { Account.current }
    let(:user) { User.first }
    let(:agent_email) { user.email }
    let(:target_domain) { 'test-domain' }
    let(:different_dest_pod) { false }
    let(:request_params) { { key: 'value' } }

    before do
      allow(account.users).to receive(:find_by).with(email: agent_email).and_return(user)
      allow(user).to receive(:make_current).and_return(user)
      allow(InstanceManagement::ClonedInstance).to receive(:create_default_instance)
      allow(Rails.logger).to receive(:info)
    end

    context 'when cloned_instance creation succeeds' do
      let(:cloned_instance) { FactoryBot.build(:cloned_instance) }

      before do
        allow(account).to receive(:cloned_instance).and_return(cloned_instance)
        allow(cloned_instance).to receive(:blank?).and_return(false)
      end

      context 'when different_dest_pod is false' do
        before do
          cloned_instance_mock = instance_double(InstanceManagement::ClonedInstance)
          allow(InstanceManagement::ClonedInstance).to receive(:new).and_return(cloned_instance_mock)
          allow(cloned_instance_mock).to receive(:save!).and_return(true)
        end

        it 'should create cloned instance with detached_clone: true only' do
          expected_additional_data = { detached_clone: true }

          expect(InstanceManagement::ClonedInstance).to receive(:new).with(
            hash_including(additional_data: expected_additional_data)
          )

          cloner.send(:enqueue_detach_clone_job, account, agent_email, target_domain, different_dest_pod, request_params)
        end
      end

      context 'when different_dest_pod is true' do
        let(:different_dest_pod) { true }
        let(:cloned_instance_mock) { instance_double(InstanceManagement::ClonedInstance, id: 123) }

        before do
          allow(InstanceManagement::ClonedInstance).to receive(:new).and_return(cloned_instance_mock)
          allow(cloned_instance_mock).to receive(:save!).and_return(true)
          allow($redis_others).to receive(:set)
          allow($redis_others).to receive(:expire)
        end

        it 'should create cloned instance with both detached_clone and cross_pod flags' do
          expected_additional_data = { detached_clone: true, cross_pod: true }

          expect(InstanceManagement::ClonedInstance).to receive(:new).with(
            hash_including(additional_data: expected_additional_data)
          )

          cloner.send(:enqueue_detach_clone_job, account, agent_email, target_domain, different_dest_pod, request_params)
        end

        it 'should store request_params in Redis with proper key and expiration' do
          redis_key = Itil::RedisKeys::IM_CROSS_POD_SIGN_UP_PARAMS % { account_id: account.id, cloned_instance_id: 123 }

          expect($redis_others).to receive(:set).with(redis_key, request_params.to_json)
          expect($redis_others).to receive(:expire).with(redis_key, 24.hours.second.to_i)

          cloner.send(:enqueue_detach_clone_job, account, agent_email, target_domain, different_dest_pod, request_params)
        end
      end

      context 'testing cloned instance attributes' do
        let(:cloned_instance_mock) { instance_double(InstanceManagement::ClonedInstance) }

        before do
          allow(InstanceManagement::ClonedInstance).to receive(:new).and_return(cloned_instance_mock)
          allow(cloned_instance_mock).to receive(:save!).and_return(true)
        end

        it 'should create cloned instance with correct attributes' do
          expect(InstanceManagement::ClonedInstance).to receive(:new).with({
            name: target_domain,
            description: "Custom clone for #{account.name}",
            clone_type: InstanceManagement::ClonedInstance.clone_types[:test_instance],
            status: InstanceManagement::ClonedInstance.statuses[:in_progress],
            created_by: user.api_name,
            updated_by: user.api_name,
            source_account_id: account.id,
            parent_account_id: account.id,
            additional_data: { detached_clone: true }
          })

          cloner.send(:enqueue_detach_clone_job, account, agent_email, target_domain, different_dest_pod, request_params)
        end
      end

      context 'when save! returns true' do
        let(:cloned_instance_mock) { instance_double(InstanceManagement::ClonedInstance) }

        before do
          allow(InstanceManagement::ClonedInstance).to receive(:new).and_return(cloned_instance_mock)
          allow(cloned_instance_mock).to receive(:save!).and_return(true)
        end

        it 'should log success message' do
          expect(Rails.logger).to receive(:info).with("Success! Custom cloned instance created for #{account.id}")

          cloner.send(:enqueue_detach_clone_job, account, agent_email, target_domain, different_dest_pod, request_params)
        end
      end

      context 'when save! returns something other than true' do
        let(:cloned_instance_mock) { instance_double(InstanceManagement::ClonedInstance) }

        before do
          allow(InstanceManagement::ClonedInstance).to receive(:new).and_return(cloned_instance_mock)
          allow(cloned_instance_mock).to receive(:save!).and_return(false)
        end

        it 'should not log success message' do
          expect(Rails.logger).not_to receive(:info).with("Success! Custom cloned instance created for #{account.id}")

          cloner.send(:enqueue_detach_clone_job, account, agent_email, target_domain, different_dest_pod, request_params)
        end
      end
    end

    context 'when cloned_instance creation fails' do
      before do
        allow(account).to receive(:cloned_instance).and_return(nil)
      end

      it 'should log error and return early' do
        expect(Rails.logger).to receive(:info).with("Clone job aborted: Failed to create default instance: #{account.id}")
        expect(InstanceManagement::ClonedInstance).not_to receive(:new)

        result = cloner.send(:enqueue_detach_clone_job, account, agent_email, target_domain, different_dest_pod, request_params)
        expect(result).to be_nil
      end
    end

    context 'when cloned_instance is blank' do
      before do
        cloned_instance = FactoryBot.build(:cloned_instance)
        allow(account).to receive(:cloned_instance).and_return(cloned_instance)
        allow(cloned_instance).to receive(:blank?).and_return(true)
      end

      it 'should log error and return early' do
        expect(Rails.logger).to receive(:info).with("Clone job aborted: Failed to create default instance: #{account.id}")
        expect(InstanceManagement::ClonedInstance).not_to receive(:new)

        result = cloner.send(:enqueue_detach_clone_job, account, agent_email, target_domain, different_dest_pod, request_params)
        expect(result).to be_nil
      end
    end
  end
end
