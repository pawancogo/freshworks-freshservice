# frozen_string_literal: true

class AgentConfig < ApplicationRecord
  self.table_name = 'agent_configs'

  belongs_to_account
  belongs_to :agent, class_name: 'Agent'

  enum config_id: {
    lnb: 1
  }

  # Add new module preferences config keys here such as ticket_details, problem_details, change_details, release_details.
  MODULE_PREFERENCES_CONFIG_KEYS = %w(lnb).freeze

  scope :module_preferences, -> { where(config_id: MODULE_PREFERENCES_CONFIG_KEYS) }

  validates :config_id, :config, presence: true
  validates :agent_id, uniqueness: { scope: [:account_id, :config_id, :workspace_id] }

  before_validation :sanitize_config_for_storage, if: -> { MODULE_PREFERENCES_CONFIG_KEYS.include?(config_id) }

  after_save :clear_agent_module_preferences_cache, if: -> { MODULE_PREFERENCES_CONFIG_KEYS.include?(config_id) }
  after_destroy :clear_agent_module_preferences_cache, if: -> { MODULE_PREFERENCES_CONFIG_KEYS.include?(config_id) }

  private

  def sanitize_config_for_storage
    return unless config.is_a?(Hash) && config.key?('widgets')
    return unless config['widgets'].is_a?(Array)

    # Based on module_type this slice constant should be different later.
    config['widgets'].map! { |w| w.slice(*DynamicUi::LnbConstants::WIDGET_PERSIST_KEYS) }
  end

  def clear_agent_module_preferences_cache
    agent.clear_module_preferences_cache
  end
end
