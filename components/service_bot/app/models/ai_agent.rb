# frozen_string_literal: true

class AiAgent < ApplicationRecord
  self.primary_key = :id

  belongs_to_account
  has_many :ai_agent_channel_mappings, class_name: 'AiAgentChannelMapping', inverse_of: :ai_agent

  # Constants
  DEFAULT_LANGUAGE = 'en'
  enum agent_type: { chat: 1}, _prefix: true
  enum status: { active: 1, inactive: 2, suspended: 3, disabled: 4 }, _prefix: true
  enum usage_state: { active: 1, suspended: 2 }, _prefix: true

  validates :account_id, :name, presence: true
  validates :agent_id, presence: true, uniqueness: { scope: :account_id }

  # Scopes
  scope :active, -> { status_active }
  scope :by_agent_id, ->(id) { where(agent_id: id) }
  scope :deployed_on_channel, ->(channel_type, channel_instance_id) {
    joins(:ai_agent_channel_mappings)
      .where(ai_agent_channel_mappings: {
        channel: channel_type,
        channel_instance_id: channel_instance_id,
        status: :active
      })
      .active
  }

  before_validation :set_defaults
  after_commit :deactivate_channel_mappings!, on: :update, if: :status_deactivated?

  after_commit :clear_channel_mappings_from_cache, on: %i[update destroy]

  def additional_properties
    (self[:additional_properties] || {}).with_indifferent_access
  end

  def additional_properties=(new_properties = {})
    new_properties = additional_properties.deep_merge(new_properties || {})
    super(new_properties)
  end

  private

  def clear_channel_mappings_from_cache
    ai_agent_channel_mappings.where(account_id: account_id).in_batches do |batch|
      batch.pluck(:account_id, :channel, :channel_instance_id).each do |mapping_account_id, channel, channel_instance_id|
        AiAgentChannelMapping.clear_active_agent_channel_instance_mapping_from_cache(
          mapping_account_id,
          channel,
          channel_instance_id
        )
      end
    end
  end

  def set_defaults
    self.status ||= :active
    self.usage_state ||= :active
    self.agent_type ||= :chat
    ensure_primary_language!
  end

  def status_deactivated?
    saved_change_to_status? && status_before_last_save == 'active' && !status_active?
  end

  def deactivate_channel_mappings!
    active_mappings = ai_agent_channel_mappings.active.to_a
    return if active_mappings.empty?

    active_mappings.each do |mapping|
      disable_mapping_testing_config(mapping)
      clear_mapping_whitelisting(mapping)
      mapping.update!(status: :draft)
    rescue StandardError => e
      Rails.logger.error(
        "Failed to deactivate AiAgent channel mapping: agent_id=#{agent_id} mapping_id=#{mapping.id} " \
        "status=#{status} error=#{e.class}: #{e.message}"
      )
    end

    Rails.logger.info(
      "AiAgent channel mappings deactivated: agent_id=#{agent_id} count=#{active_mappings.size}"
    )
  end

  def disable_mapping_testing_config(mapping)
    return unless mapping.testing_mode

    ServiceBot::AiAgent::Services::TestingConfigService.new(
      channel_type: mapping.channel,
      channel_instance_id: mapping.channel_instance_id,
      ai_agent_id: id
    ).disable_testing_mode
  rescue StandardError => e
    Rails.logger.error(
      "Failed to disable testing mode during AiAgent cleanup: agent_id=#{agent_id} status=#{status} " \
      "channel=#{mapping.channel} channel_instance_id=#{mapping.channel_instance_id} error=#{e.message}"
    )
  end

  # Removes freshconnect whitelisting for the channel instance so the channels
  # don't stay tagged to subsequent agents deployed on the same workspace/tenant.
  # Errors are swallowed (already logged inside the service) to avoid blocking
  # the broader deactivation flow.
  def clear_mapping_whitelisting(mapping)
    ServiceBot::AiAgent::Services::WhitelistCleanupService.new(
      channel_type: mapping.channel,
      channel_instance_id: mapping.channel_instance_id
    ).call
  end

  def ensure_primary_language!
    properties = additional_properties
    return if properties[:primary_language].present?

    self.additional_properties = properties.merge(primary_language: DEFAULT_LANGUAGE)
  end
end
