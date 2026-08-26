# frozen_string_literal: true

require 'status_page/engine'

module StatusPage
  STATUS_PAGE_CONFIG = YAML.load_file(Engine.root.join('config', 'status_page.yml'))[Rails.env].deep_symbolize_keys!

  def self.account_config
    Config.unscoped_config(:status_page).first
  end

  def self.temp_flags
    @temp_flags ||= Erm.config.features.select { |_, value| value['owners'].include?(:status_page) }.keys
  end
end
