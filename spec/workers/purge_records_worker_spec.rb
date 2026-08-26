# frozen_string_literal: true

require 'spec_helper'

describe PurgeRecordsWorker, type: :worker do
  include Itil::ItilModuleHelper

  setup :activate_authlogic

  describe 'task purge with project tasks:' do
    include PurgeRecordsWorkerHelpers

    before_all do
      @account.make_current
      @account.features.project.create
    end

    before do
      @account.make_current
      allow(InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_return(false)

      @test_tasks = []
      @test_task_ids = []
      @project = create_project
      @project.symbolize_keys!

      5.times do |i|
        task = create_project_task(
          {
            owner_id: @agent.id,
            start_date: Time.zone.now + 1.day,
            due_date: Time.zone.now + 2.days,
            title: "purge_worker_itil_task_#{@project[:id]}_#{i}",
            user_id: @agent.id
          },
          @project
        )
        task.update_columns(deleted: true, updated_at: (Time.zone.today - 7.months).to_s)
        @test_tasks << task
        @test_task_ids << task.id
      end

      @timezone = @account.time_zone
      @time_zone_utc = 0
      Timezone::Constants::UTC.each_pair { |x, k| break @time_zone_utc = x if k.include?(@timezone) }

      @config = YAML.load_file(Rails.root.join('config/purge_records.yml')).with_indifferent_access
      # Production YAML uses delay_between_batches: 3 (seconds). Specs cover purge behavior only;
      # sleeping dominates runtime (~3s per batch per example).
      @model_config = @config[:models][:itil_tasks].merge(delay_between_batches: 0)
    end

    after do
      @account.make_current
    end

    describe 'core purge behavior' do
      it 'should purge soft-deleted tasks older than 6 months', testID: '61818726' do
        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)

        process_itil_tasks_purge(current_hour: @time_zone_utc)

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(0)
      end

      it 'should NOT purge soft-deleted tasks newer than 6 months', testID: '61818727' do
        recent_task = create_project_task(
          {
            owner_id: @agent.id,
            start_date: Time.zone.now + 1.day,
            due_date: Time.zone.now + 2.days,
            title: "purge_worker_recent_#{@project[:id]}",
            user_id: @agent.id
          },
          @project
        )
        recent_task.update_columns(deleted: true, updated_at: (Time.zone.today - 3.months).to_s)

        process_itil_tasks_purge(current_hour: @time_zone_utc)

        expect(@account.itil_tasks.with_deleted.where(id: recent_task.id).count).to eq(1)
        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(0)
      end

      it 'should NOT purge non-deleted tasks even if older than retention', testID: '61818728' do
        active_task = create_project_task(
          {
            owner_id: @agent.id,
            start_date: Time.zone.now + 1.day,
            due_date: Time.zone.now + 2.days,
            title: "purge_worker_active_#{@project[:id]}",
            user_id: @agent.id
          },
          @project
        )
        active_task.update_columns(deleted: false, updated_at: (Time.zone.today - 7.months).to_s)

        process_itil_tasks_purge(current_hour: @time_zone_utc)

        expect(@account.itil_tasks.with_deleted.where(id: active_task.id).count).to eq(1)
      end

      it 'should NOT purge task deleted exactly at retention boundary', testID: '61818729' do
        boundary_task = create_project_task(
          {
            owner_id: @agent.id,
            start_date: Time.zone.now + 1.day,
            due_date: Time.zone.now + 2.days,
            title: "purge_worker_boundary_#{@project[:id]}",
            user_id: @agent.id
          },
          @project
        )
        boundary_task.update_columns(deleted: true, updated_at: (Time.zone.today - 6.months).to_s)

        process_itil_tasks_purge(current_hour: @time_zone_utc)

        expect(@account.itil_tasks.with_deleted.where(id: boundary_task.id).count).to eq(1)
      end
    end

    describe 'purge_scope and associations' do
      it 'should use purge_scope to unscope deleted column', testID: '61818730' do
        deleted_task = @test_tasks.first
        expect(@account.itil_tasks.where(id: deleted_task.id).count).to eq(0)
        expect(@account.itil_tasks.with_deleted.where(id: deleted_task.id).count).to eq(1)
      end

      it 'should delete task_state association when purging task', testID: '61818731' do
        task = @test_tasks.first
        task_state = task.task_state
        task_state_id = task_state&.id

        if task_state_id
          expect(Itil::ItTaskStates.where(id: task_state_id).count).to eq(1)

          process_itil_tasks_purge(current_hour: @time_zone_utc)

          expect(Itil::ItTaskStates.where(id: task_state_id).count).to eq(0)
        end
      end
    end

    describe 'disabled model' do
      it 'should NOT purge tasks when model is disabled', testID: '61818732' do
        disabled_config = @model_config.merge(enabled: false)

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)

        process_itil_tasks_purge(model_config: disabled_config, current_hour: @time_zone_utc)

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)
      end
    end

    describe 'configurable retention_column' do
      it 'should use configured retention_column instead of updated_at', testID: '61818733' do
        model_config_with_column = @model_config.merge(retention_column: 'created_at')

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)

        process_itil_tasks_purge(model_config: model_config_with_column, current_hour: @time_zone_utc)

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)
      end

      it 'should purge when configured retention_column value is older than retention period', testID: '61818734' do
        model_config_with_column = @model_config.merge(retention_column: 'created_at')

        @test_tasks.each do |task|
          task.update_columns(created_at: (Time.zone.today - 7.months).to_s)
        end

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)

        process_itil_tasks_purge(model_config: model_config_with_column, current_hour: @time_zone_utc)

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(0)
      end
    end

    describe 'filter_accounts_by_timezone' do
      it 'should NOT purge tasks when current_hour does not match account timezone', testID: '61818735' do
        mismatched_hour = (@time_zone_utc.to_i + 12) % 24

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)

        process_itil_tasks_purge(current_hour: mismatched_hour)

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)
      end

      it 'should purge tasks for all accounts when current_hour is nil (timezone filter disabled)', testID: '61818736' do
        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)

        # Omit current_hour (simulates filter_accounts_by_timezone: false)
        process_itil_tasks_purge

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(0)
      end
    end

    describe 'skip_purge_accounts Redis filter' do
      it 'should skip purge for accounts in SKIP_PURGE_ACCOUNT_IDS', testID: '61818737' do
        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)

        BaseRedis.sadd(Redis::RedisKeys::SKIP_PURGE_ACCOUNT_IDS, @account.id.to_s)

        begin
          process_itil_tasks_purge(current_hour: @time_zone_utc)

          expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)
        ensure
          BaseRedis.srem(Redis::RedisKeys::SKIP_PURGE_ACCOUNT_IDS, @account.id.to_s)
        end
      end

      it 'should apply skip filter without timezone when current_hour has no matching timezone', testID: '61818738' do
        dummy_skip_id = '999999999'
        BaseRedis.sadd(Redis::RedisKeys::SKIP_PURGE_ACCOUNT_IDS, dummy_skip_id)

        begin
          PurgeRecordsWorker.process_per_tenant(@account, {
            model_config: @model_config,
            shard_name: 'test_shard',
            model: 'itil_tasks'
          }.with_indifferent_access)

          expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(0)
        ensure
          BaseRedis.srem(Redis::RedisKeys::SKIP_PURGE_ACCOUNT_IDS, dummy_skip_id)
        end
      end
    end

    describe 'retention_days configuration' do
      it 'should use retention_days when configured instead of retention_months', testID: '61818739' do
        days_config = @model_config.merge(retention_days: 30, retention_months: 0)

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)

        process_itil_tasks_purge(model_config: days_config, current_hour: @time_zone_utc)

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(0)
      end
    end

    describe 'config variations' do
      it 'should work without purge_scope (uses default scope)', testID: '61818740' do
        no_scope_config = @model_config.except(:purge_scope)

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)

        process_itil_tasks_purge(model_config: no_scope_config, current_hour: @time_zone_utc)

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)
      end

      it 'should work with empty associations list', testID: '61818741' do
        no_assoc_config = @model_config.merge(associations: [])

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)

        process_itil_tasks_purge(model_config: no_assoc_config, current_hour: @time_zone_utc)

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(0)
      end

      it 'should set ActsAsTenant when requires_acts_as_tenant is true', testID: '61818742' do
        tenant_config = @model_config.merge(requires_acts_as_tenant: true)

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)

        process_itil_tasks_purge(model_config: tenant_config, current_hour: @time_zone_utc)

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(0)
      end
    end

    describe 'error handling' do
      it 'should handle DbBottleneckError gracefully and skip shard', testID: '61818743' do
        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)

        allow(InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_return(true)
        allow(NewRelic::Agent).to receive(:notice_error)

        PurgeRecordsWorker.process_per_tenant(@account, {
          model_config: @model_config,
          shard_name: 'test_shard',
          model: 'itil_tasks'
        }.with_indifferent_access)

        expect(@account.itil_tasks.with_deleted.where(id: @test_task_ids).count).to eq(5)
      end

      it 'should log and continue when individual item destroy fails', testID: '61818744' do
        task = @test_tasks.first
        allow(NewRelic::Agent).to receive(:notice_error)

        call_count = 0
        allow_any_instance_of(Itil::ItTask).to receive(:destroy!) do |instance|
          call_count += 1
          raise StandardError, 'test destroy error' if call_count == 1

          instance.delete
        end

        PurgeRecordsWorker.process_per_tenant(@account, {
          model_config: @model_config,
          shard_name: 'test_shard',
          model: 'itil_tasks'
        }.with_indifferent_access)

        expect(@account.itil_tasks.with_deleted.where(id: task.id).count).to eq(1)
        remaining = @account.itil_tasks.with_deleted.where(id: @test_task_ids).count
        expect(remaining).to be < 5
      end
    end
  end

  describe 'delete_item' do
    before do
      @account.make_current
      User.current = @agent
      ws = Workspace.primary_workspace.display_id
      suffix = Faker::Alphanumeric.alphanumeric(number: 10)
      @purge_solution_category = FactoryBot.create(
        :solution_categories,
        name: "purge_worker_cat_#{suffix}",
        account_id: @account.id,
        workspace_id: ws,
        is_default: false,
        position: (Solution::Category.unscoped.where(account_id: @account.id).maximum(:position) || 0).to_i + 1
      )
      @purge_solution_folder = FactoryBot.create(
        :solution_folders,
        name: "purge_worker_folder_#{suffix}",
        account_id: @account.id,
        category: @purge_solution_category,
        workspace_id: ws,
        position: 1
      )
      @purge_solution_article = FactoryBot.create(
        :solution_articles,
        title: Faker::Lorem.characters(number: 20),
        description: '<p>purge worker</p>',
        account_id: @account.id,
        folder_id: @purge_solution_folder.id,
        user_id: @agent.id,
        workspace_id: ws,
        position: 1,
        status: Solution::Article::STATUS_KEYS_BY_TOKEN[:draft],
        art_type: Solution::Article::TYPE_KEYS_BY_TOKEN[:permanent]
      )
      @purge_solution_article.update_columns(deleted: true, updated_at: 1.hour.ago)
    end

    it 'uses permanent_delete! for Solution::Article (soft-deletable) instead of destroy!', testID: '61818745' do
      article = Solution::Article.with_deleted.find(@purge_solution_article.id)
      expect(article).to be_deleted
      expect(article).to respond_to(:permanent_delete!)

      expect(article).to receive(:permanent_delete!).and_call_original

      described_class.send(:delete_item, article, [], 'test_shard', @account, 50)

      expect(Solution::Article.unscoped.where(id: @purge_solution_article.id).count).to eq(0)
    end
  end
end
