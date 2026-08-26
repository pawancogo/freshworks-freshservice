# frozen_string_literal: true
require 'spec_helper'

describe Fdadmin::AccountToolsController do
  Fdadmin::AccountToolsController.skip_before_action :check_freshops_subdomain, :verify_signature
  before(:each) do
    @request.env["HTTP_ACCEPT"] = "application/json"
    @account.make_current
  end

  describe 'validate global blacklisted ip API' do
    before :each do
      ips = GlobalBlacklistedIp.first
      ips.ip_list = ['192.22.23.45'] * 100
      ips.save!
    end

    it 'should return full ip list when params has full list true' do
      get :index, params: { full_list: true, name_prefix: 'fdadmin_', path_prefix: nil, format: 'json'}
      expect(response.code).to be_eql('200')
      expect(JSON.parse(response.body)['list']).to be_eql(GlobalBlacklistedIp.first.ip_list)
    end

    it 'should return paginated ip list when params has full list false' do
      get :index, params: { full_list: false, name_prefix: 'fdadmin_', path_prefix: nil, format: 'json'}
      expect(response.code).to be_eql('200')
      expect(JSON.parse(response.body)['list'].size).to be_eql(30)
      expect(JSON.parse(response.body)['total_count'].to_i).to be_eql(100)
    end

    it 'should return paginated ip list when params has full list key not present' do
      get :index, params: { name_prefix: 'fdadmin_', path_prefix: nil, format: 'json'}
      expect(response.code).to be_eql('200')
      expect(JSON.parse(response.body)['list'].size).to be_eql(30)
      expect(JSON.parse(response.body)['total_count'].to_i).to be_eql(100)
    end
  end

  describe 'validate the migration API are working' do
    before :each do
      allow(controller).to receive(:verify_signature).and_return(true)
    end

    it 'should success response when lhm migration and enqueues lhm migration job in sidekiq' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        lhm_migration: 'true',
        rds_instance: 'staging3-new',
        shard: 'shard_1',
        code_id: '12122',
        code_path: 's3://fs-supreme/test/test.rb',
        stride: 10000,
        throttle: 200
      }
      code = "class RunMigrations\n   class << self\n     def run_script(args)\n   puts \"successfully migrated\"\n     end\n   end\nend\n"
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(CloudAdapter::Storage).to receive(:read).and_return(code)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        post :run_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should failed response when lhm migration and enqueues lhm migration job in sidekiq and raises bottleneck' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        lhm_migration: 'true',
        rds_instance: 'staging3-new',
        shard: 'shard_1',
        code_id: '12122',
        code_path: 's3://fs-supreme/test/test.rb',
        stride: 10000,
        throttle: 200
      }
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_return(true)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        post :run_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should success response when heavy migration and enqueues heavy migration job in sidekiq' do
      params = {
        id: 123,
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        shard: 'shard_1',
        code_id: '12122',
        code_path: 's3://fs-supreme/test/test.rb',
      }
      code = "class RunMigrations\n   class << self\n     def run_script(args)\n   puts \"successfully migrated\"\n     end\n   end\nend\n"
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(CloudAdapter::Storage).to receive(:read).and_return(code)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        post :run_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should error response when heavy migration and enqueues heavy migration job in sidekiq and throws infra rds bottleneck error' do
      params = {
        id: 123,
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        shard: 'shard_1',
        code_id: '12122',
        code_path: 's3://fs-supreme/test/test.rb',
      }
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_return(true)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        post :run_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should error response when heavy migration and enqueues heavy migration job in sidekiq and throws sidekiq shutdown error' do
      params = {
        id: 123,
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        shard: 'shard_1',
        code_id: '12122',
        code_path: 's3://fs-supreme/test/test.rb',
      }
      allow(InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_raise(Sidekiq::Shutdown)
      expect { Scripts::RunHeavyMigrations.new.perform(params) }.to raise_error(Sidekiq::Shutdown)
    end

    it 'should error response when lhm migration and enqueues lhm migration job in sidekiq and throws sidekiq shutdown error' do
      params = {
        id: 123,
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        lhm_migration: 'true',
        rds_instance: 'staging3-new',
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        shard: 'shard_1',
        code_id: '12122',
        code_path: 's3://fs-supreme/test/test.rb',
      }
      allow_any_instance_of(Scripts::RunLhmMigrations).to receive(:run_migrations).and_raise(Sidekiq::Shutdown)
      expect { Scripts::RunLhmMigrations.new.perform(params) }.to raise_error(Sidekiq::Shutdown)
    end

    it 'should error response when lhm migration and enqueues lhm migration job in sidekiq and throws sidekiq shutdown error' do
      begin
        params = {
          id: 123,
          subdomain: 'fsopspoduseast1',
          name_prefix: 'fdadmin_',
          path_prefix: nil,
          lhm_migration: 'true',
          rds_instance: 'staging3-new',
          digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
          shard: 'shard_1',
          code_id: '12122',
          code_path: 's3://fs-supreme/test/test.rb',
        }
        $redis_others.sadd('FS_LHM_MIGRATION_staging3-new', true)
        response_val = double('Response', code: 200, body: { success: true }.to_json)
        allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
        Scripts::RunLhmMigrations.new.perform(params)
        expect(Scripts::RunLhmMigrations).to_not receive(:run_migrations)
      ensure
        $redis_others.srem('FS_LHM_MIGRATION_staging3-new', true)
      end
    end

    it 'should error response when lhm migration and enqueues lhm migration job in sidekiq and throws args as empty' do
      params = {
        id: 123,
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        lhm_migration: 'true',
        rds_instance: 'staging3-new',
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        shard: 'shard_1',
        code_id: '12122',
        code_path: 's3://fs-supreme/test/test.rb',
      }
      allow_any_instance_of(Scripts::RunLhmMigrations).to receive(:run_migrations).and_return({})
      expect { Scripts::RunLhmMigrations.new.perform(params) }.to_not raise_error
    end

    it 'should error response when heavy migration and enqueues heavy migration job in sidekiq and throws args as empty' do
      params = {
        id: 123,
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        shard: 'shard_1',
        code_id: '12122',
        code_path: 's3://fs-supreme/test/test.rb',
      }
      allow_any_instance_of(Scripts::RunHeavyMigrations).to receive(:run_migrations).and_return({})
      expect { Scripts::RunHeavyMigrations.new.perform(params) }.to_not raise_error
    end

    it 'should error response when heavy migration and enqueues heavy migration job in sidekiq and throws enqueued jobs high error' do
      params = {
        id: 123,
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        shard: 'shard_1',
        code_id: '12122',
        code_path: 's3://fs-supreme/test/test.rb',
      }
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      item = {'args' => [{'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}
      job = Sidekiq::Job.new(item, 'adhoc_backend_migration')
      mig_job = Sidekiq::Job.new(item, 'adhoc_mig_downstream')
      allow(Sidekiq::Queue).to receive(:new).with('adhoc_backend_migration').and_return([job])
      allow(Sidekiq::Queue).to receive(:new).with('adhoc_mig_downstream').and_return([mig_job])
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        post :run_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should success response with valid table name, column clount and values' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        model_name: 'Cmdb::Application'
      }
      get :get_lhm_migration_stats, params: params
      expect(response.status).to eq(200)
      expect(JSON.parse(response.body)['status']).to be_eql('success')
      expect(JSON.parse(response.body)['total_column_count']).to be_eql(30)
      expect(JSON.parse(response.body)['trigger_present']).to be_eql('false')
      expect(JSON.parse(response.body)['table_name']).to be_eql('cmdb_applications')
    end

    it 'should success response with valid table name, column clount and values and trigger present' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        model_name: 'Helpdesk::Ticket'
      }
      get :get_lhm_migration_stats, params: params
      expect(response.status).to eq(200)
      expect(JSON.parse(response.body)['status']).to be_eql('success')
      expect(JSON.parse(response.body)['total_column_count']).to be_eql(31)
      expect(JSON.parse(response.body)['trigger_present']).to be_eql('true')
      expect(JSON.parse(response.body)['table_name']).to be_eql('helpdesk_tickets')
    end

    it 'should error response with incorrect model name' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        model_name: 'Cmdb::Appl'
      }
      get :get_lhm_migration_stats, params: params
      expect(response.status).to eq(200)
      expect(JSON.parse(response.body)['status']).to be_eql('failed')
      expect(JSON.parse(response.body)['message']).to be_eql('NameError - uninitialized constant Cmdb::Appl')
    end

    it 'should kill migration with migration id ' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        migration_run_id: 50000800363,
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        region: 'US',
        reason: 'Stopped by user',
        stop_temporarily: false
      }
      busy_job = [['pid', 'tid', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'id' => '50000800363', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should kill migration with migration shard name ' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        migration_shard: 'shard_1',
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        region: 'US',
        reason: 'Stopped by user',
        stop_temporarily: false
      }
      busy_job = [['pid', 'tid', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'shard' => 'shard_1', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should kill migration with stop all migration' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        region: 'US',
        reason: 'Stopped by user',
        stop_all_migration: 'true',
        stop_temporarily: false
      }
      busy_job = [['pid', 'tid', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should kill migration with stop all migration to stop the sidekiq process multiple pid' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        region: 'US',
        reason: 'Stopped by user',
        migration_shard: 'shard_1',
        stop_temporarily: false
      }
      busy_job = [['pid', 'tid', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'shard' => 'shard_1', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}], ['pid', 'tid1', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'shard' => 'shard_1', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      sr = nil
      Sidekiq.redis { |c| sr = c }
      sr.del('queue:sq|pid|adhoc_backend_migration')
      sr.lpush('queue:sq|pid|adhoc_backend_migration', '{"args":[{"shard":"shard_1", "code_id":"12122"}], "queue":"adhoc_backend_migration", "class":"Scripts::RunHeavyMigrations", "belongs_to_account":false, "uuid":"xxxx", "retry":0, "backtrace":10, "jid":"xxxxxx", "created_at":1730722378.7854931, "ori_que":"adhoc_backend_migration"}')
      sr.lpush('queue:sq|pid|adhoc_backend_migration', '{"args":[{"shard":"shard_1", "code_id":"12122"}], "queue":"adhoc_backend_migration", "class":"Scripts::RunHeavyMigrations", "belongs_to_account":false, "uuid":"xxxx", "retry":0, "backtrace":10, "jid":"xxxxxx", "created_at":1730722378.7854931, "ori_que":"adhoc_backend_migration"}')
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    ensure
      sr.del('queue:sq|pid|adhoc_backend_migration')
    end

    it 'should kill migration with stop all migration to stop the sidekiq process same pid' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        region: 'US',
        reason: 'Stopped by user',
        migration_shard: 'shard_1',
        stop_temporarily: false
      }
      busy_job = [['pid', 'tid', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'shard' => 'shard_1', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}], ['pid1', 'tid1', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'shard' => 'shard_1', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      sr = nil
      Sidekiq.redis { |c| sr = c }
      sr.del('queue:sq|pid|adhoc_backend_migration')
      sr.del('queue:sq|pid1|adhoc_backend_migration')
      sr.lpush('queue:sq|pid|adhoc_backend_migration', '{"args":[{"id":"12222222", "shard":"shard_1", "code_id":"12122"}], "queue":"adhoc_backend_migration", "class":"Scripts::RunHeavyMigrations", "belongs_to_account":false, "uuid":"xxxx", "retry":0, "backtrace":10, "jid":"xxxxxx", "created_at":1730722378.7854931, "ori_que":"adhoc_backend_migration"}')
      sr.lpush('queue:sq|pid1|adhoc_backend_migration', '{"args":[{"shard":"shard_1", "code_id":"12122"}], "queue":"adhoc_backend_migration", "class":"Scripts::RunHeavyMigrations", "belongs_to_account":false, "uuid":"xxxx", "retry":0, "backtrace":10, "jid":"xxxxxx", "created_at":1730722378.7854931, "ori_que":"adhoc_backend_migration"}')
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    ensure
      sr.del('queue:sq|pid|adhoc_backend_migration')
      sr.del('queue:sq|pid1|adhoc_backend_migration')
    end

    it 'should kill migration with stop all migration to stop the sidekiq process one job only present in busy set' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        region: 'US',
        reason: 'Stopped by user',
        migration_run_id: 12345,
        stop_temporarily: false
      }
      busy_job = [['pid', 'tid', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'id' => '12345', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}], ['pid1', 'tid1', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'id' => '12345', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      sr = nil
      Sidekiq.redis { |c| sr = c }
      sr.del('queue:sq|pid|adhoc_backend_migration')
      sr.lpush('queue:sq|pid|adhoc_backend_migration', '{"args":[{"id":"12345", "shard":"shard_1", "code_id":"12122"}], "queue":"adhoc_backend_migration", "class":"Scripts::RunHeavyMigrations", "belongs_to_account":false, "uuid":"xxxx", "retry":0, "backtrace":10, "jid":"xxxxxx", "created_at":1730722378.7854931, "ori_que":"adhoc_backend_migration"}')
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    ensure
      sr.del('queue:sq|pid|adhoc_backend_migration')
    end

    it 'should kill migration with stop all migration to stop the sidekiq process' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        region: 'US',
        reason: 'Stopped by user',
        migration_run_id: 12212212,
        stop_temporarily: false
      }
      busy_job = [['pid', 'tid', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'id' => '12212212', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      sr = nil
      Sidekiq.redis { |c| sr = c }
      sr.del('queue:sq|pid|adhoc_backend_migration')
      sr.lpush('queue:sq|pid|adhoc_backend_migration', '{"args":[{"id":"12212212", "code_id":"12122"}], "queue":"adhoc_backend_migration", "class":"Scripts::RunHeavyMigrations", "belongs_to_account":false, "uuid":"xxxx", "retry":0, "backtrace":10, "jid":"xxxxxx", "created_at":1730722378.7854931, "ori_que":"adhoc_backend_migration"}')
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    ensure
      sr.del('queue:sq|pid|adhoc_backend_migration')
    end

    it 'should kill migration with stop all migration remove from enqueued jobs ' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        region: 'US',
        reason: 'Stopped by user',
        stop_all_migration: 'true',
        stop_temporarily: false
      }
      busy_job = [['pid', 'tid', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      item = {'args' => [{'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}
      queue = 'adhoc_backend_migration'
      job = Sidekiq::Job.new(item, queue)
      allow(Sidekiq::Queue).to receive(:new).with('adhoc_backend_migration').and_return([job])
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should kill migration with stop migration with id to remove from enqueued jobs ' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        region: 'US',
        reason: 'Stopped by user',
        migration_run_id: 537373388,
        stop_temporarily: false
      }
      busy_job = [['pid', 'tid', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'id' => '537373388', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      item = {'args' => [{'id' => '537373388', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}
      queue = 'adhoc_backend_migration'
      job = Sidekiq::Job.new(item, queue)
      allow(Sidekiq::Queue).to receive(:new).with('adhoc_backend_migration').and_return([job])
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should kill migration with stop migration with shard name to remove from enqueued jobs ' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        region: 'US',
        reason: 'Stopped by user',
        migration_shard: 'shard_1',
        stop_temporarily: false
      }
      busy_job = [['pid', 'tid', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'shard' => 'shard_1', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      item = {'args' => [{'shard' => 'shard_1', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}
      queue = 'adhoc_backend_migration'
      job = Sidekiq::Job.new(item, queue)
      allow(Sidekiq::Queue).to receive(:new).with('adhoc_backend_migration').and_return([job])
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should kill migration with stop migration with not matching any conditions from enqueued jobs ' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        region: 'US',
        reason: 'Stopped by user',
        stop_temporarily: false
      }
      busy_job = [['pid', 'tid', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{ 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      item = {'args' => [{'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}
      queue = 'adhoc_backend_migration'
      job = Sidekiq::Job.new(item, queue)
      allow(Sidekiq::Queue).to receive(:new).with('adhoc_backend_migration').and_return([job])
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should kill migration with stop migration to raise error and get into rescue block ' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        region: 'US',
        reason: 'Stopped by user',
        stop_temporarily: false
      }
      allow(Sidekiq::Workers).to receive(:new).and_raise(StandardError)
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should kill migration with stop migration with different class name to remove from enqueued jobs ' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        region: 'US',
        reason: 'Stopped by user',
        migration_shard: 'shard_1',
        stop_temporarily: false
      }
      busy_job = [['pid', 'tid', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'shard' => 'shard_1', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations12', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      item = {'args' => [{'shard' => 'shard_1', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations12', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}
      queue = 'adhoc_backend_migration'
      job = Sidekiq::Job.new(item, queue)
      allow(Sidekiq::Queue).to receive(:new).with('adhoc_backend_migration').and_return([job])
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should kill migration with stop all migration without matching any case in id, shard, stop all ' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        region: 'US',
        reason: 'Stopped by user',
        stop_temporarily: false
      }
      busy_job = [['pid', 'tid', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should kill migration with stop all migration with diff queue name and job ' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        region: 'US',
        reason: 'Stopped by user',
        stop_temporarily: false
      }
      busy_job = [['pid', 'tid', {'queue' => 'adhoc_backend_migration12', 'payload' => {'args' => [{'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration12', 'class' => 'Scripts::RunHeavyMigrations122', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration12'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should kill migration with stop all migration for lhm ' do
      params = {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        user: 'sdewedfe@yopmail.com',
        code_id: 12122,
        lhm_migration: 'true',
        rds_instance: 'staging3-new',
        region: 'US',
        reason: 'Stopped by user',
        stop_all_migration: 'true',
        stop_temporarily: false
      }
      busy_job = [['pid', 'tid', {'queue' => 'lhm_migration', 'payload' => {'args' => [{'code_id' => '12122'}], 'queue' => 'lhm_migration', 'class' => 'Scripts::RunLhmMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'lhm_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
      Sidekiq::Testing.inline! do
        get :kill_migrations, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should success response when list migration jid for heavy migration' do
      params = {
        id: @account.id,
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        shard: 'shard_1',
        code_id: '12122'
      }
      busy_job = [['pid', 'tid', {'queue' => 'adhoc_backend_migration', 'payload' => {'args' => [{'id' => 50000800363, 'shard' => 'shard_1', 'code_id' => '12122'}], 'queue' => 'adhoc_backend_migration', 'class' => 'Scripts::RunHeavyMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'adhoc_backend_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      post :list_migration_jid, params: params
      expect(response.status).to eq(200)
    end

    it 'should success response when list migration jid for lhm migration' do
      params = {
        id: @account.id,
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        shard: 'shard_1',
        lhm_migration: 'true',
        rds_instance: 'staging3-new',
        code_id: '12122'
      }
      busy_job = [['pid', 'tid', {'queue' => 'lhm_migration', 'payload' => {'args' => [{'id' => 50000800363, 'shard' => 'shard_1', 'code_id' => '12122'}], 'queue' => 'lhm_migration', 'class' => 'Scripts::RunLhmMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'lhm_migration'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      post :list_migration_jid, params: params
      expect(response.status).to eq(200)
    end

    it 'should success response when list migration jid for lhm migration not matching any queues' do
      params = {
        id: @account.id,
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        shard: 'shard_1',
        lhm_migration: 'true',
        rds_instance: 'staging3-new',
        code_id: '12122'
      }
      busy_job = [['pid', 'tid', {'queue' => 'lhm_migration22', 'payload' => {'args' => [{'id' => 50000800363, 'shard' => 'shard_1', 'code_id' => '12122'}], 'queue' => 'lhm_migration12', 'class' => 'Scripts::RunLhmMigrations', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => 'xxxxxx', 'created_at' => 1730722378.7854931, 'ori_que' => 'lhm_migration12'}, 'run_at' => 1730722378}]]
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      post :list_migration_jid, params: params
      expect(response.status).to eq(200)
    end
  end

  describe 'validate APIs for reverse sync squad stack internal slack bot' do
    before :each do
      @account = Account.first
    end

    it 'should give the list of flags enabled on new signup' do
      get :fetch_flags_enabled_on_signups, params: { id: @account.id, flags: ['public_url'], subdomain: 'fsopspoduseast1', name_prefix: 'fdadmin_', path_prefix: nil, account: {}, digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff' }
      result_hash = JSON.parse(response.body).symbolize_keys
      expect(response.status).to eq(200)
      expect(result_hash.key?(:enabled_flags)).to be true
    end
  end

  describe 'data_populator' do
    before(:each) do
      allow(controller).to receive(:verify_signature).and_return(true)
    end

    it 'should initiate the data populator' do
      params = {
        data_populator: {
          accounts: '1',
          count: '100',
          data_model_name: 'user',
          additional_info: {
            func_name: 'user_admin'
          }
        },
        path_prefix: nil,
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_'
      }
      post :initiate_populator, params: params
      resp = JSON.parse(response.body).symbolize_keys
      expect(resp[:status]).to eq('success')
    end

    it 'should error when invalid params' do
      params = {
        data_populator: 'failure',
        path_prefix: nil,
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_'
      }
      post :initiate_populator, params: params
      resp = JSON.parse(response.body).symbolize_keys
      expect(resp[:status]).to eq('error')
      expect(resp[:message]).to include('Error in intiating the data population')
    end
  end

  describe 'Remove sidekiq job from busy set' do

    before :each do
      allow(controller).to receive(:verify_signature).and_return(true)
      response_val = double('Response', code: 200, body: { success: true }.to_json)
      allow(Fdadmin::ApiCallsToFreshopsAdmin).to receive(:make_api_request_to_freshops_admin).and_return(response_val)
    end

    let(:params) do
      {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        jid: '53e737c8557065cbf9b4c207',
        color: 'sq_us_green'
      }
    end

    let(:busy_job) do
      [['pid', 'tid', {'queue' => 'default', 'payload' => {'args' => [{}], 'queue' => 'default', 'class' => 'DefaultWorker', 'belongs_to_account' => false, 'uuid' => 'xxxx', 'retry' => 0, 'backtrace' => 10, 'jid' => '53e737c8557065cbf9b4c207', 'created_at' => 1730722378.7854931, 'ori_que' => 'default'}}]]
    end

    it 'should remove job from busy set in blue' do
      sr = nil
      Sidekiq.redis { |c| sr = c }
      sr.del('queue:sq|pid|default')
      sr.lpush('queue:sq|pid|default', '{"args":[{}], "queue":"default", "class":"DefaultWorker", "belongs_to_account":false, "uuid":"xxxx", "retry":0, "backtrace":10, "jid":"53e737c8557065cbf9b4c207", "created_at":1730722378.7854931, "ori_que":"default"}')
      params[:color] = 'sq_us_blue'
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      Sidekiq::Testing.inline! do
        post :remove_job_busy_set, params: params
        expect(response.status).to eq(200)
      end
    ensure
      sr.del('queue:sq|pid|default')
    end

    it 'should remove job from busy set in green' do
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      Sidekiq::Testing.inline! do
        post :remove_job_busy_set, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should remove job and kill process' do
      params[:kill_process] = true
      sr = nil
      Sidekiq.redis { |c| sr = c }
      sr.del('queue:sq|pid|default')
      sr.lpush('queue:sq|pid|default', '{"args":[{}], "queue":"default", "class":"DefaultWorker", "belongs_to_account":false, "uuid":"xxxx", "retry":0, "backtrace":10, "jid":"53e737c8557065cbf9b4c207", "created_at":1730722378.7854931, "ori_que":"default"}')
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      Sidekiq::Testing.inline! do
        post :remove_job_busy_set, params: params
        expect(response.status).to eq(200)
      end
    ensure
      sr.del('queue:sq|pid|default')
    end

    it 'should not delete if there are no jobs present with given jid' do
      params[:jid] = 1234
      params[:color] = 'sq_us_blue'
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      Sidekiq::Testing.inline! do
        post :remove_job_busy_set, params: params
        expect(response.status).to eq(200)
      end
    end

    it 'should not delete if there are no jobs present with given jid after getting the jobs' do
      sr = nil
      Sidekiq.redis { |c| sr = c }
      sr.del('queue:sq|pid|default')
      sr.lpush('queue:sq|pid|default', '{"args":[{}], "queue":"default", "class":"DefaultWorker", "belongs_to_account":false, "uuid":"xxxx", "retry":0, "backtrace":10, "jid":"XX", "created_at":1730722378.7854931, "ori_que":"default"}')
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      Sidekiq::Testing.inline! do
        post :remove_job_busy_set, params: params
        expect(response.status).to eq(200)
      end
    ensure
      sr.del('queue:sq|pid|default')
    end

    it 'respond with error when exception is raised' do
      allow(Sidekiq::Workers).to receive(:new).and_return(busy_job)
      allow(GlobalSidekiqWorker).to receive(:enqueue).and_raise(StandardError)
      Sidekiq::Testing.inline! do
        post :remove_job_busy_set, params: params
        expect(JSON.parse(response.body)['status']).to eq('error')
      end
    end
  end

  describe 'fcm_services' do
    CUSTOM_DOMAIN = 'minitest.freshservice.com'
    CNAME_DOMAIN = 'minitestcname.freshservice.com'
    def fcm_stub(method_name, fcm_response)
      allow_any_instance_of(::Fcm::ApiWrapper).to receive(method_name).and_return(fcm_response)
    end

    it 'get_certificate' do
      params = {
        account_id: @account.id,
        email: 'sample@freshservice.com',
        custom_domain: 'minitest.freshservice.com',
        pod_info: 'podeucentral1',
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil
      }
      fcm_stub(:get_certificate, [Fcm::GetCertificateResponseDTO.new(certificate_requests: [Fcm::CertificateRequestDTO.new(custom_domain: CUSTOM_DOMAIN, cname_domain: CNAME_DOMAIN, status: 'IN_PROGRESS', updated_at: Time.zone.now)]), 200])
      get :get_certificate, params: params
      json_response = JSON.parse(response.body)
      expect(json_response.last).to eq(200)
    end

    it 'should raise standard error for get_certificate' do
      allow(Fcm::ApiWrapper).to receive(:get_instance).and_raise(StandardError)
      params = {
        account_id: @account.id,
        email: 'sample@freshservice.com',
        custom_domain: 'minitest.freshservice.com',
        pod_info: 'podeucentral1',
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil
      }
      get :get_certificate, params: params
      json_response = JSON.parse(response.body).symbolize_keys
      expect(json_response.key?(:error)).to be true
    end

    it 'should raise an error with invalid email for get_certificate' do
      params = {
        account_id: @account.id,
        email: 'sample123@freshservice.com',
        custom_domain: 'minitest.freshservice.com',
        pod_info: 'podeucentral1',
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil
      }
      get :get_certificate, params: params
      json_response = JSON.parse(response.body).symbolize_keys
      expect(json_response.key?(:error)).to be true
      expect(json_response[:error]).to include('User not found with email')
    end

    it 'should raise an error with invalid account for get_certificate' do
      params = {
        account_id: -@account.id,
        email: 'sample@freshservice.com',
        custom_domain: 'minitest.freshservice.com',
        pod_info: 'podeucentral1',
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil
      }
      get :get_certificate, params: params
      json_response = JSON.parse(response.body).symbolize_keys
      expect(json_response.key?(:error)).to be true
      expect(json_response[:error]).to include('Account not found with id')
    end

    it 'should raise standard error for get_certificate' do
      allow_any_instance_of(Account).to receive(:users).and_raise(StandardError)
      params = {
        account_id: @account.id,
        email: 'sample@freshservice.com',
        custom_domain: 'minitest.freshservice.com',
        pod_info: 'podeucentral1',
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil
      }
      get :get_certificate, params: params
      json_response = JSON.parse(response.body).symbolize_keys
      expect(json_response.key?(:error)).to be true
    end

    it 'generate_cname' do
      params = {
        account_id: @account.id,
        email: 'sample@freshservice.com',
        custom_domain: 'minitest.freshservice.com',
        pod_info: 'podeucentral1',
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil
      }
      fcm_stub(:create_cname_domain, [Fcm::DomainDTO.new(custom_domain: CUSTOM_DOMAIN, region: PodConfig['CURRENT_REGION'], cname_domain: CNAME_DOMAIN), 200])
      get :generate_cname, params: params
      json_response = JSON.parse(response.body)
      expect(json_response.last).to eq(200)
    end

    it 'should raise error for generate_cname' do
      allow(Fcm::ApiWrapper).to receive(:get_instance).and_raise(StandardError)
      params = {
        account_id: @account.id,
        email: 'sample@freshservice.com',
        custom_domain: 'minitest.freshservice.com',
        pod_info: 'podeucentral1',
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil
      }
      get :generate_cname, params: params
      json_response = JSON.parse(response.body).symbolize_keys
      expect(json_response.key?(:error)).to be true
    end

    it 'create_certificate' do
      params = {
        account_id: @account.id,
        email: 'sample@freshservice.com',
        custom_domain: 'minitest.freshservice.com',
        pod_info: 'podeucentral1',
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil
      }
      fcm_stub(:create_certificate, {status: true})
      get :create_certificate, params: params
      json_response = JSON.parse(response.body)
      expect(json_response['status']).to eq(true)
    end

    it 'should raise error for create_certificate' do
      allow(Fcm::ApiWrapper).to receive(:get_instance).and_raise(StandardError)
      params = {
        account_id: @account.id,
        email: 'sample@freshservice.com',
        custom_domain: 'minitest.freshservice.com',
        pod_info: 'podeucentral1',
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil
      }
      get :create_certificate, params: params
      json_response = JSON.parse(response.body).symbolize_keys
      expect(json_response.key?(:error)).to be true
    end

    it 'delete_certificate' do
      params = {
        account_id: @account.id,
        email: 'sample@freshservice.com',
        custom_domain: 'minitest.freshservice.com',
        pod_info: 'podeucentral1',
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil
      }
      fcm_stub(:delete_certificate, true)
      get :delete_certificate, params: params
      json_response = JSON.parse(response.body)
      expect(json_response).to eq(true)
    end

    it 'should raise error for delete_certificate' do
      allow(Fcm::ApiWrapper).to receive(:get_instance).and_raise(StandardError)
      params = {
        account_id: @account.id,
        email: 'sample@freshservice.com',
        custom_domain: 'minitest.freshservice.com',
        pod_info: 'podeucentral1',
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil
      }
      get :delete_certificate, params: params
      json_response = JSON.parse(response.body).symbolize_keys
      expect(json_response.key?(:error)).to be true
    end
  end

  describe 'shoryuken queue related functions' do
    let(:queue_name) { 'default_1' }
    let(:queue_key) { Redis::RedisKeys::BG_SHORYUKEN_QUEUES }
    let(:common_params) do
      {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff'
      }
    end

    context 'It adds the queue to the existing list' do

      before do
        post :update_shoryuken_queues, params: common_params.merge({ action_type: 'add', queue: queue_name })
      end

      it 'adds the queue and returns a success message' do
        parsed_response = JSON.parse(response.body)
        expect(BaseRedis.smembers(queue_key)).to eq(['default_1'])
        expect(parsed_response['msg']).to eq('Mentioned queue has been added to shoryuken queues successfully')
      end

      it 'returns the correct message with the expected queue data' do
        get :show_shoryuken_queues, params: common_params
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['msg']).to eq(['default_1'])
      end

      it 'removes the queue and returns a success message' do
        post :update_shoryuken_queues, params: common_params.merge({ action_type: 'remove', queue: queue_name })
        parsed_response = JSON.parse(response.body)
        expect(BaseRedis.smembers(queue_key)).to eq([])
        expect(parsed_response['msg']).to eq('Mentioned queue has been removed from shoryuken queues successfully')
      end
    end
  end

  describe 'enable_erm_flags_all_accounts' do
    before(:each) do
      allow(controller).to receive(:verify_signature).and_return(true)
    end

    let(:common_params) do
      {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff'
      }
    end

    let(:valid_payload) do
      {
        flags: %w[feature_flag_1 feature_flag_2],
        user_id: '12345',
        stack: 'production'
      }
    end

    context 'when valid parameters are provided' do
      it 'should enqueue DbMigrationWorker with correct parameters and return accepted status' do
        expected_input_params = {
          action: :fs_flag_sync,
          erm_flags: %w[feature_flag_1 feature_flag_2],
          user_id: '12345',
          stack: 'production'
        }

        expect(GlobalSidekiqWorker).to receive(:enqueue).with(DbMigrationWorker, expected_input_params)

        post :enable_erm_flags_all_accounts, params: common_params.merge(payload: valid_payload)

        expect(response.status).to eq(202)
        expect(response.body).to be_empty
      end

      it 'should handle string user_id parameter correctly' do
        payload_with_string_user_id = valid_payload.merge(user_id: '67890')
        expected_input_params = {
          action: :fs_flag_sync,
          erm_flags: payload_with_string_user_id[:flags],
          user_id: payload_with_string_user_id[:user_id],
          stack: payload_with_string_user_id[:stack]
        }

        expect(GlobalSidekiqWorker).to receive(:enqueue).with(DbMigrationWorker, expected_input_params)

        post :enable_erm_flags_all_accounts, params: common_params.merge(payload: payload_with_string_user_id)

        expect(response.status).to eq(202)
      end

      it 'should handle single flag in array correctly' do
        single_flag_payload = valid_payload.merge(flags: ['single_flag'])
        expected_input_params = {
          action: :fs_flag_sync,
          erm_flags: ['single_flag'],
          user_id: '12345',
          stack: 'production'
        }

        expect(GlobalSidekiqWorker).to receive(:enqueue).with(DbMigrationWorker, expected_input_params)

        post :enable_erm_flags_all_accounts, params: common_params.merge(payload: single_flag_payload)

        expect(response.status).to eq(202)
      end

      it 'should handle empty flags array correctly (converted to nil by Rails)' do
        empty_flags_payload = valid_payload.merge(flags: [])
        expected_input_params = {
          action: :fs_flag_sync,
          erm_flags: nil,
          user_id: '12345',
          stack: 'production'
        }

        expect(GlobalSidekiqWorker).to receive(:enqueue).with(DbMigrationWorker, expected_input_params)

        post :enable_erm_flags_all_accounts, params: common_params.merge(payload: empty_flags_payload)

        expect(response.status).to eq(202)
      end
    end

    context 'when using Sidekiq inline testing' do
      it 'should successfully enqueue the job inline' do
        Sidekiq::Testing.inline! do
          # Create a proper mock that responds to Sidekiq's internal methods
          worker_mock = double('DbMigrationWorker')
          allow(worker_mock).to receive(:jid=)
          allow(worker_mock).to receive(:bid=)
          allow(worker_mock).to receive(:perform).and_return(true)
          allow(DbMigrationWorker).to receive(:new).and_return(worker_mock)

          post :enable_erm_flags_all_accounts, params: common_params.merge(payload: valid_payload)

          expect(response.status).to eq(202)
        end
      end
    end

    context 'error handling' do
      it 'should handle GlobalSidekiqWorker enqueue failure gracefully' do
        allow(GlobalSidekiqWorker).to receive(:enqueue).and_raise(StandardError.new('Sidekiq error'))

        expect do
          post :enable_erm_flags_all_accounts, params: common_params.merge(payload: valid_payload)
        end.to raise_error(StandardError, 'Sidekiq error')
      end
    end

    context 'edge cases with payload structure' do
      it 'should handle nil values in payload (converted to empty strings by Rails)' do
        nil_payload = {
          flags: nil,
          user_id: nil,
          stack: nil
        }
        expected_input_params = {
          action: :fs_flag_sync,
          erm_flags: '',
          user_id: '',
          stack: ''
        }

        expect(GlobalSidekiqWorker).to receive(:enqueue).with(DbMigrationWorker, expected_input_params)

        post :enable_erm_flags_all_accounts, params: common_params.merge(payload: nil_payload)

        expect(response.status).to eq(202)
      end

      it 'should handle different stack environments' do
        # Set up expectations for all three calls
        expect(GlobalSidekiqWorker).to receive(:enqueue).with(DbMigrationWorker, {
          action: :fs_flag_sync,
          erm_flags: %w[feature_flag_1 feature_flag_2],
          user_id: '12345',
          stack: 'development'
        }).ordered

        expect(GlobalSidekiqWorker).to receive(:enqueue).with(DbMigrationWorker, {
          action: :fs_flag_sync,
          erm_flags: %w[feature_flag_1 feature_flag_2],
          user_id: '12345',
          stack: 'staging'
        }).ordered

        expect(GlobalSidekiqWorker).to receive(:enqueue).with(DbMigrationWorker, {
          action: :fs_flag_sync,
          erm_flags: %w[feature_flag_1 feature_flag_2],
          user_id: '12345',
          stack: 'production'
        }).ordered

        # Make the actual calls
        %w[development staging production].each do |stack_env|
          stack_payload = valid_payload.merge(stack: stack_env)
          post :enable_erm_flags_all_accounts, params: common_params.merge(payload: stack_payload)
          expect(response.status).to eq(202)
        end
      end
    end

    context 'verify job enqueuing behavior' do
      it 'should call GlobalSidekiqWorker.enqueue exactly once' do
        expect(GlobalSidekiqWorker).to receive(:enqueue).exactly(1).times

        post :enable_erm_flags_all_accounts, params: common_params.merge(payload: valid_payload)
      end

      it 'should always set action to :fs_flag_sync regardless of input' do
        expected_input_params = {
          action: :fs_flag_sync,
          erm_flags: %w[feature_flag_1 feature_flag_2],
          user_id: '12345',
          stack: 'production'
        }

        expect(GlobalSidekiqWorker).to receive(:enqueue).with(DbMigrationWorker, expected_input_params)

        post :enable_erm_flags_all_accounts, params: common_params.merge(payload: valid_payload)
      end
    end
  end

  describe 'test bed exporter and importer methods' do
    before(:each) do
      allow(controller).to receive(:verify_signature).and_return(true)
      @request.env['HTTP_HOST'] = 'fsopspoduseast1.example.com'
    end

    describe '#test_bed_exporter' do
      let(:account_ids) { %w[123 456] }
      let(:test_domain) { Faker::Internet.domain_name }
      let(:test_domain_url) { Faker::Internet.url(host: test_domain, scheme: 'https') }
      let(:import_api_info) { { 'domain' => test_domain_url, 'encoded_token' => 'dGVzdA==', 'pod_info' => 'test_pod' } }
      let(:params) do
        {
          subdomain: 'fsopspoduseast1',
          name_prefix: 'fdadmin_',
          path_prefix: nil,
          digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
          account_ids: account_ids,
          import_api_info: import_api_info
        }
      end

      it 'should enqueue TestBedExportWorker with correct parameters and return success response' do
        expect(GlobalSidekiqWorker).to receive(:enqueue).with(
          Workers::TestBedExportWorker,
          {
            account_ids: account_ids,
            uniq_job_id: anything,
            import_api_info: import_api_info
          }
        )

        post :test_bed_exporter, params: params

        expect(response.status).to eq(200)
        response_body = JSON.parse(response.body)
        expect(response_body['status']).to eq('success')
        expect(response_body['uniq_job_id']).to be_present
        expect(response_body['uniq_job_id']).to match(/\A[a-f0-9]{32}\z/) # 32 hex characters
      end

      it 'should generate unique job id and log it' do
        # Allow other log messages but specifically expect the TestBed log
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/\[TestBed\] uniq_job_id: [a-f0-9]{32}/)

        post :test_bed_exporter, params: params

        expect(response.status).to eq(200)
      end

      it 'should handle JSON parsing of import_api_info correctly' do
        # Test that the method properly handles the JSON parsing
        expect(GlobalSidekiqWorker).to receive(:enqueue).with(
          Workers::TestBedExportWorker,
          hash_including(
            account_ids: account_ids,
            import_api_info: import_api_info
          )
        )

        post :test_bed_exporter, params: params

        expect(response.status).to eq(200)
      end

      it 'should respond with JSON format' do
        post :test_bed_exporter, params: params

        expect(response.content_type).to include('application/json')
        expect(response.status).to eq(200)
      end
    end

    describe '#test_bed_importer' do
      let(:test_bed_export_info) { { 'config_set_info' => { 'name' => 'test' }, 'source_account_id' => '123' } }
      let(:uniq_job_id) { 'test_job_123' }
      let(:params) do
        {
          subdomain: 'fsopspoduseast1',
          name_prefix: 'fdadmin_',
          path_prefix: nil,
          digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
          test_bed_export_info: test_bed_export_info,
          uniq_job_id: uniq_job_id
        }
      end

      it 'should enqueue TestBedImportWorker with correct parameters' do
        expect(GlobalSidekiqWorker).to receive(:enqueue).with(
          Workers::TestBedImportWorker,
          {
            test_bed_export_info: test_bed_export_info,
            uniq_job_id: uniq_job_id
          }
        )

        post :test_bed_importer, params: params

        expect(response.status).to eq(200)
      end

      it 'should handle JSON parsing of test_bed_export_info correctly' do
        expect(GlobalSidekiqWorker).to receive(:enqueue).with(
          Workers::TestBedImportWorker,
          hash_including(
            test_bed_export_info: test_bed_export_info,
            uniq_job_id: uniq_job_id
          )
        )

        post :test_bed_importer, params: params

        expect(response.status).to eq(200)
      end

      it 'should not return any response body' do
        post :test_bed_importer, params: params

        expect(response.status).to eq(200)
        expect(response.body).to be_empty
      end
    end

    describe '#test_bed_importer_account_status' do
      let(:uniq_job_id) { 'test_job_123' }
      let(:source_account_id) { 123 }
      let(:target_account_id) { 456 }
      let(:params) do
        {
          subdomain: 'fsopspoduseast1',
          name_prefix: 'fdadmin_',
          path_prefix: nil,
          digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
          uniq_job_id: uniq_job_id,
          source_account_id: source_account_id
        }
      end

      context 'when target_account_id is blank (pending status)' do
        before do
          allow(BaseRedis).to receive(:get_full_hash).with("import_#{uniq_job_id}").and_return(nil)
        end

        it 'should return pending status when target_account_id is not found' do
          get :test_bed_importer_account_status, params: params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['status']).to eq('pending')
        end

        it 'should return pending status when target_account_id is empty string' do
          allow(BaseRedis).to receive(:get_full_hash).with("import_#{uniq_job_id}").and_return({ source_account_id.to_s => '' })

          get :test_bed_importer_account_status, params: params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['status']).to eq('pending')
        end

        it 'should return pending status when target_account_id is nil' do
          allow(BaseRedis).to receive(:get_full_hash).with("import_#{uniq_job_id}").and_return({ source_account_id.to_s => nil })

          get :test_bed_importer_account_status, params: params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['status']).to eq('pending')
        end
      end

      context 'when target_account_id is present (completed status)' do
        let(:target_account) { double('Account', id: target_account_id, full_domain: 'test.example.com') }
        let(:config_set) { double('ConfigSet', additional_data: { 'co_records_import_status' => 'completed' }) }

        before do
          allow(BaseRedis).to receive(:get_full_hash).with("import_#{uniq_job_id}").and_return({ source_account_id.to_s => target_account_id })
          allow(Sharding).to receive(:select_shard_of).with(target_account_id).and_yield
          allow(Account).to receive(:fetch_by_id).with(target_account_id).and_return(target_account)
          allow(target_account).to receive(:config_sets).and_return(double('Relation'))
          allow(target_account.config_sets).to receive(:find_by).with(operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account]).and_return(config_set)
        end

        it 'should return completed status with all required fields' do
          get :test_bed_importer_account_status, params: params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['status']).to eq('completed')
          expect(response_body['co_records_import_status']).to eq('completed')
          expect(response_body['target_account_id']).to eq(target_account_id)
          expect(response_body['target_domain']).to eq('test.example.com')
        end

        it 'should call Sharding.select_shard_of with correct target_account_id' do
          expect(Sharding).to receive(:select_shard_of).with(target_account_id).and_yield

          get :test_bed_importer_account_status, params: params

          expect(response.status).to eq(200)
        end

        it 'should fetch account by target_account_id' do
          expect(Account).to receive(:fetch_by_id).with(target_account_id).and_return(target_account)

          get :test_bed_importer_account_status, params: params

          expect(response.status).to eq(200)
        end

        it 'should find config_set with clone_account operation_context' do
          expect(target_account.config_sets).to receive(:find_by).with(
            operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account]
          ).and_return(config_set)

          get :test_bed_importer_account_status, params: params

          expect(response.status).to eq(200)
        end

        it 'should return target_domain from account.full_domain' do
          expect(target_account).to receive(:full_domain).and_return('custom.example.com')

          get :test_bed_importer_account_status, params: params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['target_domain']).to eq('custom.example.com')
        end

        it 'should handle different co_records_import_status values' do
          allow(config_set).to receive(:additional_data).and_return({ 'co_records_import_status' => 'in_progress' })

          get :test_bed_importer_account_status, params: params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['co_records_import_status']).to eq('in_progress')
        end

        it 'should handle missing co_records_import_status in additional_data' do
          allow(config_set).to receive(:additional_data).and_return({})

          get :test_bed_importer_account_status, params: params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['co_records_import_status']).to be_nil
        end
      end

      context 'when BaseRedis.get_full_hash returns nil' do
        before do
          allow(BaseRedis).to receive(:get_full_hash).with("import_#{uniq_job_id}").and_return(nil)
        end

        it 'should return pending status' do
          get :test_bed_importer_account_status, params: params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['status']).to eq('pending')
        end
      end

      context 'when BaseRedis.get_full_hash returns empty hash' do
        before do
          allow(BaseRedis).to receive(:get_full_hash).with("import_#{uniq_job_id}").and_return({})
        end

        it 'should return pending status' do
          get :test_bed_importer_account_status, params: params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['status']).to eq('pending')
        end
      end

      context 'when BaseRedis.get_full_hash returns hash without source_account_id key' do
        before do
          allow(BaseRedis).to receive(:get_full_hash).with("import_#{uniq_job_id}").and_return({ 'other_account' => 789 })
        end

        it 'should return pending status' do
          get :test_bed_importer_account_status, params: params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['status']).to eq('pending')
        end
      end

      it 'should call BaseRedis.get_full_hash with correct key format' do
        expect(BaseRedis).to receive(:get_full_hash).with("import_#{uniq_job_id}").and_return(nil)

        get :test_bed_importer_account_status, params: params

        expect(response.status).to eq(200)
      end

      it 'should convert source_account_id to string when accessing hash' do
        allow(BaseRedis).to receive(:get_full_hash).with("import_#{uniq_job_id}").and_return({ source_account_id.to_s => target_account_id })
        allow(Sharding).to receive(:select_shard_of).with(target_account_id).and_yield

        account_double = double('Account',
          config_sets: double('Relation'),
          full_domain: 'test.freshservice.com'
        )
        allow(Account).to receive(:fetch_by_id).with(target_account_id).and_return(account_double)
        allow(account_double.config_sets).to receive(:find_by).and_return(double('ConfigSet', additional_data: {}))

        get :test_bed_importer_account_status, params: params

        expect(response.status).to eq(200)
      end
    end
  end
end
