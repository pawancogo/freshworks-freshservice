# frozen_string_literal: true

module MultiLingual
  module UploadConstants
    UPLOAD_FILE_STATUS = [
      [:processing, 1],
      [:failed, 2],
      [:outdated, 3],
      [:uploaded, 4]
    ]

    UPLOAD_FILE_STATUS_BY_KEY = Hash[ UPLOAD_FILE_STATUS.map { |m| [m[0], m[1]] } ]
  end
end
