# frozen_string_literal: true
module InstanceManagement
  class CalculateMissingDependencies < BaseWorker
    sidekiq_options queue: :im_sandbox, retry: 3
    attr_reader :source_account, :target_account_id

    include InstanceManagement::Core::Helpers::ConfigFinderHelper
    BATCH_SIZE_FOR_DEPENDENCY_CALC = 250
    LEVEL_DEPTH = 100

    def perform(args)
      ActsAsTenant.current_tenant = Account.current
      config_set = find_config_set(args[:config_set_id])
      return unless config_set
      @source_account = config_set.source_account
      @target_account_id = config_set.target_account_id
      config_set.safe_send(:destroy_dependents)
      compute_dependencies(config_set)
      config_set.dependency = { status: 'dependency_completed' }
    rescue => exception
      log_error(exception)
      config_set.dependency = { status: 'dependency_failed', comments: exception.message.to_s }
    ensure
      reset_environment
    end

    private

    def compute_dependencies(config_set)
      config_set.config_set_items.find_in_batches(batch_size: BATCH_SIZE_FOR_DEPENDENCY_CALC) do |config_set_item_list|
        missing_dependencies(config_set, config_set_item_list, 1)
      end
    end

    def missing_dependencies(config_set, config_set_item_list, level)
      return if depth_reached?(level)
      all_dependents = get_all_dependencies(config_set_item_list, config_set.source_account)
      Rails.logger.info("ALL dependents list - level - #{level} #{all_dependents.inspect}")
      return if all_dependents.blank?

      required_dependents = []

      # Process all_dependents in batches
      all_dependents.each_slice(BATCH_SIZE_FOR_DEPENDENCY_CALC) do |batch_dependents|
        required_dependents = batch_dependents.select { |dep| dep.required }
        available_dependents = get_available_configurations_in_target(batch_dependents, target_account_id)
        source_account.make_current
        process_missing_dependents(config_set, {available_dependents: available_dependents, all_dependents: batch_dependents, level: level, required_dependents: required_dependents.uniq})
      end
    end

    def process_missing_dependents(config_set, args)
      missing_dependents = fetch_missing_data(args[:available_dependents], args[:all_dependents])
      missing_configs = missing_dependents + args[:required_dependents]
      final_missing_configs = missing_configs.map { |config| (config.parent_entity_api_name.present? && !config.visible) ? config.parent : config }
      final_missing_configs.reject!(&:blank?)

      config_set_items_to_create = build_config_set_items_to_create(final_missing_configs.uniq, config_set.id, args[:level])

      config_set.bulk_save_items(config_set_items_to_create)
      added_config_set_items = config_set.dependent_config_set_items.where(dependency: args[:level])

      missing_dependencies(config_set, added_config_set_items, args[:level] + 1) # process missing dependencies for next level.
    end

    def build_config_set_items_to_create(missing_instance_configs, config_set_id, level)
      missing_instance_configs.map do |dependent|
        {
          entity_api_name: dependent.entity_api_name,
          module_type: dependent.module_type,
          workspace_api_name: dependent.workspace_api_name,
          entity_type: dependent.entity_type,
          dependency: level,
          entity_id: dependent.entity_id,
          title: dependent.title,
          config_set_id: config_set_id
        }
      end
    end

    def fetch_missing_data(available_dependents, all_dependents)
      available_dependent_set = available_dependents.map { |config| config.join('|') }.to_set

      all_dependents.reject do |data|
        available_dependent_set.include?(configuration_key(data))
      end
    end

    def get_all_dependencies(items, account)
      return if items.blank?
      # Fetch configurations with dependencies and dependent configurations in a single query
      configurations = fetch_configurations(items, account).includes(dependent_configurations: :dependencies)
      configurations.flat_map(&:dependent_configurations)
    end

    def log_error(exception)
      Rails.logger.info("Error while calculating missing dependencies - #{exception.message} - #{exception.backtrace}")
    end

    def depth_reached?(level)
      return false if level < LEVEL_DEPTH
      Rails.logger.info("CalculateMissingDependencies has reached MAX level #{level}")
      return true
    end
  end
end
