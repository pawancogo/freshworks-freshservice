# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/status_page/spec/helpers/status_page/configs_helper.rb')

describe FreshdeskCore::Model do
  include Catalog::ItemHelper
  include Itil::BusinessObject::LegoUtil
  include StatusPage::ConfigsHelper

  before(:each) do
    allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return('')
    mock_response = Faraday::Response.new(status: 200, body: {})
    allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
  end

  it 'should delete ams account data' do
    new_account = create_test_account
    new_account.make_current
    Config.alert_management = {
      ams_account_id: rand(1..10),
      secret: SecureRandom.hex(140),
      url: SecureRandom.hex(140),
      workspace: Workspace.new(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    }
    # this expectation will be set from ensure block when we call destroy_account definition from spec/support/account_helper.rb
    # AccountHelper is being included in spec_helper itself.
    expect(Ams::AccountDeleter).to receive(:enqueue)
  ensure
    allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true)
    destroy_account(new_account)
    @account.make_current
  end

  it 'should not delete ams account data' do
    new_account = create_test_account
    new_account.make_current
    expect(Ams::AccountDeleter).to receive(:enqueue).never
  ensure
    allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true)
    destroy_account(new_account)
    @account.make_current
  end

  it 'should delete user from inline manual' do
    new_account = create_test_account
    new_account.make_current
    allow_any_instance_of(User).to receive(:analytics_disabled?).and_return(false)
    Account.current.clear_analytics_disabled! if Account.current.analytics_disabled?
    allow(Rails.env).to receive(:production?).and_return(true)
  ensure
    destroy_account(new_account)
    @account.make_current
    expect { new_account.reload }.to raise_error ActiveRecord::RecordNotFound
  end

  context 'when status page config is present' do
    it 'should delete status page account data' do
      new_account = create_test_account
      new_account.make_current
      save_status_page_config
      allow(StatusPage::AccountDeleter).to receive(:enqueue)
      remove_status_page_data
      expect(StatusPage::AccountDeleter).to receive(:enqueue).with(StatusPage.account_config.config[:account_id]).once
    ensure
      allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true)
      destroy_account(new_account)
      @account.make_current
    end
  end

  context 'when status page config is not present' do
    it 'should not delete status page account data' do
      new_account = create_test_account
      new_account.make_current
      allow(StatusPage::AccountDeleter).to receive(:enqueue)
      remove_status_page_data
      expect(StatusPage::AccountDeleter).not_to receive(:enqueue)
    ensure
      allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true)
      destroy_account(new_account)
      @account.make_current
    end
  end

  it 'should delete itil_files account data for - sandbox' do
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    attachment = @account.itil_attachments.build({
      content: file
    })
    attachment.description = "public"
    attachment.attachable_type = "Image Upload"
    attachment.save
    allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(true)
    allow_any_instance_of(Account).to receive(:catalog_item_icon_sb?).and_return(true)
    allow_any_instance_of(Itil::Attachment).to receive(:attachable_type).and_return('Catalog::Item')
    delete_itil_files(@account)
    @account.itil_attachments.count.should be_eql(1)
  end

  it 'should delete itil_files account data for - prod' do
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    attachment = @account.itil_attachments.build({
      content: file
    })
    attachment.description = "public"
    attachment.attachable_type = "Image Upload"
    attachment.save
    delete_itil_files(@account)
    @account.itil_attachments.count.should be_eql(1)
  end

  context 'communications' do
    it 'should call cloudadapter::storage to bulk delete communications at account level path' do
      allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true)
      prefix = "#{Account.current.id}/"
      expect_any_instance_of(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).with(prefix, S3_CONFIG[:communications_bucket])
      purge_communications_s3_data(@account)
    end
  end

  describe 'post_incident_reports' do
    it 'should call CloudAdapter::Storage to bulk delete post_incident_reports at account level path' do
      allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true)
      prefix = "#{Digest::SHA256.hexdigest(Account.current.id.to_s)}/"
      expect_any_instance_of(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).with(prefix, S3_CONFIG[:post_incident_reports_bucket])
      purge_post_incident_reports_s3_data(@account)
    end
  end

  context 'e_signature' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
    end

    it 'should delete the FUP related keys for cloned account' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      limit_key = Redis::RedisKeys::FUP_LIMIT % { account_id: Account.current.id, model_name: :helpdesk_ticket }
      counter_key = Redis::RedisKeys::FUP_COUNTER % { account_id: Account.current.id, model_name: :helpdesk_ticket }
      BaseRedis.set_key(limit_key, 4)
      BaseRedis.set_key(counter_key, 3)
      clear_fup_redis_keys(@account)
      expect(BaseRedis.get_key(limit_key)).to be_nil
      expect(BaseRedis.get_key(counter_key)).to be_nil
    end
  end

  context 'instance_management' do
    it 'should delete config sets and configurations' do
      new_account = create_test_account
      new_account.make_current
      current_instance = FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed' })
      FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: current_instance.id})
    ensure
      destroy_account(new_account)
      @account.make_current
    end
  end

  context 'conversation_data_store' do
    it 'should delete conv_store_account on account destroy' do
      new_account = create_test_account
      new_account.make_current
      allow_any_instance_of(Account).to receive(:conv_store_id).and_return(rand(10**12))
      allow_any_instance_of(CdsProxy).to receive(:call).and_return(Faraday::Response.new(status: 201))
    ensure
      destroy_account(new_account)
      @account.make_current
    end

    it 'should not delete conv_store_account on account destroy when conv_store_id is not present' do
      new_account = create_test_account
      new_account.make_current
    ensure
      destroy_account(new_account)
      @account.make_current
    end
  end

  context 'devops_platform' do
    it 'should delete devops account if devops_feature is present and not sandbox account' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(true)
      allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(false)
      expect(DevopsPlatform::Public::AccountService).to receive(:delete)
      remove_devops_account(@account)
    end

    it 'should not delete devops account if devops_feature is not present and not sandbox account' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(false)
      allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(false)
      expect(DevopsPlatform::Public::AccountService).to receive(:delete).never
      remove_devops_account(@account)
    end

    it 'should not delete devops account if devops_feature is not present and sandbox account' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(false)
      allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
      expect(DevopsPlatform::Public::AccountService).to receive(:delete).never
      remove_devops_account(@account)
    end

    it 'should not delete devops account if devops_feature is present and sandbox account' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(true)
      allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
      expect(DevopsPlatform::Public::AccountService).to receive(:delete).never
      remove_devops_account(@account)
    end
  end

  describe '#remove_business_hour_timescores_from_redis' do
    context 'when itsm_agent_availability? is false' do
      it 'does nothing' do
        allow(@account).to receive(:itsm_agent_availability?).and_return(false)
        expect(BusinessHour::RemoveAccountTimescores).not_to receive(:new)
        expect(ShardMapping).not_to receive(:find)
        remove_business_hour_timescores_from_redis(@account)
      end
    end

    context 'when itsm_agent_availability? is true' do
      let(:shard_double) { double('Shard', shard_name: 'shard_1') }

      before do
        allow(@account).to receive(:itsm_agent_availability?).and_return(true)
        allow(ShardMapping).to receive(:find).with(@account.id).and_return(shard_double)
      end

      it 'calls the service when itsm_agent_availability? is true' do
        expect(ShardMapping).to receive(:find).with(@account.id)
        expect(BusinessHour::RemoveAccountTimescores).to receive(:new)
          .with(account_id: @account.id, shard_name: 'shard_1').and_call_original

        remove_business_hour_timescores_from_redis(@account)
      end
    end
  end
  context '#appcues for deleting the accounts users' do
    it 'should delete user from appcues' do
      new_account = create_test_account
      new_account.make_current
      allow_any_instance_of(User).to receive(:analytics_disabled?).and_return(false)
      Account.current.clear_analytics_disabled! if Account.current.analytics_disabled?
      allow(Rails.env).to receive(:production?).and_return(true)
      allow_any_instance_of(Account::AppcuesUserDeleteWorker).to receive(:make_gdpr_deletion_request).and_return(true)
      worker_args = nil
      allow(GlobalSidekiqWorker).to receive(:enqueue) do |worker_class, args|
        if worker_class == Account::AppcuesUserDeleteWorker
          worker_args = args
          Account::AppcuesUserDeleteWorker.new.perform(args)
        end
      end
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(Account::AppcuesUserDeleteWorker, hash_including(:user_ids))
    ensure
      destroy_account(new_account)
      @account.make_current
      expect { new_account.reload }.to raise_error ActiveRecord::RecordNotFound
      expect(worker_args).to have_key(:user_ids)
      expect(worker_args[:user_ids]).to be_an(Array)
      expect(worker_args[:user_ids]).not_to be_empty
    end

  end

  context 'intelligent_assignment' do
    it 'should delete irp service data if route_iq_enabled? is true' do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      expect(IntelligentAssignment::Public::AccountService).to receive(:execute).with(operation: 'delete')
      send(:delete_irp_service_data, @account)
    end

    it 'should not delete irp service data if route_iq_enabled? is false' do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
      expect(IntelligentAssignment::Public::AccountService).to receive(:execute).never
      send(:delete_irp_service_data, @account)
    end

    it 'logs error and re-raises exception when AccountService.execute fails' do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)

      error = StandardError.new('Route-IQ delete failed')
      allow(IntelligentAssignment::Public::AccountService).to receive(:execute).with(operation: 'delete').and_raise(error)

      expect(IntelligentAssignment::Logger).to receive(:log_error).with(
        exception: error,
        description: "Route-IQ data sync failed delete account",
        current_account_id: @account.id
      )

      expect { send(:delete_irp_service_data, @account) }.to raise_error(StandardError, 'Route-IQ delete failed')
    end
  end

  describe '#clear_doc_signature_requests' do
    let(:account_double) { @account }

    context 'when there are no awaiting signatures' do
      it 'does nothing when sign_request_ids is blank' do
        scope_double = double('SignatureRequest::Scope')
        allow(account_double).to receive(:signature_requests).and_return(scope_double)
        allow(scope_double).to receive(:active).and_return(scope_double)
        allow(scope_double).to receive(:awaiting_signature).and_return(scope_double)
        allow(scope_double).to receive(:pluck).with(:sign_request_id).and_return([])

        expect(SidekiqWorker).not_to receive(:enqueue)

        clear_doc_signature_requests(account_double)
      end
    end

    context 'when there are awaiting signatures' do
      it 'enqueues cancel for unique sign_request_ids' do
        ids = [111, 222, 222]
        scope_double = double('SignatureRequest::Scope')
        allow(account_double).to receive(:signature_requests).and_return(scope_double)
        allow(scope_double).to receive(:active).and_return(scope_double)
        allow(scope_double).to receive(:awaiting_signature).and_return(scope_double)
        allow(scope_double).to receive(:pluck).with(:sign_request_id).and_return(ids)

        expect(SidekiqWorker).to receive(:enqueue).with(
          ESignature::SignatureDestroyRequester,
          hash_including(sign_request_ids: ids.uniq, action: :cancel)
        )

        clear_doc_signature_requests(account_double)
      end
    end
  end
end
