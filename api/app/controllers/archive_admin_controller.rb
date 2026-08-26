# frozen_string_literal: true
class ArchiveAdminController < ApiApplicationController
  skip_before_action :load_object

  def validate_params
    field = ::Archival::ArchivalConstants::ARCHIVED_ENTITIES.each_with_object([]) { |arch_entity, field| field.push("archive_#{arch_entity}_after") }
    params[cname].permit(*field)
  end

  def sanitize_params
    ::Archival::ArchivalConstants::ARCHIVED_ENTITIES.each do |arch_entity|
      key = "archive_#{arch_entity}_after"
      params[cname][key] = ::Archival::ArchivalConstants::DEFAULT_ARCHIVE_PERIOD if !::Archival::ArchivalConstants::SUPPORTED_ARCHIVE_PERIODS[arch_entity].include?(params[cname][key]&.to_i)
    end
  end

  def show
    config_data = Config.archival_config
    response = ::Archival::ArchivalConstants::ARCHIVED_ENTITIES.each_with_object({}) { |arch_entity, response| response["archive_#{arch_entity}_after"] = config_data&.dig("archive_#{ arch_entity }_after".to_sym) || ::Archival::ArchivalConstants::DEFAULT_ARCHIVE_PERIOD }
    @json_response = response.to_json
    render '/json_response'
  end

  def update
    config_data = Config.archival_config || {}
    params[cname].each do |key, value|
      config_data[key.to_sym] = value.to_i
    end
    Config.archival = config_data
    @json_response = { success: true, message: I18n.t('ticket-archival.updated') }.to_json
    render '/json_response'
  end
end
