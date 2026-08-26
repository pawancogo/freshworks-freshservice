# frozen_string_literal: true
module MultiLingual
  module ManageTranslationsTestHelper
    def create_dummy_language_mapping(params = {})
      test_language_mapping = FactoryBot.build(:language_mapping,
        language: params[:language] || @account.language,
        status: params[:status] || MultiLingual::UploadConstants::UPLOAD_FILE_STATUS_BY_KEY[:processing],
        module_type: params[:module_type] || 'service_catalog',
        updated_by: params[:updated_by] || @user.id
        )
      test_language_mapping.workspace_id = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      test_language_mapping.account_id = @account.id
      test_language_mapping.save
      test_language_mapping
    end
  end
end
