# frozen_string_literal: true
module AssetActivity
  class MigrationWorker < BaseWorker
    sidekiq_options queue: :adhoc_backend_migration

    MIGRATION_SLEEP_TIME_KEY = 'ASSET_ACTIVITY_MIGRATION_SLEEP'
    MIGRATION_STOP_KEY = 'ASSET_ACTIVITY_MIGRATION_STOP'
    ACTIVE_JOBS_COUNT = 'ASSET_ACTIVITY_MIGRATION_ACTIVE_JOBS_COUNT'
    COMPLETED_JOBS_COUNT_KEY = 'ASSET_ACTIVITY_MIGRATION_COMPLETED_JOBS_COUNT:%{shard}'
    ENQUEUE_FAILED_ACCOUNTS_KEY = 'ASSET_ACTIVITY_REPORTING:ENQUEUE_FAILED_ACCOUNTS'
    MIGRATION_SLEEP_BATCH_SIZE = 5000
    HYPERTRIAL_RETRY_SLEEP_TIME = 5.seconds
    HYPERTRIAL_RETRY_COUNT = 5
    HYPERTRAIL_RATE_LIMIT_COUNTER_KEY = 'ASSET_ACTIVITY_REPORTING:HYPERTRAIL_RATE_LIMIT_COUNTER:%{minute}'
    ALLOWED_HYPERTRAIL_RATE_LIMIT = 1000
    QUEUE_NAME = 'migration_queue'
    FRESHPIPE_MAX_LIMIT = 200000
    FRESHPIPE_MAX_LIMIT_KEY = 'ASSET_ACTIVITY_REPORTING:FRESHPIPE_MAX_LIMIT'
    FRESHPIPE_MAX_CAP_BEFORE_SLEEP = 10000
    FRESHPIPE_MAX_CAP_BEFORE_SLEEP_KEY = 'ASSET_ACTIVITY_REPORTING:FRESHPIPE_MAX_CAP_BEFORE_SLEEP'

    TCPR_MAPPING = {
      'tickets' => Helpdesk::Ticket,
      'changes' => Itil::Change,
      'problems' => Itil::Problem,
      'releases' => Itil::Release
    }

    NONE = 'none'.freeze
    HEALTH_TYPE_NAME_BY_VALUE = Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS.each_with_object({}) { |(k, v), hsh| hsh[v] = I18n.t("ci_type_fields.health.#{k}") }

    FEATURE_ACTIONS = (%w(deleted disabled is_discovery_enabled freshrelease_properties) | TCPR_MAPPING.keys).freeze
    DEFAULT_FIELDS = %w(name asset_tag ci_type_id impact description end_of_life location_id department_id agent_id
      workspace_id user_id assigned_on group_id salvage usage_type depreciation_id).freeze

    DEFAULT_CONSTANT_MAPPING = {
      'impact' => Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_KEY,
      'usage_type' => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY,
      'aws_region' => Itil::AwsConstants::REGION_NAMES_BY_ID,
      'health' => HEALTH_TYPE_NAME_BY_VALUE
    }.freeze

    # Assumeings Accoun.current is always present, hence didn't added the account filter condition
    REFERENCE_MODEL_MAPPING = {
      'ci_type' => [ Cmdb::CiType, 'id = %{value}', 'label'],
      'depreciation' => [ Cmdb::Finance::Depreciation, 'id = %{value}', 'name'],
      'workspace' => [ Workspace, 'display_id = %{value}', 'name'],
      'product' => [ Itil::Product, 'id = %{value}', 'name'],
      'vendor' => [ Itil::Vendor, 'id = %{value}', 'name'],
      'asset_state' => [ Cmdb::CiTypeFieldValues, 'state_id = %{value}', 'name'],
      'domain' => [ Itil::Domain, 'id = %{value}', 'name'],
      'aws_account' => [ Integrations::CloudService, 'id = %{value}', 'name']
    }.freeze

    DEFAULT_FIELDS_TO_TRANSFORM = %w(impact usage_type ci_type depreciation workspace)

    def perform(args)
      begin
        Rails.logger.info("Activities Migration: Active Job Count at the begining of the thread #{BaseRedis.incr_key(ACTIVE_JOBS_COUNT)}")
        Sharding.select_shard_of(args[:acc_id]) do
          Sharding.run_on_replica do
            initialize_redis_keys(args[:acc_id])
            @account = Account.fetch_by_id(args[:acc_id]).make_current
            @shard_name = ShardMapping.lookup_with_account_id(args[:acc_id])&.shard_name
            @asset = account.config_items.find_by(id: args[:asset_id])
            handle_asset_not_found(args[:asset_id]) and return unless @asset
            @prod_deployment_time_in_epoch = args[:prod_deployment_end_time_in_epoch]
            @relationship_fix_dep_time_in_epoch = args[:fix_deployment_end_time_in_epoch]
            @start_time_in_epoch = args[:start_time_in_epoch]
            @allowed_hypertrial_rate_limit = args[:allowed_hypertrial_rate_limit]&.to_i || ALLOWED_HYPERTRAIL_RATE_LIMIT
            @max_asset_jobs_per_unit_time = args[:max_asset_jobs_per_unit_time]
            read_data_from_redis
            migrate
          end
        end
      rescue Sidekiq::Shutdown
        write_data_to_redis(args[:asset_id], 'Sidekiq Shutdown')
      rescue => e
        write_data_to_redis(args[:asset_id], 'an Exception')
        add_asset_to_failed_assets_key(args[:acc_id], args[:asset_id])
        Rails.logger.info("Activities Migration: Exception for Asset: #{args[:asset_id]}(#{asset.display_id if asset}) for account #{args[:acc_id]}, Overall feeds: #{@total_feeds_for_asset}, Error: #{e.message} - #{e.backtrace.join("\n")}")
      ensure
        Rails.logger.info("Activities Migration: Active Job Count at the end of the thread #{BaseRedis.decr_key(ACTIVE_JOBS_COUNT)}")
        Rails.logger.info("Activities Migration: Completed job count: #{BaseRedis.incr_key(COMPLETED_JOBS_COUNT_KEY % {shard: @shard_name})}")
      end
    end

    def migrate
      Rails.logger.info("Activities Migration: Started for Asset: #{asset.id}(#{asset.display_id}) for account #{@account.id}")
      @system_user = account.system_user_from_cache
      @type_field_to_transform = Cmdb::CiTypeField.where(field_type: %w(default_aws_region default_health default_product default_vendor default_asset_state default_domain default_aws_account)).pluck(:name)
      process_activitiy_feeds(asset)
      return if start_token.present? && stop_migration?
      BaseRedis.add_to_hash(@total_feeds_count_key, asset.id, @total_feeds_for_asset)
      BaseRedis.sadd(@asset_activity_completed_assets_key, asset.id)
      cleanup_unwanted_rediskeys
      Rails.logger.info("Activities Migration: Completed for Asset: #{asset.id}(#{asset.display_id}) for account #{@account.id}, Overall feeds: #{@total_feeds_for_asset}")
    end

    private

    attr_reader :account, :asset, :relationship_fix_dep_time_in_epoch, :start_token, :activity

    def initialize_redis_keys(account_id)
      @start_token_key = "ASSET_ACTIVITY_MIGRATION_START_TOKEN:#{account_id}"
      @migrated_count_key = "ASSET_ACTIVITY_MIGRATED_COUNT:#{account_id}"
      @total_feeds_count_key = "ASSET_ACTIVITY_TOTAL_FEED_COUNT:#{account_id}"
      @asset_activity_failed_assets_key = "ASSET_ACTIVITY_MIGRATION_FAILED_ASSETS:#{account_id}"
      @asset_activity_completed_assets_key = "ASSET_ACTIVITY_MIGRATION_COMPLETED_ASSETS_:#{account_id}"
    end

    def cleanup_unwanted_rediskeys
      BaseRedis.hdel(@start_token_key, asset.id)
      BaseRedis.hdel(@migrated_count_key, asset.id)
    end

    def write_data_to_redis(asset_id, msg)
      Rails.logger.info("Activities Migration: Stoped Migration Due to #{msg}")
      BaseRedis.add_to_hash(@start_token_key, asset_id, @start_token) if instance_variable_defined?(:@start_token_key) && @start_token.present?
      BaseRedis.add_to_hash(@migrated_count_key, asset_id, @migrated_count) if instance_variable_defined?(:@migrated_count_key) && @migrated_count.try(:>, 0)
      BaseRedis.add_to_hash(@total_feeds_count_key, asset_id, @total_feeds_for_asset) if instance_variable_defined?(:@total_feeds_count_key) && @total_feeds_for_asset.try(:>, 0)
    end

    def read_data_from_redis
      @start_token = BaseRedis.get_value_from_hash_key(@start_token_key, asset.id) || ''
      @migrated_count = BaseRedis.get_value_from_hash_key(@migrated_count_key, asset.id)&.to_i || 0
      @total_feeds_for_asset = BaseRedis.get_value_from_hash_key(@total_feeds_count_key, asset.id)&.to_i || 0
      BaseRedis.add_to_hash(@total_feeds_count_key, asset.id, @total_feeds_for_asset) if @total_feeds_for_asset == 0
    end

    def handle_asset_not_found(asset_id)
      BaseRedis.add_to_hash(@total_feeds_count_key, asset_id, 0)
      Rails.logger.info("Activities Migration: Asset Not found: #{asset_id} for account #{@account.id}")
    end

    def process_activitiy_feeds(asset)
      hypertrial_page_no = 0
      loop do
        activities = filter_out_non_empty_feeds(activities_from_service(asset))
        hypertrial_page_no += 1
        activities = activities[(@migrated_count % 20)..-1] if @migrated_count.is_a?(Integer) && @migrated_count % 20 != 0
        push_to_central(asset, activities) if activities&.dig(-1, 'timestamp').try(:/, 1000.0).try(:<, relationship_fix_dep_time_in_epoch)
        @start_token = @next_start_token
        if start_token.blank?
          Rails.logger.info("Consumed all the activities for the Asset #{asset.id}(#{asset.display_id}) for account #{@account.id}")
          break
        elsif stop_migration?
          write_data_to_redis(@asset.id, 'Stop Redis Key')
          add_asset_to_failed_assets_key(asset.account_id, asset.id)
          break
        end
      end
    end

    # this methos will return true any value is set to the stop key
    def stop_migration?
      BaseRedis.get_key(MIGRATION_STOP_KEY).present?
    end

    # This method adds an account_id and an asset_id to Appropriate Redis keys.
    def add_asset_to_failed_assets_key(account_id, asset_id)
      BaseRedis.sadd(ENQUEUE_FAILED_ACCOUNTS_KEY, account_id)
      BaseRedis.sadd(@asset_activity_failed_assets_key, asset_id) if instance_variable_defined?(:@asset_activity_failed_assets_key)
    end

    def activities_from_service(asset, retry_count = 1)
      if throttled?
        args = {
          object_type: :asset,
          object_id: asset.display_id,
          account_id: asset.account_id,
          since: (@start_time_in_epoch * 1000).to_i
        }
        args[:start_token] = start_token if start_token.present?

        Rails.logger.info('Activities Migration: Hitting Hypertrial to get Activities')
        response = FreshpipeServices::BaseService.new().from_consumer_raw(:activity_serv, args)
        if response.nil?
          if retry_count <= HYPERTRIAL_RETRY_COUNT
            Rails.logger.info("Activities Migration: Hypertrial treshold reached, Retry count: #{retry_count}, sleeping for #{HYPERTRIAL_RETRY_SLEEP_TIME.inspect}!")
            sleep(HYPERTRIAL_RETRY_SLEEP_TIME)
            return activities_from_service(asset, retry_count + 1)
          else
            raise StandardError.new('Activities Migration: Hypertrial Service is down')
          end
        end
        response = response.with_indifferent_access
        extract_start_token(response.dig(:links, 0, :href))
        response[:data]
      else
        Rails.logger.info("Activities Migration: No credits available sleeping for 2 seconds")
        sleep(2)
        []
      end
    end

    def extract_start_token(url)
      @next_start_token = Rack::Utils.parse_nested_query(url)['start_token'] || ''
    end

    def filter_out_non_empty_feeds(activities)
      activities_filtered = []
      activities.each do |activity|
        if activity[:action].eql?('config_item_update')
          activities_filtered << activity if activity[:content][:changes].present?
        else
          activities_filtered << activity
        end
      end
      activities_filtered
    end

    def throttled?
      (increased_current_limit <= @allowed_hypertrial_rate_limit) ? true : false
    end

    def increased_current_limit
      key = HYPERTRAIL_RATE_LIMIT_COUNTER_KEY % {minute: Time.zone.now().strftime('%M')}
      pipelined_redis do |client|
          client.expire(key, 60)
          client.incr(key)
      end.last
    end

    def pipelined_redis(&block)
      BaseRedis.connection.pipelined do |client|
        newrelic_begin_rescue {
          yield(client) if block_given?
        }
      end
    end

    def push_to_central(asset, activities)
      activities.each do |aty|
        @activity = aty
        next if skip_payload?
        associated_entity = activity['content']['changes']&.keys.first
        if activity['action'].eql?('config_item_update') && TCPR_MAPPING.key?(associated_entity)
          display_text = human_dispaly_id(associated_entity)
          activity['content']['changes'][associated_entity].values.first['human_display_id'] = display_text if display_text
        end
        central_params = transform_central_payload(asset).deep_symbolize_keys
        FreshpipeServices::PushToCentral.new(nil).perform(central_params)
        Rails.logger.info('Activities Migration: Enqueued Asset activity payload')
        @total_feeds_for_asset += get_generated_activities_count
        @migrated_count += 1
      end
    end

    def skip_payload?
      # Update this epoch_time while running for different PODs
      return false if %w(cmdb_application_installation_destroy cmdb_relationship_destroy).include?(activity[:action]) && action_epoch < relationship_fix_dep_time_in_epoch
      return false if action_epoch < @prod_deployment_time_in_epoch
      @migrated_count += 1
      return true
    end

    def freshpipe_enqueue_limit_reached?
      freshpipe_enqueue_check_limit = BaseRedis.get_key(FRESHPIPE_MAX_CAP_BEFORE_SLEEP_KEY)&.to_i || FRESHPIPE_MAX_CAP_BEFORE_SLEEP
      @migrated_count % (freshpipe_enqueue_check_limit / @max_asset_jobs_per_unit_time) == 0
    end

    def current_queue_size
      Sidekiq::Queue.new(QUEUE_NAME).size
    end

    def sidekiq_enqueue_limit
      BaseRedis.get_key(FRESHPIPE_MAX_LIMIT_KEY)&.to_i || FRESHPIPE_MAX_LIMIT
    end

    def human_dispaly_id(associated_entity)
      TCPR_MAPPING[associated_entity].find_by(display_id: activity['content']['changes'][associated_entity].values.first['display_id'])&.human_display_id
    end

    def transform_central_payload(asset)
      build_central_payload(asset)
      %w(action payload_type action_epoch event_timestamp actor model_changes system_changes uuid misc_changes).each do |key|
        send("update_#{key}")
      end

      @central_object.payload[:skip_payload_building] = true
      @central_object.payload
    end

    def build_central_payload(asset)
      @central_object = FreshpipeServices::PushToCentral.new(:central_v2)
      if %w(cmdb_relationship_create cmdb_relationship_destroy).include?(activity['action'])
        relationship_id = parse_relationship_id
        relationship = account.ci_relationships.find(relationship_id) rescue account.ci_relationships.new()
        build_associated_object_payload('relationship', relationship)
      elsif %w(cmdb_application_installation_create cmdb_application_installation_update cmdb_application_installation_destroy).include?(activity['action'])
        installation_id = parse_installation_id
        installation = account.cmdb_application_installations.find(installation_id) rescue account.cmdb_application_installations.new()
        build_associated_object_payload('installation', installation)
      else
        @central_object = asset_central_object
        enrich_model_changes
      end
    end

    def asset_central_object
      return @asset_central_object.deep_dup if defined? @asset_central_object
      @asset_central_object = FreshpipeServices::PushToCentral.new(:central_v2)
      collected_properties = asset.collect_properties_v2()
      @asset_central_object.build_payload(collected_properties)
      @asset_central_object
    end

    def build_associated_object_payload(type, obj)
      collected_properties = obj.collect_properties_v2()
      if obj.new_record?
        klass = ActiveRecord::Base.const_get(collected_properties[:class_name])
        collected_properties[:view] = :v2
        collected_properties[:payload_version] = klass.payload_version
        @central_object.payload = CentralBlueprint.render_as_hash(obj, collected_properties)
        send("update_#{type}_event_properties")
      else
        @central_object.build_payload(collected_properties)
      end
      @central_object.payload[:payload][:model_properties][:asset_object_display_id] = activity[:object][:id]
    end

    def enrich_model_changes
      changes, new_changes = activity[:content][:changes], {}
      changes.each do |change_name, change|
        changes[change_name][0] = NONE if change[0] == '*'
        enrich_model_type_field_changes and next if change_name == 'type_fields'

        change_name = remove_trailing_string(change_name, '_id')
        next unless DEFAULT_FIELDS_TO_TRANSFORM.include?(change_name)
        next if changes[change_name + '_name'].present? # skip if change_name already present

        new_changes[change_name + '_name'] = collect_name_values(change, change_name)
      end
      activity[:content][:changes].merge!(new_changes)
    end

    def enrich_model_type_field_changes
      changes, new_changes = activity[:content][:changes][:type_fields], {}
      changes.each do |change_name, change|
        next unless @type_field_to_transform.include?(change_name)
        change_name = change_name.split('_')
        change_name.pop
        change_name = change_name.join('_')
        next if changes[change_name + '_name'].present? # skip if change_name already present

        change = change.last
        new_changes[change_name + '_name'] = collect_name_values(change, change_name)
      end
      activity[:content][:changes][:type_fields].merge!(new_changes)
    end

    def collect_name_values(change, change_name)
      previous_value, current_value = nil, nil
      if DEFAULT_CONSTANT_MAPPING.key?(change_name)
        previous_value = [NONE, nil].include?(change[0]) ? change[0] : DEFAULT_CONSTANT_MAPPING.dig(change_name, change[0])&.titleize || NONE
        current_value = [NONE, nil].include?(change[1]) ? change[1] : DEFAULT_CONSTANT_MAPPING.dig(change_name, change[1])&.titleize || NONE
      elsif REFERENCE_MODEL_MAPPING.key?(change_name)
        model, condition, value_field = REFERENCE_MODEL_MAPPING[change_name]
        previous_value = [NONE, nil].include?(change[0]) ? change[0] : model.find_by(condition % {value: "#{change[0]}"})&.public_send(value_field) || nil
        current_value = [NONE, nil].include?(change[1]) ? change[1] : model.find_by(condition % {value: "#{change[1]}"})&.public_send(value_field) || nil
      end
      [previous_value, current_value]
    end

    def get_generated_activities_count
      return 1 if %w(cmdb_application_installation_create cmdb_application_installation_update cmdb_application_installation_destroy cmdb_relationship_create cmdb_relationship_destroy).include?(activity['action'])
      count = (activity['action'] == 'config_item_create') ? 1 : 0
      if activity['actor']['type'] == Va::Config::ASSET_WORKFLOW
        activity[:content][:system_changes].each do |system_change|
          count += ((system_change[:changes].keys & activity[:content][:changes].keys) & (FEATURE_ACTIONS | DEFAULT_FIELDS)).count
          count += (system_change[:changes][:type_fields].pluck(:name) & activity[:content][:changes][:type_fields].keys).count if system_change[:changes][:type_fields].present?
        end
      else
        count += (activity[:content][:changes].keys() & (FEATURE_ACTIONS | DEFAULT_FIELDS)).count
        count += activity[:content][:changes][:type_fields].keys().select { |field_name| field_name.split('_').last != 'name' }.count if activity[:content][:changes][:type_fields].present?
      end
      count
    end

    def parse_relationship_id
      activity['action'].eql?('cmdb_relationship_create') ? activity.dig('content', 'changes', 'id', 1) : nil
    end

    def update_relationship_event_properties
      is_destroy = activity[:action].eql?('cmdb_relationship_destroy')
      @central_object.payload[:payload][:associations] = {}
      @central_object.payload[:payload][:associations][:relationship] = {}
      @central_object.payload[:payload][:associations][:relationship][:downstream_relation] = remove_trailing_string(activity.dig(:content, :downstream_relation), '(migration)')
      @central_object.payload[:payload][:associations][:relationship][:upstream_relation] = remove_trailing_string(activity.dig(:content, :upstream_relation), '(migration)')
      @central_object.payload[:payload][:associations][:primary] = {}
      @central_object.payload[:payload][:associations][:primary][:display_id] = activity[:content][:primary_display_id]
      @central_object.payload[:payload][:associations][:primary][:name] = activity[:content][:primary_name]
      @central_object.payload[:payload][:associations][:secondary] = {}
      @central_object.payload[:payload][:associations][:secondary][:display_id] = activity[:content][:secondary_display_id]
      @central_object.payload[:payload][:associations][:secondary][:name] = activity[:content][:secondary_name]
      @central_object.payload[:payload][:model_properties][:primary_type] = is_destroy ? activity[:content][:primary_type] : activity[:content][:changes][:primary_type][1]
      @central_object.payload[:payload][:model_properties][:secondary_type] = is_destroy ? activity[:content][:secondary_type] : activity[:content][:changes][:secondary_type][1]
      update_revelent_association_id
    end

    def remove_trailing_string(string, trailing_string)
      string&.ends_with?(trailing_string) ? string.chomp(trailing_string) : string
    end

    def update_revelent_association_id
      stream = (@central_object.payload.dig(:payload, :model_properties, :primary_type) == 'Cmdb::ConfigItem' and activity[:object][:id] == activity[:content][:primary_display_id] ) ? :primary : :secondary
      @central_object.payload[:payload][:associations][stream][:id] = @asset.id
      @central_object.payload[:payload][:associations][stream][:workspace_id] = @asset.workspace_id
    end

    def parse_installation_id
      activity['action'].eql?('cmdb_application_installation_destroy') ? nil : activity['content']['id']
    end

    def update_installation_event_properties
      @central_object.payload[:payload][:associations] = {}
      @central_object.payload[:payload][:associations][:application] = {}
      @central_object.payload[:payload][:associations][:application][:name] = activity[:content][:application_name]
      @central_object.payload[:payload][:associations][:config_item] = {}
      @central_object.payload[:payload][:associations][:config_item][:id] = activity[:content][:config_item_id]
      @central_object.payload[:payload][:model_properties][:application_version] = activity.dig(:content, :application_version)
    end

    def update_payload_type
      @central_object.payload[:payload_type] = activity['action'] + '_migration'
    end

    def update_action
      @central_object.payload[:payload][:action] = activity['action'].split('_').pop
    end

    def update_action_epoch
      @central_object.payload[:payload][:action_epoch] = action_epoch
    end

    def update_event_timestamp
      @central_object.payload[:payload][:event_timestamp] = Time.at(activity['timestamp'] / 1000).utc.iso8601(3)
    end

    def update_actor
      activity['actor']['type'] = Enrichment::Constant::DISCOVERY_TYPE if activity['actor']['id'] == @system_user.id
      @central_object.payload[:payload][:actor] = activity['actor']
    end

    def update_model_changes
      @central_object.payload[:payload][:changes][:model_changes] = activity['content']['changes']
    end

    def update_system_changes
      @central_object.payload[:payload][:changes][:system_changes] = activity['content']['system_changes']
    end

    def update_uuid
      @central_object.payload[:payload][:uuid] = UUIDTools::UUID.timestamp_create.hexdigest
    end

    def update_misc_changes
      @central_object.payload[:payload][:changes][:misc_changes] = {}
    end

    def action_epoch
      activity['timestamp'] / 1000.0
    end
  end
end

# args = {
#   acc_id: 26754346,
#   asset_id: 10,
#   prod_deployment_end_time_in_epoch:  1709267400.0, # 1/3/24 10:00 am
#   fix_deployment_end_time_in_epoch:   1709498400.0, # 4/3/24 2:10 pm
#   start_time_in_epoch:   1672531200 # 1/01/23 12:00 am
# }
# SidekiqWorker.enqueue(AssetActivity::MigrationWorker, args)
