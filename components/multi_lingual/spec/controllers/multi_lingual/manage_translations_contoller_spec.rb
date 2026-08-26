# frozen_string_literal: true
require_relative '../../spec_helper'

module MultiLingual
  RSpec.describe ManageTranslationsController, type: :controller, v2_controller: true do
    routes { MultiLingual::Engine.routes }
    include MultiLingual::ManageTranslationsTestHelper
    include AttachmentHelper

    setup :activate_authlogic

    before do
      login_admin
      @primary_language = Account.current.language
      additional = Account.current.account_additional_settings
      additional.supported_languages = %w[es ru-RU]
      additional.save
      @supported_languages = Account.current.supported_languages
    end

    let(:current_account) { @account }
    let(:current_workspace) { Workspace.primary_workspace }

    describe 'GET #languages' do
      context 'without valid params' do

        it 'should not render with unpermitted params' do
          get :languages, params: { workspace_id: current_workspace.display_id, module: 'service_catalog', language: 'fr' }, format: 'json'
          assert_response 400
        end

        it "should not render if the user doesn't have privellege " do
          allow_any_instance_of(User).to receive(:user_workspaces).and_return([])
          get :languages, params: { workspace_id: current_workspace.display_id, module: 'service_catalog' }, format: 'json'
          assert_response 403
        end

        it 'should not render if the module name validation fails' do
          invalid_module = 'ticket'
          get :languages, params: { workspace_id: current_workspace.display_id, module: invalid_module }, format: 'json'
          assert_response 400
          error_messages = JSON.parse(response.body)['errors'].map { |e| e['message'] }
          expect(error_messages).to include(a_string_matching(/It should be one of these values/))
        end

        it 'should not render if the workspace is invalid' do
          invalid_ws_id = Faker::Number.number(digits: 8)
          get :languages, params: { workspace_id: invalid_ws_id, module: 'service_catalog' }, format: 'json'
          assert_response 403
        end
      end

      context 'with valid params' do

        it 'should render all langauges list even though no translations have been uploaded ' do
          get :languages, params: { workspace_id: current_workspace.display_id, module: 'service_catalog' }, format: 'json'
          assert_response 200
          expect(JSON.parse(response.body).keys).to eq(%w(translated_languages base_language))
        end

        it 'should render all langauges list ' do
          create_dummy_language_mapping({language: 'es', workspace_id: current_workspace.display_id, module_type: 'service_catalog', updated_by: @agent.id, status: MultiLingual::UploadConstants::UPLOAD_FILE_STATUS_BY_KEY[:uploaded]})
          get :languages, params: { workspace_id: current_workspace.display_id, module: 'service_catalog' }, format: 'json'
          assert_response 200
          expect(JSON.parse(response.body).keys).to eq(%w(translated_languages base_language))
        end
      end
    end

    describe 'POST #download_master' do

      it 'should download base language file' do
        stub_private_api
        post :download_master, params: { workspace_id: current_workspace.display_id, module: 'service_catalog' }, format: 'json'
        expect(response).to have_http_status(:accepted)
      end
    end

    describe 'POST #upload' do

      context 'without valid params' do

        it 'should not upload if the language is invalid' do
          allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
          stub_private_api
          # Avoid Faker::Lorem.word: it can return real locale codes (e.g. "id", "et") so language
          # passes inclusion and only the missing-attachments error is returned.
          invalid_lang = 'zz-invalid-locale-for-spec'
          post :upload, params: { workspace_id: current_workspace.display_id, module: 'service_catalog', language: invalid_lang }, format: 'json'
          assert_response 400
          error_messages = JSON.parse(response.body)['errors'].map { |e| e['message'] }
          expect(error_messages).to include(a_string_matching(/It should be one of these values/))
        end

        it 'should not upload if the language is not supported by the account' do
          stub_private_api
          unsupported_lang = 'fr'
          post :upload, params: { workspace_id: current_workspace.display_id, module: 'service_catalog', language: unsupported_lang, manage_translation: { attachments: [2] } }, format: 'json'
          assert_response 400
          expect(JSON.parse(response.body)['errors'].first['message']).to eq('This language is not supported by your account')
        end

        it 'should not upload if the translation upload for the language is already being processed' do
          stub_private_api
          lang_mapping = create_dummy_language_mapping({language: @supported_languages.first, workspace_id: current_workspace.display_id, module_type: 'service_catalog', updated_by: @agent.id, status: MultiLingual::UploadConstants::UPLOAD_FILE_STATUS_BY_KEY[:processing]})
          language_name = Language.by_code(lang_mapping.language).name.downcase
          attachment = create_user_draft_attachment
          post :upload, params: { workspace_id: current_workspace.display_id, module: 'service_catalog', language: lang_mapping.language, manage_translation: { attachments: [attachment.id] } }, format: 'json'
          assert_response 400
          expect(JSON.parse(response.body)['message']).to eq("Translation for #{language_name} is already being processed.")
        ensure
          current_workspace.language_mappings.destroy_all
        end

        it 'should not associate attachments if the language_mapping is not created' do
          stub_private_api
          lang = @supported_languages.first
          allow_any_instance_of(MultiLingual::LanguageMapping).to receive(:save).and_return(false)
          expect(controller).not_to receive(:associate_attachments)
          post :upload, params: { workspace_id: current_workspace.display_id, module: 'service_catalog', language: lang, manage_translation: { attachments: [2] } }, format: 'json'
          expect(response).to have_http_status(:accepted)
        end

      end

      context 'with valid params' do

        it 'should upload the attachment and create a new language_mapping with the attachments associated' do
          stub_private_api
          attachment = create_user_draft_attachment
          post :upload, params: { workspace_id: current_workspace.display_id, module: 'service_catalog', language: @supported_languages.first, manage_translation: { attachments: [attachment.id] } }, format: 'json'
          expect(response).to have_http_status(:accepted)
        end

        it 'should upload the attachment and create a new language_mapping with the attachments associated' do
          stub_private_api
          attachment = create_user_draft_attachment
          post :upload, params: { workspace_id: current_workspace.display_id, module: 'service_catalog', language: @supported_languages.first, manage_translation: { attachments: [attachment.id] } }, format: 'json'
          expect(response).to have_http_status(:accepted)
        end

        it 'should upload the attachment and create a new language_mapping while deleting the already the associated attachments' do
          stub_private_api
          lang_mapping = create_dummy_language_mapping({language: @supported_languages.first, workspace_id: current_workspace.display_id, module_type: 'service_catalog', updated_by: @agent.id, status: MultiLingual::UploadConstants::UPLOAD_FILE_STATUS_BY_KEY[:uploaded]})
          lang_mapping.attachments << create_user_draft_attachment
          lang_mapping.attachments << create_user_draft_attachment
          lang_mapping.save
          old_count = lang_mapping.attachments.size
          new_attachment = create_user_draft_attachment
          post :upload, params: { workspace_id: current_workspace.display_id, module: 'service_catalog', language: @supported_languages.first, manage_translation: { attachments: [new_attachment.id] } }, format: 'json'
          expect(lang_mapping.attachments.size).not_to eq(old_count)
          expect(lang_mapping.attachments.first).to eq(new_attachment)
        end
      end
    end

    describe 'POST #download' do

      it "shouldn't download if module is not present in language mapping" do
        stub_private_api
        post :download, params: { workspace_id: current_workspace.display_id, module: 'service_catalog', language: @supported_languages.first, manage_translation: { type: 2 } }, format: 'json'
        assert_response 404
        expect(response).to have_http_status(:not_found)
      end

      it "shouldn't download if translation is not present for that language " do
        stub_private_api
        unuploaded_language = @supported_languages.last
        create_dummy_language_mapping({language: @supported_languages.first, workspace_id: current_workspace.display_id, module_type: 'service_catalog', updated_by: @agent.id, status: MultiLingual::UploadConstants::UPLOAD_FILE_STATUS_BY_KEY[:uploaded]})
        post :download, params: { workspace_id: current_workspace.display_id, module: 'service_catalog', language: unuploaded_language, manage_translation: { type: 2 } }, format: 'json'
        assert_response 404
        expect(response).to have_http_status(:not_found)
      end

      it 'should download language passed file' do
        stub_private_api
        create_dummy_language_mapping({language: @supported_languages.first, workspace_id: current_workspace.display_id, module_type: 'service_catalog', updated_by: @agent.id, status: MultiLingual::UploadConstants::UPLOAD_FILE_STATUS_BY_KEY[:uploaded]})
        post :download, params: { workspace_id: current_workspace.display_id, module: 'service_catalog', language: @supported_languages.first, manage_translation: { type: 2 } }, format: 'json'
        expect(response).to have_http_status(:accepted)
      end
    end

    describe 'DELETE #delete' do

      it "shouldn't delete if language mapping is not present" do
        stub_private_api
        delete :delete, params: { workspace_id: current_workspace.display_id, module: 'service_catalog', language: @supported_languages.first }, format: 'json'
        assert_response 404
        expect(response).to have_http_status(:not_found)
      end

      it "shouldn't enqueue sidekiq job if the language_mapping is not deleted" do
        stub_private_api
        params = { workspace_id: current_workspace.display_id, module: 'service_catalog', language: @supported_languages.first }
        create_dummy_language_mapping({language: @supported_languages.first, workspace_id: current_workspace.display_id, module_type: 'service_catalog', updated_by: @agent.id, status: MultiLingual::UploadConstants::UPLOAD_FILE_STATUS_BY_KEY[:uploaded]})
        allow_any_instance_of(MultiLingual::LanguageMapping).to receive(:destroy).and_return(false)
        expect(SidekiqWorker).not_to receive(:enqueue).with(DeleteTranslationsWorker, params)
        delete :delete, params: params, format: 'json'
      end

      it 'deletes the language data' do
        stub_private_api
        create_dummy_language_mapping({language: @supported_languages.first, workspace_id: current_workspace.display_id, module_type: 'service_catalog', updated_by: @agent.id, status: MultiLingual::UploadConstants::UPLOAD_FILE_STATUS_BY_KEY[:uploaded]})
        delete :delete, params: { workspace_id: current_workspace.display_id, module: 'service_catalog', language: @supported_languages.first }, format: 'json'
        expect(response).to have_http_status(:no_content)
      end
    end
  end
end
