# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::ClonedInstanceCleanupWorker, type: :worker, instance_management: true do
  context 'When cloned account is softdeleted' do
    it 'should mark subscription as suspended when organisation is present' do
      RSpec::Mocks.with_temporary_scope do
        @temp = Account.current
        Account.reset_current_account
        account_id = rand(1..100)
        org_id = rand(1..1000)
        allow(Sharding).to receive(:select_shard_of).and_yield
        @mocked_fid_response = Freshid::V2::Models::Account.new({ name: 'test fid account', domain: 'test-fid-account.freshworks.com' })
        @freshid_v2_account = Account.new(full_domain: 'test-fid-account.freshworks.com', id: account_id)
        organisation = Organisation.new(domain: 'test-fid-account.freshworks.com', org_uid: '697389190175064798', name: 'domain clear')
        newrelic_begin_rescue do
          ActiveRecord::Base.connection.execute("insert into organisations(id, org_uid, name, msp_org, domain, created_at, updated_at) values (#{org_id}, '697389190175064798', 'InstanceManagement', 0, 'test-fid-account.freshworks.com', 123, 123)")
          ActiveRecord::Base.connection.execute("insert into org_accounts(id, org_id, account_id, created_at, updated_at) values (457, #{org_id}, #{account_id}, 123, 123)")
        end
        org_accounts = OrgAccount.where(account_id: account_id, org_id: org_id)
        subscription = Subscription.new(state: 'active', subscription_plan_id: 14, account_id: account_id)
        allow(Account).to receive(:current).and_return(@freshid_v2_account)
        allow_any_instance_of(Account).to receive(:subscription).and_return(subscription)
        allow_any_instance_of(Account).to receive(:organisation).and_return(organisation)
        allow_any_instance_of(Organisation).to receive(:org_accounts).and_return(org_accounts)
        allow(Freshid::V2::Models::Account).to receive(:find_by_domain).and_return(@mocked_fid_response)
        allow(Account).to receive(:find_by).and_return(@freshid_v2_account)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        described_class.new.perform({account_id: @freshid_v2_account.id })
        expect(subscription.state).to eq('suspended')
      ensure
        @temp.make_current
      end
    end

    it 'should mark subscription as suspended when organisation is nil' do
      RSpec::Mocks.with_temporary_scope do
        @temp = Account.current
        Account.reset_current_account
        account_id = rand(1..100)
        allow(Sharding).to receive(:select_shard_of).and_yield
        @mocked_fid_response = Freshid::V2::Models::Account.new({ name: 'test fid account', domain: 'test-fid-account.freshworks.com' })
        @freshid_v2_account = Account.new(full_domain: 'test-fid-account.freshworks.com', id: account_id)
        subscription = Subscription.new(state: 'active', subscription_plan_id: 14, account_id: account_id)
        allow_any_instance_of(Account).to receive(:subscription).and_return(subscription)
        allow_any_instance_of(Account).to receive(:organisation).and_return(nil)
        allow(Account).to receive(:find_by).and_return(@freshid_v2_account)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow(Account).to receive(:current).and_return(@freshid_v2_account)
        described_class.new.perform({account_id: @freshid_v2_account.id })
        expect(subscription.state).to eq('suspended')
      ensure
        @temp.make_current
      end
    end

    it 'should mark subscription as suspended when org accounts are not present' do
      RSpec::Mocks.with_temporary_scope do
        @temp = Account.current
        Account.reset_current_account
        account_id = rand(1..100)
        org_id = rand(1..1000)
        allow(Sharding).to receive(:select_shard_of).and_yield
        @mocked_fid_response = Freshid::V2::Models::Account.new({ name: 'test fid account', domain: 'test-fid-account.freshworks.com' })
        @freshid_v2_account = Account.new(full_domain: 'test-fid-account.freshworks.com', id: account_id)
        organisation = Organisation.new(domain: 'test-fid-account.freshworks.com', org_uid: '697389190175064798', name: 'domain clear')
        newrelic_begin_rescue do
          ActiveRecord::Base.connection.execute("insert into organisations(id, org_uid, name, msp_org, domain, created_at, updated_at) values (#{org_id}, '697389190175064798', 'InstanceManagement', 0, 'test-fid-account.freshworks.com', 123, 123)")
          ActiveRecord::Base.connection.execute("insert into org_accounts(id, org_id, account_id, created_at, updated_at) values (457, #{org_id}, #{account_id}, 123, 123)")
        end
        org_accounts = nil
        subscription = Subscription.new(state: 'active', subscription_plan_id: 14, account_id: account_id)
        allow_any_instance_of(Account).to receive(:subscription).and_return(subscription)
        allow_any_instance_of(Account).to receive(:organisation).and_return(organisation)
        allow_any_instance_of(Organisation).to receive(:org_accounts).and_return(org_accounts)
        allow(Freshid::V2::Models::Account).to receive(:find_by_domain).and_return(@mocked_fid_response)
        allow(Account).to receive(:find_by).and_return(@freshid_v2_account)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow(Account).to receive(:current).and_return(@freshid_v2_account)
        described_class.new.perform({account_id: @freshid_v2_account.id })
        expect(subscription.state).to eq('suspended')
      ensure
        @temp.make_current
      end
    end

    it 'should not destroy instance if instance is blank' do
      allow_any_instance_of(Account).to receive(:current_instance).and_return(nil)
      InstanceManagement::ClonedDestroyWorker.new.perform({ account_id: Account.current.id, target_instance_id: rand(1..100) })
      cloned_instance = Account.current.current_instance
      expect(cloned_instance).to be_nil
    end

    it 'should not destroy instance if instance is prod' do
      cloned_instance = Account.current.current_instance || InstanceManagement::ClonedInstance.create_default_instance
      cloned_instance.status = 2
      cloned_instance.save
      InstanceManagement::ClonedDestroyWorker.new.perform({ account_id: Account.current.id, target_instance_id: cloned_instance.id })
      cloned_instance = Account.current.current_instance
      status = cloned_instance.status
      expect(status).to eq('completed')
    end

    it 'should not destroy instance if instance is not in soft deleted state' do
      RSpec::Mocks.with_temporary_scope do
        temp = Account.current
        cloned_instance = Account.current.current_instance || InstanceManagement::ClonedInstance.create_default_instance
        cloned_instance.status = 2
        cloned_instance.save
        cloned_account = Account.find_by(name: 'Cloned account') || create_new_esm_account('Cloned account', 'clone-test')
        cloned_account.make_current
        cloned_instance = FactoryBot.create(:cloned_instance, { source_account_id: temp.id, parent_account_id: temp.id, cloned_account_id:  cloned_account.id })
        cloned_instance.status = 2
        cloned_instance.save
        InstanceManagement::ClonedDestroyWorker.new.perform({ account_id: cloned_account.id, target_instance_id: cloned_instance.id })
        cloned_instance = Account.current.current_instance
        status = cloned_instance.status
        expect(status).to eq('completed')
      ensure
        temp.make_current
      end
    end

    it 'should destroy instance if instance is in soft deleted state' do
      RSpec::Mocks.with_temporary_scope do
        temp = Account.current
        cloned_instance = Account.current.current_instance || InstanceManagement::ClonedInstance.create_default_instance
        cloned_instance.status = 2
        cloned_instance.save
        cloned_account = Account.find_by(name: 'Cloned account') || create_new_esm_account('Cloned account', 'clone-test')
        cloned_account.make_current
        cloned_instance = FactoryBot.create(:cloned_instance, { source_account_id: temp.id, parent_account_id: temp.id, cloned_account_id:  cloned_account.id })
        cloned_instance.status = 7
        cloned_instance.save
        allow_any_instance_of(InstanceManagement::Helper::DestroyClonedInstance).to receive(:perform).and_return(true)
        InstanceManagement::ClonedDestroyWorker.new.perform({ account_id: cloned_account.id, target_instance_id: cloned_instance.id })
        status = cloned_instance.reload.status
        expect(status).to eq('trashed')
      ensure
        temp.make_current
      end
    end
  end
end
