# frozen_string_literal: true

module FileConverter
  module Constants
    MSG_FILE_CONVERSION_FAILED = 'File conversion failed'
    FCS_CONFIG = YAML.load_file(Rails.root.join('config/file_converter.yml'))[Rails.env].deep_symbolize_keys!
    FCS_MULTIPART_ENDPOINT_SUBSTRING = 'fcs-public'
    ENDPOINTS = {
      convert: "#{FCS_CONFIG[:endpoint]}/api/_/fcs/convert"
    }.freeze
  end
end
