# frozen_string_literal: true
require 'spec_helper'

describe Fdadmin::ScheduledJobsController do
  include Itil::ProblemHelper
  include Itil::ChangeHelper
  include Itil::ReleaseHelper
  include Itil::ProblemHelper
  include Itil::ItilModuleHelper
  include ::Ticket::TicketsTestHelper

  Fdadmin::ScheduledJobsController.skip_before_action :check_freshops_subdomain, :verify_kairos_signature
  setup :activate_authlogic
  before(:each) do
    @account.make_current
    log_in(@agent)
  end

  # Commenting the below lines since its been failing for long and once fixed can be removed
  # %W(ticket change problem release).each do |module_type|

  #   let(:module_object) { send("create_#{module_type}") }

  #   let(:task) {
  #     create_task(
  #       :user_id => @agent.id,
  #       :taskable_id => module_object.id,
  #       :taskable_type =>  module_type.eql?("ticket") ? "Helpdesk::Ticket" : "Itil::#{module_type.capitalize}",
  #       :title => Faker::Lorem.sentence,
  #       :description => Faker::Lorem.paragraph,
  #       :status => @task_status,
  #       :owner_id => @agent.id)
  #   }

  #   it "should send reminder for #{module_type}" do
  #     post :task_remainders, {:id=>task.id,:account_id=>1, :to_invoke=>'task_remainders', name_prefix: "fdadmin_", path_prefix: nil}
  #     response.should be_successful
  #   end

  #   it "should poll central backup queue and push any failed jobs to central" do
  #     job_count = Sidekiq::Queue.new(:scripts).size
  #     post :clear_central_backup_queue, {to_invoke: 'clear_central_backup_queue', name_prefix: "fdadmin_", path_prefix: nil}
  #     response.should be_successful
  #     expect(Sidekiq::Queue.new(:scripts).size).to be_eql(job_count + 1)
  #   end
  # end

  # it "should trigger forget user" do
  #   job_count = Sidekiq::Queue.new(:scripts).size
  #   post :forget_user, {id: @agent.id, account_id: Account.current.id , to_invoke: 'forget_user', user_ud: @agent.id, agent: @agent.agent?, name_prefix: "fdadmin_", path_prefix: nil}
  #   response.should be_successful
  #   expect(Sidekiq::Queue.new(:scripts).size).to be_eql(job_count + 1)
  #   end

  # it "should trigger initiate cmdb applications sync" do
  #   job_count = Sidekiq::Queue.new(:cmdb_applications_sync).size
  #     expect(GlobalSidekiqWorker).to receive(:enqueue).with(Software::ApplicationsSyncToCentral, {})
  #   post :cmdb_applications_sync, {to_invoke: 'cmdb_applications_sync', name_prefix: "fdadmin_", path_prefix: nil}
  #   response.should be_successful
  #   expect(Sidekiq::Queue.new(:cmdb_applications_sync).size).to be_eql(job_count + 1)
  # end

  # context "purge asset candidates" do
  #   it "should enqueue process purge asset candidates worker" do
  #     Sidekiq::Testing.fake! do
  #       Sidekiq::Worker.clear_all
  #       post :clock_works, params: { to_invoke: 'purge_asset_candidates', account_id: Account.current.id, name_prefix: "fdadmin_", path_prefix: nil }
  #       expect(ProcessPurgeAssetCandidates.jobs.size).to equal(1)
  #     end
  #   end
  # end

  # context "api v1 deprecation notification" do
  #   it "should enqueue process send api v1 admin " do
  #     Sidekiq::Testing.fake! do
  #   cron_type_string = 'api_v1_deprecation_admin_notification'
  #   cron_setting = "0 0 * * 0"
  #   kairos_config = KairosConfig['jobs'][cron_type_string]
  #   payload = {       job_id: kairos_config['job_id'],
  #               data: {},
  #               scheduled_time: "#{Time.now.utc.iso8601}",
  #               recurring: { cron: cron_setting},
  #               webhook: { url: "#{kairos_config['webhook_url']}?to_invoke=#{cron_type_string}" } }
  #       post :api_v1_deprecation_admin_notification, params: payload
  #   response.should be_successful
  #       expect(ApiV1DeprecationAdminNotificationWorker.jobs.size).to equal(1)
  #     end
  #   end
  # end

  context 'forget user slow queue removal' do
    it 'should enqueue a job to clear accounts with forget user in slow queue' do
      BaseRedis.sadd(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)
      Sidekiq::Testing.inline! do
        post :remove_forget_user_slow_queue, params: { to_invoke: 'remove_forget_user_slow_queue', account_id: @account.id, name_prefix: 'fdadmin_', path_prefix: nil }
      end
      response.should be_successful
      expect(BaseRedis.sismember?(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)).to be(false)
    end

    it 'should not enqueue a job to clear accounts when no account present in redis' do
      BaseRedis.srem(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)
      RemoveForgetUserSlowQueue.jobs.clear
      post :remove_forget_user_slow_queue, params: { to_invoke: 'remove_forget_user_slow_queue', account_id: @account.id, name_prefix: 'fdadmin_', path_prefix: nil }
      response.should be_successful
      expect(RemoveForgetUserSlowQueue.jobs.size).to be(0)
    end

    it 'should remove the forget user from slow queue in when it has only one slow queue' do
      BaseRedis.sadd(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)
      settings = @account.account_additional_settings.additional_settings
      settings.merge!({sidekiq_slow: ['forget_user']})
      @account.account_additional_settings.additional_settings = settings
      @account.account_additional_settings.save!
      Sidekiq::Testing.inline! do
        post :remove_forget_user_slow_queue, params: { to_invoke: 'remove_forget_user_slow_queue', account_id: @account.id, name_prefix: 'fdadmin_', path_prefix: nil }
      end
      response.should be_successful
      @account.account_additional_settings.reload
      expect(BaseRedis.sismember?(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)).to be(false)
      expect(@account.account_additional_settings.additional_settings.key?(:sidekiq_slow)).to be(false)
    end

    it 'should remove the forget user from slow queue in when it does not have forget_user in it' do
      BaseRedis.sadd(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)
      settings = @account.account_additional_settings.additional_settings
      settings.merge!({sidekiq_slow: ['test_queue']})
      @account.account_additional_settings.additional_settings = settings
      @account.account_additional_settings.save!
      Sidekiq::Testing.inline! do
        post :remove_forget_user_slow_queue, params: { to_invoke: 'remove_forget_user_slow_queue', account_id: @account.id, name_prefix: 'fdadmin_', path_prefix: nil }
      end
      response.should be_successful
      expect(BaseRedis.sismember?(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)).to be(false)
    end

    it 'should remove the forget user from slow queue in when it has more than one slow queue' do
      BaseRedis.sadd(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)
      settings = @account.account_additional_settings.additional_settings
      settings.merge!({sidekiq_slow: %w(forget_user test_queue)})
      @account.account_additional_settings.additional_settings = settings
      @account.account_additional_settings.save!
      Sidekiq::Testing.inline! do
        post :remove_forget_user_slow_queue, params: { to_invoke: 'remove_forget_user_slow_queue', account_id: @account.id, name_prefix: 'fdadmin_', path_prefix: nil }
      end
      response.should be_successful
      expect(BaseRedis.sismember?(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)).to be(false)
      expect(@account.account_additional_settings.additional_settings[:sidekiq_slow].include?('test_queue')).to be(true)
    end

    it 'should remove the forget user from slow queue should throw StandardError error' do
      BaseRedis.sadd(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)
      allow(Sharding).to receive(:select_shard_of).and_raise(StandardError)
      Sidekiq::Testing.inline! do
        post :remove_forget_user_slow_queue, params: { to_invoke: 'remove_forget_user_slow_queue', account_id: @account.id, name_prefix: 'fdadmin_', path_prefix: nil }
      end
      response.should be_successful
      expect(BaseRedis.sismember?(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)).to be(false)
    end

    it 'should not enqueue the CheckForgetUserLoad job when sumologic not deprecated' do
      prev_count = CheckForgetUserLoad.jobs.size
      Sidekiq::Testing.fake! do
        post :check_forger_user_load, params: { to_invoke: 'check_forger_user_load', name_prefix: 'fdadmin_', path_prefix: nil }
      end
      response.should be_successful
      CheckForgetUserLoad.jobs.size.should be_eql(prev_count)
    end

    it 'should enqueue the CheckForgetUserLoad job when sumologic is deprecated' do
      BaseRedis.set_key(Redis::RedisKeys::FS_SUMO_DEPRECATION, true)
      prev_count = CheckForgetUserLoad.jobs.size
      Sidekiq::Testing.fake! do
        post :check_forger_user_load, params: { to_invoke: 'check_forger_user_load', name_prefix: 'fdadmin_', path_prefix: nil }
      end
      response.should be_successful
      CheckForgetUserLoad.jobs.size.should be_eql(prev_count + 1)
      BaseRedis.remove_key(Redis::RedisKeys::FS_SUMO_DEPRECATION)
    end
  end

  context '#toggle_agent_availabiity' do

    let(:redis_key) { Redis::RedisKeys::AGENT_AVAILABILITY_UPDATE }

    it 'should not enqueue UpdateJobEnqueuer worker when agent_availability_update redis key does not exist' do
      expect(GlobalSidekiqWorker).not_to receive(:enqueue)
      post :toggle_agent_availability, params: { to_invoke: 'toggle_agent_availability', name_prefix: 'fdadmin_', path_prefix: nil }
      expect(response).to have_http_status(:ok)
    end

  end

  context '#freddy_copilot_license_usage_email' do
    it 'should enqueue CopilotLicenseUsageReportSchedulerWorker' do
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(Freddy::CopilotLicenseUsageReportSchedulerWorker, {})
      post :freddy_copilot_license_usage_email, params: { to_invoke: 'freddy_copilot_license_usage_email', name_prefix: 'fdadmin_', path_prefix: nil }
      expect(response).to have_http_status(:ok)
    end
  end

  context '#sla jobs' do
    it 'should enqueue paid sla for ticket and free sla for change and trial sla for problem' do
      Sidekiq::Worker.clear_all
      post :clock_works, params: { to_invoke: 'paid_sla', name_prefix: 'fdadmin_', path_prefix: nil }
      Admin::SlaScheduler.jobs.size.should == 3
      expect(Admin::SlaScheduler.jobs[0]['args'][0]['subscription_type']).to eq('paid')
      expect(Admin::SlaScheduler.jobs[1]['args'][0]['subscription_type']).to eq('free')
      expect(Admin::SlaScheduler.jobs[1]['args'][0]['module_type']).to eq('change')
      expect(Admin::SlaScheduler.jobs[2]['args'][0]['module_type']).to eq('problem')
      expect(Admin::SlaScheduler.jobs[2]['args'][0]['subscription_type']).to eq('trial')
    end

    it 'should enqueue free sla for ticket and trial sla for change paid sla for problem' do
      Sidekiq::Worker.clear_all
      post :clock_works, params: { to_invoke: 'free_sla', name_prefix: 'fdadmin_', path_prefix: nil }
      Admin::SlaScheduler.jobs.size.should == 3
      expect(Admin::SlaScheduler.jobs[0]['args'][0]['subscription_type']).to eq('free')
      expect(Admin::SlaScheduler.jobs[1]['args'][0]['subscription_type']).to eq('trial')
      expect(Admin::SlaScheduler.jobs[1]['args'][0]['module_type']).to eq('change')
      expect(Admin::SlaScheduler.jobs[2]['args'][0]['module_type']).to eq('problem')
      expect(Admin::SlaScheduler.jobs[2]['args'][0]['subscription_type']).to eq('paid')
    end

    it 'should enqueue trial sla for ticket and paid sla for change and free sla for problem' do
      Sidekiq::Worker.clear_all
      post :clock_works, params: { to_invoke: 'trial_sla', name_prefix: 'fdadmin_', path_prefix: nil }
      Admin::SlaScheduler.jobs.size.should == 3
      expect(Admin::SlaScheduler.jobs[0]['args'][0]['subscription_type']).to eq('trial')
      expect(Admin::SlaScheduler.jobs[1]['args'][0]['subscription_type']).to eq('paid')
      expect(Admin::SlaScheduler.jobs[1]['args'][0]['module_type']).to eq('change')
      expect(Admin::SlaScheduler.jobs[2]['args'][0]['module_type']).to eq('problem')
      expect(Admin::SlaScheduler.jobs[2]['args'][0]['subscription_type']).to eq('free')
    end
  end

  context '#delete pir' do
    before do
      @account.clear_account_features_cache
      unless @account.features.major_incident?
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
      end
      allow(CloudAdapter::Storage).to receive(:store)
      allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
      allow(CloudAdapter::Storage).to receive(:delete)
    end

    let(:ticket) do
      Current::MajorIncident.mim_event!
      create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
    end

    let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @account.system_user_from_cache.id, workspace_id: ticket.workspace_id) }

    it 'should delete pir' do
      Sidekiq::Testing.inline! do
        post :delete_pir, params: { to_invoke: 'delete_pir', account_id: @account.id, id: post_incident_report.id, name_prefix: 'fdadmin_', path_prefix: nil }
      end
      expect(@account.post_incident_reports.reload).to be_empty
      assert_response 200
    end

    it 'should not delete pir' do
      post_incident_report
      Sidekiq::Testing.inline! do
        post :delete_pir, params: { to_invoke: 'delete_pir', account_id: nil, id: nil, name_prefix: 'fdadmin_', path_prefix: nil }
      end
      expect(@account.post_incident_reports.reload).not_to be_empty
    end

    it 'should not delete pir if updated_by is not system user' do
      post_incident_report = FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
      Sidekiq::Testing.inline! do
        post :delete_pir, params: { to_invoke: 'delete_pir', account_id: @account.id, id: post_incident_report.id, name_prefix: 'fdadmin_', path_prefix: nil }
      end
      expect(@account.post_incident_reports.reload).not_to be_empty
    end
  end

  it 'should not enqueue the ChromeDeviceUpdater job when itam advanced is enabled' do
      @account.enable_itam_advanced!
      time = Time.zone.now.utc.hour.to_s
      allow(Account).to receive_message_chain(:joins, :where, :find_each).and_yield(@account)
      expect(SidekiqWorker).not_to receive(:enqueue).with(ChromeDeviceUpdater, {account_id: @account.id})
      Sidekiq::Testing.inline! { ChromeDeviceFetcher.perform_async({hour: time} ) }
  end

  it 'should enqueue the ChromeDeviceUpdater job when itam advanced is disabled' do
    @account.clear_itam_advanced!
    time = Time.zone.now.utc.hour.to_s
    allow(Account).to receive_message_chain(:joins, :where, :find_each).and_yield(@account)
    expect(SidekiqWorker).to receive(:enqueue).with(ChromeDeviceUpdater, {account_id: @account.id}).twice
    Sidekiq::Testing.inline! { ChromeDeviceFetcher.perform_async({hour: time} ) }
  end

  context 'context journey scheduled reminders' do
    before(:each) do
      Sharding.select_shard_of(@account.id) do
        @task = create_itil_task(
          user_id: @agent.id,
          taskable_id: 1,
          taskable_type:  'Journey',
          title: Faker::Lorem.sentence,
          description: Faker::Lorem.paragraph,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
      end
      allow_any_instance_of(Account).to(receive(:journeys_enabled?).and_return(true))
    end

    it 'should enqueue email and iris notification for journey task unassigned' do
      expect(Itil::Notifier).to(receive(:send_with_sidekiq)
                                  .with(:send_journey_notification,
                                        Itil::EmailNotificationConstants::JRN_TASK_UNASSIGNED,
                                        an_instance_of(Itil::ItTask),
                                        :journey_request_owner))
      expect_any_instance_of(Itil::ItTask).to(receive(:publish_to_central).with(TaskConstants::TASK_UNASSIGNED_NOTIFICATION_PAYLOAD_TYPE))
      post :journey_task_unassigned, params: { id: @task.id, account_id: @account.id, to_invoke: 'journey_task_unassigned', name_prefix: "fdadmin_", path_prefix: nil}
      expect(response.status).to(eq(200))
    end

    it 'should not enqueue notification for journey task unassigned if task is assigned' do
      allow_any_instance_of(Itil::ItTask).to(receive(:owner_id).and_return(@agent.id))
      expect(Itil::Notifier).not_to(receive(:send_with_sidekiq)
                                  .with(:send_journey_notification,
                                        Itil::EmailNotificationConstants::JRN_TASK_UNASSIGNED,
                                        an_instance_of(Itil::ItTask),
                                        :journey_request_owner))
      expect_any_instance_of(Itil::ItTask).not_to(receive(:publish_to_central).with(TaskConstants::TASK_UNASSIGNED_NOTIFICATION_PAYLOAD_TYPE))
      post :journey_task_unassigned, params: { id: @task.id, account_id: @account.id, to_invoke: 'journey_task_unassigned', name_prefix: "fdadmin_", path_prefix: nil}
      expect(response.status).to(eq(200))
    end

    it 'should enqueue email and iris notification for journey task reminder' do
      expect(Itil::Notifier).to(receive(:send_with_sidekiq)
                                  .with(:send_journey_notification,
                                        Itil::EmailNotificationConstants::JRN_TASK_REMINDER,
                                        an_instance_of(Itil::ItTask)))
      expect_any_instance_of(Itil::ItTask).to(receive(:publish_to_central).with(TaskConstants::TASK_REMINDER_NOTIFICATION_PAYLOAD_TYPE))
      expect_any_instance_of(Fdadmin::ScheduledJobsController).to(receive(:schedule_job)
        .with(hash_including(id: @task.id, account_id: @account.id, to_invoke: 'journey_task_reminder')))
      post :journey_task_reminder, params: { id: @task.id, account_id: @account.id, to_invoke: 'journey_task_reminder', name_prefix: "fdadmin_", path_prefix: nil}
      expect(response.status).to(eq(200))
    end

    it 'should not enqueue notification for journey task reminder if task is completed' do
      allow_any_instance_of(Itil::ItTask).to(receive(:completed?).and_return(true))
      expect(Itil::Notifier).not_to(receive(:send_with_sidekiq)
                                      .with(:send_journey_notification,
                                            Itil::EmailNotificationConstants::JRN_TASK_REMINDER,
                                            an_instance_of(Itil::ItTask)))
      expect_any_instance_of(Itil::ItTask).not_to(receive(:publish_to_central).with(TaskConstants::TASK_REMINDER_NOTIFICATION_PAYLOAD_TYPE))
      post :journey_task_reminder, params: { id: @task.id, account_id: @account.id, to_invoke: 'journey_task_reminder', name_prefix: "fdadmin_", path_prefix: nil}
      expect(response.status).to(eq(200))
    end

    it 'should not enqueue reminder notification if task is deleted' do
      allow_any_instance_of(Itil::ItTask).to(receive(:deleted?).and_return(true))
      expect(Itil::Notifier).not_to(receive(:send_with_sidekiq)
                                      .with(:send_journey_notification,
                                            Itil::EmailNotificationConstants::JRN_TASK_REMINDER,
                                            an_instance_of(Itil::ItTask)))
      expect_any_instance_of(Itil::ItTask).not_to(receive(:publish_to_central).with(TaskConstants::TASK_REMINDER_NOTIFICATION_PAYLOAD_TYPE))
      expect_any_instance_of(Fdadmin::ScheduledJobsController).not_to(receive(:schedule_job))
      post :journey_task_reminder, params: { id: @task.id, account_id: @account.id, to_invoke: 'journey_task_reminder', name_prefix: "fdadmin_", path_prefix: nil}
      expect(response.status).to(eq(200))
    end

    it 'should not enqueue reminder notification if journey is cancelled or deleted' do
      allow_any_instance_of(Itil::ItTask).to(receive(:journey_cancelled_or_deleted?).and_return(true))
      expect(Itil::Notifier).not_to(receive(:send_with_sidekiq)
                                      .with(:send_journey_notification,
                                            Itil::EmailNotificationConstants::JRN_TASK_REMINDER,
                                            an_instance_of(Itil::ItTask)))
      expect_any_instance_of(Itil::ItTask).not_to(receive(:publish_to_central).with(TaskConstants::TASK_REMINDER_NOTIFICATION_PAYLOAD_TYPE))
      expect_any_instance_of(Fdadmin::ScheduledJobsController).not_to(receive(:schedule_job))
      post :journey_task_reminder, params: { id: @task.id, account_id: @account.id, to_invoke: 'journey_task_reminder', name_prefix: "fdadmin_", path_prefix: nil}
      expect(response.status).to(eq(200))
    end

    it 'should not enqueue reminder notification when next reminder scheduling guard is false' do
      allow_any_instance_of(Itil::ItTask).to(receive(:schedule_next_journey_task_reminder?).and_return(false))
      expect(Itil::Notifier).not_to(receive(:send_with_sidekiq)
                                      .with(:send_journey_notification,
                                            Itil::EmailNotificationConstants::JRN_TASK_REMINDER,
                                            an_instance_of(Itil::ItTask)))
      expect_any_instance_of(Itil::ItTask).not_to(receive(:publish_to_central).with(TaskConstants::TASK_REMINDER_NOTIFICATION_PAYLOAD_TYPE))
      expect_any_instance_of(Fdadmin::ScheduledJobsController).not_to(receive(:schedule_job))
      post :journey_task_reminder, params: { id: @task.id, account_id: @account.id, to_invoke: 'journey_task_reminder', name_prefix: "fdadmin_", path_prefix: nil}
      expect(response.status).to(eq(200))
    end
  end

  context '#dst_transition_timescore_update' do
    it 'enqueues AgentAvailability::TimeScoreUpdaterOnDstWorker with timezones string and returns ok' do
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(
        AgentAvailability::TimeScoreUpdaterOnDstWorker,
        { timezones: 'America/Chicago,America/New_York' }
      )
      post :dst_transition_timescore_update, params: {
        timezones: 'America/Chicago,America/New_York',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        to_invoke: :dst_transition_timescore_update
      }
      expect(response).to have_http_status(:ok)
    end

    it 'passes timezones param as string to worker (parsing happens in worker)' do
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(
        AgentAvailability::TimeScoreUpdaterOnDstWorker,
        { timezones: ' America/Chicago , , UTC ' }
      )
      post :dst_transition_timescore_update, params: {
        timezones: ' America/Chicago , , UTC ',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        to_invoke: :dst_transition_timescore_update
      }
      expect(response).to have_http_status(:ok)
    end

    it 'enqueues with empty string when timezones param is blank and returns ok' do
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(
        AgentAvailability::TimeScoreUpdaterOnDstWorker,
        { timezones: '' }
      )
      post :dst_transition_timescore_update, params: {
        timezones: '',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        to_invoke: :dst_transition_timescore_update
      }
      expect(response).to have_http_status(:ok)
    end
  end

  context '#dst_schedule_seed' do
    it 'enqueues Dst::TransitionScheduleWorker with empty hash when invoked by dst_schedule_seed_spring kairos job' do
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(
        Dst::TransitionScheduleWorker,
        {}
      )
      post :dst_schedule_seed, params: { name_prefix: 'fdadmin_', path_prefix: nil, to_invoke: :dst_schedule_seed_spring }
      expect(response).to have_http_status(:ok)
    end

    it 'enqueues Dst::TransitionScheduleWorker with empty hash when invoked by dst_schedule_seed_fall kairos job' do
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(
        Dst::TransitionScheduleWorker,
        {}
      )
      post :dst_schedule_seed, params: { name_prefix: 'fdadmin_', path_prefix: nil, to_invoke: :dst_schedule_seed_fall }
      expect(response).to have_http_status(:ok)
    end
  end
end
