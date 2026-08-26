# frozen_string_literal: true
module MultiLingual
  class ManageTranslationValidation < ApiValidation
    attr_accessor :module_type, :language, :type, :attachments

    validates :module_type, required: true, custom_inclusion: { in: ::MultiLingual::CommonConstants::SUPPORTED_MODULES }
    validates :language, required: true, custom_inclusion: { in: Language.all_codes }, if: -> { %w(download, upload).include?(@action) }
    validates :type, required: true, data_type: { rules: Integer }, custom_inclusion: { in: ::MultiLingual::CommonConstants::DOWNLOADING_TYPE_PARAMS }, if: -> { @action.eql?('download') }
    validates :attachments, required: true,
      data_type:
          { rules: Array},
      array:
          { data_type: { rules: Integer, allow_nil: false } }, if: -> { @action.eql?('upload') }

    def initialize(params, action)
      @action = action
      super(params)
    end
  end
end
