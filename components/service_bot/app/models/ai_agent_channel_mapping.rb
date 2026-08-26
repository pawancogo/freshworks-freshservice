# frozen_string_literal: true

class AiAgentChannelMapping < ApplicationRecord
  include Cache::Memcache::AiAgentChannelMappingCache

  belongs_to_account
  belongs_to :ai_agent, class_name: 'AiAgent', optional: true

  # --------------------
  # Enums
  # --------------------

  enum channel: {
    SLACK: 1,
    MS_TEAMS: 2,
    support_portal: 3,
    GCHAT: 4
  }, _prefix: true

  enum status: {
    draft: 0,
    active: 1,
    archived: 2
  }

  # --------------------
  # Constants
  # --------------------

  DEPLOYMENT_STATUSES = {
    not_configured: 'not_configured',
    deployed_with_testing: 'deployed_with_testing',
    deployed: 'deployed',
    undeployed_with_testing: 'undeployed_with_testing',
    undeployed: 'undeployed'
  }.freeze

  ADDITIONAL_SETTINGS_DEFAULTS = {
    testing_mode: false,
    testing_group: {}
  }.freeze

  # Bootstrap / account-level deployment keys mapped to enum channel values.
  ACCOUNT_LEVEL_CHANNELS = {
    slack: 'SLACK',
    msteams: 'MS_TEAMS',
    support_portal: 'support_portal',
    gchat: 'GCHAT'
  }.freeze

  # --------------------
  # Validations
  # --------------------

  validates :account_id, :ai_agent_id, :channel, :channel_instance_id, presence: true

  # Matches DB uniqueness constraint exactly
  validates :channel_instance_id,
            uniqueness: {
              scope: %i[account_id ai_agent_id channel],
              message: 'mapping already exists for this agent and channel instance'
            }

  validate :validate_single_active_agent_per_channel_instance, if: :activating?

  after_commit :clear_agent_channel_mapping_from_cache, on: %i[update destroy]

  # --------------------
  # Scopes
  # --------------------

  scope :by_channel, ->(channel_type) { where(channel: channel_type) }
  scope :by_ai_agent, ->(ai_agent_id) { where(ai_agent_id: ai_agent_id) }
  scope :by_channel_instance, ->(instance_id) { where(channel_instance_id: instance_id) }
  scope :active, -> { where(status: statuses[:active]) }
  scope :inactive, -> { where(status: statuses[:draft]) }

  # --------------------
  # Class methods
  # --------------------

  # True if the account has at least one active mapping on +channel_type+ with an active AiAgent (any instance).
  def self.active_mapping_exists_for_account_channel?(account_id, channel_type)
    active_mapping_exists_for_account_channel_from_cache?(account_id, channel_type)
  end

  # --------------------
  # JSON helpers
  # --------------------

  def additional_settings
    (self[:additional_settings] || {}).with_indifferent_access
  end

  def update_additional_settings(values = {})
    merged = additional_settings.deep_merge(values || {})
    self[:additional_settings] = merged
  end

  def read_additional_setting(key)
    value = additional_settings[key]
    value.nil? ? ADDITIONAL_SETTINGS_DEFAULTS[key] : value
  end

  def launched_channels
    Array(self[:launched_channels]).map(&:with_indifferent_access)
  end

  def launched_channels=(values)
    super(Array(values).uniq)
  end

  # --------------------
  # Store-like accessors
  # --------------------

  %i[
    testing_mode
    testing_group
    deployed_at
    deployed_by
  ].each do |key|
    define_method(key) do
      read_additional_setting(key)
    end

    define_method("#{key}=") do |value|
      update_additional_settings(key => value)
    end
  end

  # --------------------
  # Deployment logic
  # --------------------

  def deployment_status
    return DEPLOYMENT_STATUSES[:not_configured] if new_record?

    DEPLOYMENT_STATUSES[
      if active?
        testing_mode ? :deployed_with_testing : :deployed
      else
        testing_mode ? :undeployed_with_testing : :undeployed
      end
    ]
  end

  private

  def activating?
    active? && (new_record? || saved_change_to_status?)
  end

  def active_deployment_for_channel_instance
    self.class
        .active
        .includes(:ai_agent)
        .where(
          account_id: account_id,
          channel: channel,
          channel_instance_id: channel_instance_id
        )
        .where.not(ai_agent_id: ai_agent_id)
        .limit(1)
        .first
  end

  def validate_single_active_agent_per_channel_instance
    existing = active_deployment_for_channel_instance
    return unless existing

    errors.add(
      :base,
      :channel_instance_already_deployed,
      message: 'Only one active AI agent is allowed per channel instance',
      deployed_agent_id: existing.ai_agent&.agent_id.to_s,
      deployed_agent_name: existing.ai_agent&.name
    )

    Rails.logger.warn(
      "AiAgentChannelMapping conflict: channel_instance_already_deployed - account_id=#{account_id} " \
      "channel=#{channel} " \
      "channel_instance_id=#{channel_instance_id} " \
      "existing_ai_agent_id=#{existing.ai_agent_id}"
    )
  end

  def clear_agent_channel_mapping_from_cache
    AiAgentChannelMapping.clear_active_agent_channel_instance_mapping_from_cache(account_id, channel, channel_instance_id)
  end
end
