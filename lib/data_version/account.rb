# frozen_string_literal: true

module DataVersion
  module Account
    extend self

    TPCR_ENTITY_KEYS = %w(TF PF CF RF)

    # All the properties rendered in `api/_/bootstrap/agents_groups` API is rendered from User model.
    # So callback in User is sufficient.
    ENTITY_KEY = {
      'Helpdesk::TicketField' => 'TF',
      'Helpdesk::TicketSource' => 'TF',
      'Itil::SharedPicklistValue' => TPCR_ENTITY_KEYS,
      'Itil::Department' => TPCR_ENTITY_KEYS,
      'Helpdesk::SectionField' => 'TF',
      'User' => 'AG',
      'Group' => 'AG',
      'AgentGroup' => 'AG',
      'Workspace' => TPCR_ENTITY_KEYS,
      'WorkspacePrivilege' => 'AG',
      'Itil::ProblemField' => 'PF',
      'Itil::ChangeField' => 'CF',
      'Itil::ChangeAnalysisField' => 'CF',
      'Itil::ReleaseField' => 'RF'
    }.deep_freeze

    # Used for version_for/etag, api_cache_key. Only possible keys are added here with single module mapping.
    ENTITY_API_KEY = {
      'AgentGroup' => 'AG',
      'Helpdesk::TicketField' => 'TF',
      'Itil::ProblemField' => 'PF',
      'Itil::ChangeField' => 'CF',
      'Itil::ReleaseField' => 'RF'
    }.deep_freeze

    PCR_FIELD_VERSION_TYPES = [Itil::ProblemField, Itil::ChangeField, Itil::ReleaseField]
    FIELD_VERSION_TYPES = [Helpdesk::TicketField] + PCR_FIELD_VERSION_TYPES
    PCR_FIELD_VERSION_TYPES_NAME = PCR_FIELD_VERSION_TYPES.map(&:name).deep_freeze

    GLOBAL_VERSION = 'V2'

    private_constant :ENTITY_KEY, :ENTITY_API_KEY, :GLOBAL_VERSION

    def reset_field_versions(account_id:)
      FIELD_VERSION_TYPES.each do |entity|
        set(account_id: account_id, entity: entity.name)
      end
    end

    def set(account_id:, entity:)
      raise "Invalid entity - #{entity}" unless ENTITY_KEY.key?(entity)
      return add_version(account_id, entity, ENTITY_KEY[entity]) unless ENTITY_KEY[entity].is_a?(Array)
      version = Time.now.utc.to_f
      ENTITY_KEY[entity].each do |entity_key|
        add_version(account_id, entity, entity_key, version)
      end
    end

    def add_version(account_id, entity, entity_key, version = Time.now.utc.to_f)
      Rails.logger.info("Account-Data-Version,a:#{account_id},c:#{entity},k:#{entity_key}")
      BaseRedis.add_to_hash(key(account_id), entity_key, version)
    end

    def get(account_id)
      redis_version = BaseRedis.get_full_hash(key(account_id))

      Base64.strict_encode64("#{GLOBAL_VERSION}/#{redis_version.to_json}")
    end

    def version_for(account_id: Account.current.id, entity: )
      raise ArgumentError, "Invalid ENTITY_API_KEY: [#{entity}]" unless ENTITY_API_KEY.key?(entity)
      BaseRedis.get_value_from_hash_key(key(account_id), ENTITY_API_KEY[entity])
    end

    def etag_for(account_id: Account.current.id, entity:)
      "W/#{Digest::SHA2.hexdigest("#{GLOBAL_VERSION}/#{I18n.locale}/#{version_for(account_id: account_id, entity: entity)}")}"
    end

    def api_cache_key(entity: )
      :"api_cache_#{ENTITY_API_KEY[entity].downcase}"
    end

    def key(account_id)
      Redis::RedisKeys.key(:account_data_version, account_id)
    end
  end
end
