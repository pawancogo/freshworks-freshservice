# frozen_string_literal: true
class ApiCollaborationConfigValidation < ApiValidation
  attr_accessor :ms_teams, :slack

  CHANNEL_MAP = {
    ms_teams: {
      app_enabled_check: -> (params) { params.values.first.key?(:allow_channel_creation) }
    },
    slack: {
      app_enabled_check: -> (_) { false }
    },
    zoom: {
      app_enabled_check: -> (_) { false }
    }
  }.with_indifferent_access

  validates :ms_teams, :slack, data_type: { rules: Hash }, hash: { enabled: { data_type: { rules: 'Boolean' } } }
  validates :ms_teams, data_type: { rules: Hash }, hash: { allow_channel_creation: { data_type: { rules: 'Boolean' } } }
  validate :app_enabled_check, if: -> { CHANNEL_MAP[@collaboration_config.keys.first][:app_enabled_check].call(@collaboration_config) }

  def app_enabled_check
    tool = @collaboration_config.keys.first
    errors.add(:base, message: :app_flag_not_enabled, tool: tool.camelize, code: :operation_not_allowed ) if ::Config.collaboration.config.dig(tool.to_sym, :enabled).blank?
  end
end
