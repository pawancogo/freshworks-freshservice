# frozen_string_literal: true

require "ams/engine"

module Ams
  ALERT_MGMT_CONFIG = YAML.load_file(Engine.root.join('config', 'alert_management.yml'))[Rails.env]

  def self.account_config
    Config.unscoped_config(:alert_management).first
  end

  # Since alerts can be associated to tickets in other workspaces. We need
  # account level (ams feature & config) checks in ticket callbacks and to display primary alert
  # field in workflow
  def self.enabled_in_current_account?
    Account.current.features_included?(:alert_management) && account_config.present?
  end

  def self.temp_flags
    @temp_flags ||= Erm.config.features.select { |_, value| value['owners'].include?(:alert_management) }.keys
  end
end
