# frozen_string_literal: true

class ExplorePlan
  KPI_CORRELATION = YAML.load_file(Rails.root.join('app/models/explore_plan/kpi_correlation.yml')).with_indifferent_access
  FEATURES = {
    # feature_name: {
    #   goal: one of GOALS.keys,
    #   current_value: -> (account) { must return a number to compare with threshold },
    #   validate: -> (account) { must return a true/false to validate feature for acc },
    # }
    service_items: {
      goal: :enhance_end_user_experience,
      current_value: -> (account) { account.catalog_items.count }, # we will have default items
      validate: -> (account) { account.features_included?(:service_catalog) }
    },
    solution_articles: {
      goal: :enhance_end_user_experience,
      current_value: -> (account) { account.solution_articles.count },
      validate: -> (_account) { User.current.can_view_all_solutions? }
    },
    employee_onboarding: {
      goal: :enhance_end_user_experience,
      current_value: -> (account) { account.employee_onboarding_form.active? ? 1 : 0 },
      binary: true,
      validate: -> (account) { account.employee_onboarding_enabled? }
    },
    virtual_agent: {
      goal: :enhance_end_user_experience,
      current_value: -> (_account) { VirtualAgent::App.all.count },
      binary: true,
      validate: -> (account) { account.features.virtual_agent? }
    },
    round_robin: {
      goal: :improve_agent_productivity,
      current_value: -> (account) { account.groups.round_robin_groups.count },
      binary: true,
      validate: -> (account) { account.features_included?(:round_robin) }
    },
    ticket_templates: {
      goal: :improve_agent_productivity,
      current_value: -> (account) { account.ticket_templates.count },
      validate: -> (account) { account.features_included?(:form_templates) }
    },
    scenario_automations: {
      goal: :improve_agent_productivity,
      current_value: -> (account) { account.scn_automations.where(active: true).count },
      validate: -> (account) { account.features_included?(:scenario_automations) && User.current.privilege?(:manage_tickets) }
    },
    business_rules: {
      binary: true,
      goal: :improve_agent_productivity,
      current_value: -> (account) { account.business_rules.count },
      validate: -> (account) { account.business_rules_enabled? }
    },
    workflows: {
      goal: :resolve_tickets_faster,
      current_value: -> (account) { account.workflows.count },
      validate: -> (account) { account.workflow_feature_enabled? }
    },
    canned_responses: {
      goal: :resolve_tickets_faster,
      current_value: -> (account) { account.canned_responses.count },
      validate: -> (_account) { true }
    },
    orchestration_apps_integrated: {
      binary: true,
      goal: :resolve_tickets_faster,
      current_value: -> (_account) { 0 }, # TODO: get count of orchestration apps
      validate: -> (account) { account.workflow_orchestration? }
    }
  }.with_indifferent_access

  FEATURE_NAMES = FEATURES.keys.freeze

  GOALS = ExplorePlan::FEATURES.each_with_object({}) do |(key, value), output|
    output[value[:goal]].present? ? (output[value[:goal]] << key) : (output[value[:goal]] = [key])
  end.with_indifferent_access

  TRY_HIGHER_PLAN_CATEGORY = %w[Advanced Ultimate].freeze

  class << self
    def presigned_url
      s3_object = CloudAdapter::Storage.get_object(source_key, S3_CONFIG[:explore_plan_bucket])
      s3_object.presigned_url(:put, expires_in: EXPLORE_PLAN_CONFIG[:presigned_url_expiry])
    end

    def process_source_file
      return unless new_file?
      ExplorePlan::ProcessSourceFile.new(source: source_s3_object).call
    end

    def unset_etag
      BaseRedis.del(Redis::RedisKeys::EXPLORE_PLAN_SOURCE_FILE_ETAG)
    end

    def try_higher_plan_accounts
      BaseRedis.smembers(Redis::RedisKeys::TRY_HIGHER_PLAN_ACCOUNT_IDS)
    end

    def source_body
      CloudAdapter::Storage.read(source_key, S3_CONFIG[:explore_plan_bucket])
    end

    private

    def source_key
      unique_pod_id = "#{PodConfig['CURRENT_POD']}".parameterize
      EXPLORE_PLAN_CONFIG[:source_key] % { unique_pod_id: unique_pod_id }
    end

    def new_file?
      BaseRedis.get_key(Redis::RedisKeys::EXPLORE_PLAN_SOURCE_FILE_ETAG) != etag
    end

    def etag
      source_s3_object.etag
    end

    def source_s3_object
      CloudAdapter::Storage.get_object(source_key, S3_CONFIG[:explore_plan_bucket])
    end
  end
end
