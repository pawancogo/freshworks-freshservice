# frozen_string_literal: true

module MultiLingual
  module CommonConstants
    DOWNLOAD_TYPE_BY_ID = {
      1 => :master_download,
      2 => :download_translations_by_language,
      3 => :download_outdated_data
    }

    UPLOAD_FILE_STATUS = {
      processing: 1,
      failed: 2,
      outdated: 3,
      uploaded: 4
    }

    MASTER_DOWNLOAD = 1

    PERMITTED_PARAMS = %w(workspace_id module_type language)

    UPLOAD_PARAMS = %w(attachments)

    DOWNLOAD_PARAMS = %w(type)

    SUPPORTED_MODULES = %w(service_catalog)

    DOWNLOADING_TYPE_PARAMS = DOWNLOAD_TYPE_BY_ID.select { |_k, v| [:download_translations_by_language, :download_outdated_data].include?(v) }.keys

    UPLOAD_ERROR_ATTACHMENT_HEADERS = ['File Name', 'Key', 'Error Message']
  end
end
