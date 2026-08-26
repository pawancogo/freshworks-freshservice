class Config < ApplicationRecord

  include ::ConfigConcerns::Callbacks
  include ::InstanceManagement::ConfigurationConcern
  include ::UtilityConcerns::CentralService
  include ::FreshidConcerns::Syncable
	belongs_to_account
	serialize :config, Hash
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id

  alias_attribute :api_name, :config_type

	# if a config_type is to be cached, memcached_keys.yml will require an entry as well
	TYPES_META = {
		nuo_progress: {
			type: 1,
			cache: true
		},
		ml_tfs: {
			type: 2,
			cache: true
		},
		sandbox_config: {
			type: 3,
			cache: true
		},
		scheduled_subscription: {
			type: 4,
			cache: false
		},
		change_planning: {
			type: 5,
			cache: false
		},
		closure_rules_ticket: {
			type: 6,
			cache: true
		},
    ws_closure_rules_ticket:{
      type: 6,
      cache: true,
      workspace: true
    },
		alert_management: {
			type: 7,
			cache: true,
			workspace: true
		},
		predictive_intelligence: {
				type: 8,
				cache: true
		},
		closure_rules_problem: {
				type: 9,
				cache: true
		},
    ws_closure_rules_problem:{
      type: 9,
      cache: true,
      workspace: true
    },
    asset_discovery: {
      type: 10,
			cache: true
		}, # TO-DO: config and related specs to be removed during cleanup of discovery_registration_secret_v2
		requested_for: {
			type: 11,
			cache: true
		},
		workload_management: {
			type: 12,
			cache: false
		},
		ticket_asset_fields: {
			type: 13,
			cache: true
		},
		change_asset_fields: {
			type: 14,
			cache: false
		},
    onboarding_progress_ws: {
      type: 15,
      cache: true,
      workspace: true
    },
    discovery_serial_number:{
      type: 16,
      cache: true
    },
		whitelisted_attachment_extensions: {
			type: 17,
			cache: true
		},
    agent_asset_association_filter:{
      type: 18,
      cache: false
    },
    archival: {
      type: 20,
      cache: true
    },
    collaboration: { type: 21, cache: true },
    status_page: {
      type: 22,
      cache: true,
      workspace: true
    },
    api_v1_deprecation: {
      type: 23,
      cache: false
    },
    freddy: {
      type: 24,
      cache: true
    },
    sla_policy: {
      type: 25,
      cache: true
    },
    device42_discovery: {
      type: 26,
      cache: true
    },
    va_session: {
      type: 27,
      cache: true
    },
    esign_settings: {
      type: 28,
      cache: false,
      workspace: true
    },
    post_incident_reports: {
      type: 29,
      cache: true,
      workspace: true
    },
    agent_handover_links: {
      type: 32,
      cache: true
    },
    skill: {
      type: 30,
      cache: true
    },
    time_tracking: {
      type: 31,
      cache: true
    },
    skillset: {
      type: 33,
      cache: true
    },
    ws_skillset: {
      type: 34,
      cache: true,
      workspace: true
    },
    xla: {
      type: 35,
      cache: true
    },
    solution_article: {
      type: 36,
      cache: true
    }
  }

	private_constant :TYPES_META

	TYPES = TYPES_META.each_with_object({}) { | (key, val), hash |
		hash[key] = val[:type]
	}

  TYPES_BY_TOKEN = TYPES.invert

	# denotes features which will set config to default workspace_id, even for non esm accounts
	# we are making use of this constant in Config.#{key}= method (line. no. 114), inorder to
	# save the config for non-esm accounts as well with workspace_id
	# For example, ams stores all config with workspace_id, In case of non-esm accounts, it stores
	# the workspace_id as PRIMARY_WORKSPACE_DISPLAY_ID
	SET_TO_DEFAULT_WORKSPACE_FEATURE = [:alert_management, :status_page]

	validates :config_type, inclusion: { in: TYPES.values }
	validates :config, presence: true
	validate :valid_config_type, on: :create
	after_commit :clear_cache

  central_publishable central_target: :config, blueprint: ConfigBlueprint

	TYPES.each do |key, value|

    define_method "#{key}?" do
      config_type.eql?(value)
    end

    if TYPES_META[key][:workspace]
      define_singleton_method "#{key}" do |workspace|
        begin
          # for non-esm enabled accounts also, workspace object will be passed for AMS and StatusPage module
          # since the Workspace.current method returns Account.current for these accounts,
          # the workspace object here could be Account.current / Workspace.current
          actual_workspace = Workspace.current
          workspace.make_current if actual_workspace.nil?
          get_object(key)
        ensure
          Workspace.reset_current
          actual_workspace.make_current if actual_workspace.present?
        end
      end

      define_singleton_method "#{key}_config" do |workspace_id|
        public_send("#{key}", workspace_id)&.config
      end

      define_singleton_method "#{key}=" do |json|
        workspace = json.delete(:workspace)
        if workspace.present?
          obj = public_send("#{key}", workspace) || new(config_type: value, workspace_id: workspace.display_id)
          obj.config = json
          obj.save
        end
      end

      define_singleton_method "destroy_#{key}!" do
        # This method can be revisited in sandbox/AMS, based on Workspace.current/item workspace context.
        public_send("#{key}", Workspace.current)&.destroy
      end
    else
      define_singleton_method key do
        get_object(key)
      end

      define_singleton_method "#{key}_config" do
        public_send(key)&.config
      end

      define_singleton_method "#{key}=" do |json|
        obj = public_send(key) || new(config_type: value)
        obj.config = json
        obj.save
      end

      define_singleton_method "destroy_#{key}!" do
        public_send(key)&.destroy
      end
    end
  end

  def self.update_esign_provider(workspace, provider)
    config = esign_settings(workspace)
    config.update!(config: config.config.merge(esign_app_id: provider)) if config
  end

  def self.clear_cache_for(config_key, workspace_id = nil)
    workspace_id.present? ? Current.clear_configs_for(config_key, workspace_id) : Current.clear_configs_for(config_key)
    return unless cached?(config_key)
    key = memcached_keys(config_key)
    MemcacheKeys.delete_from_cache(key)
    Account.current.unset_whitelisted_extensions if config_key.eql?(:whitelisted_attachment_extensions)
  end

  # this method will return configs that belongs to an account, without workspace scoping.
  # In some case, we might require account-level config rather that workspace-level.
  def self.unscoped_config(config_key)
    where(config_type: TYPES[config_key])
  end

  def title
    "#{TYPES_BY_TOKEN[config_type].to_s.split('_').last.capitalize} Closure Rules"
  end

  def api_name
    config_type.to_s
  end

  def check_model_changes?
    true
  end

  def push_to_central_v2?
    @central_changes.present?
  end

  def collect_model_changes
    super
    collect_esign_config_changes
  end

  private

  def class_name
    "::Config"
  end

  def clear_cache
    config_key = cache_config_key(TYPES.key(config_type))
    ::Config.workspaced_config?(config_key) ? self.class.clear_cache_for(config_key, Workspace.current.display_id) : self.class.clear_cache_for(config_key)
  end

  def self.get_object(config_key)
    thread_configs = workspaced_config?(config_key) ? Current.configs(Workspace.current.display_id) : Current.configs
    return thread_configs[config_key] if thread_configs.key?(config_key)
    thread_configs[config_key] = cached?(config_key) ? get_from_cache(config_key) : fetch_from_db(config_key)
  end

  def self.get_from_cache(config_key)
    key = memcached_keys(config_key)
    MemcacheKeys.fetch(key) { fetch_from_db(config_key) }
  end

  def self.fetch_from_db(config_key)
    workspaced_config?(config_key) ? find_by(config_type: TYPES[config_key], workspace_id: Workspace.current.display_id) : find_by(config_type: TYPES[config_key])
  end

  def self.cached?(config_key)
    TYPES_META[config_key][:cache]
  end

  def self.workspaced_config?(config_key)
    TYPES_META[config_key][:workspace]
  end

  def valid_config_type
    query_hash = {config_type: config_type, account_id: account_id}
    query_hash[:workspace_id] = workspace_id
    raise ActiveRecord::RecordNotUnique.new(:duplicate_value) if ::Config.where(query_hash).exists?
  end

  def self.memcached_keys(config_key)
    workspaced_config?(config_key) ? MemcacheKeys.multi_key(config_key, Account.current.id, Workspace.current.display_id) : MemcacheKeys.key(config_key, Account.current.id)
  end

  def cache_config_key(config_key)
    return config_key if global_skillset_config?
    TYPES.key?("ws_#{config_key}".to_sym) ? "ws_#{config_key}".to_sym : config_key
  end

  def config_type_workload?
    config_type.eql?(TYPES[:workload_management])
  end

  def global_skillset_config?
    config_type.eql?(TYPES[:skillset])
  end

  def can_populate_configuration?
    super && (config_type.eql?(TYPES[:closure_rules_ticket]) || config_type.eql?(TYPES[:closure_rules_problem]))
  end

  def config_module_type
    "#{TYPES_BY_TOKEN[config_type].to_s.split('_').last.capitalize}ClosureRulesConfiguration".to_sym
  end

  def collect_esign_config_changes
    return unless config_previously_changed? && esign_settings?
    @central_changes[:config].map! do |config|
      next config if config['esign_app_id'].nil?
      config.merge('esign_app_name' => esign_app_name(config['esign_app_id']))
    end
  end

  def esign_app_name(app_id)
    DocTemplate::Constants::ESIGN_PROVIDER[app_id]
  end
end
