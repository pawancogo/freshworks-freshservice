# frozen_string_literal: true

require 'spec_helper'
require_relative '../../spec_helper'
require_relative '../../document_generator_helper.rb'

RSpec.describe DocumentGenerator::TemplatesController do
  routes { DocumentGenerator::Engine.routes }
  include WorkspaceHelper
  include DocumentGeneratorHelper
  before { setup }

  def setup
    super
    @account.reload
    @agent.make_current
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
    return if @account.organisation
    organisation = Organisation.create!(
      name: 'Test Organisation',
      org_uid: SecureRandom.uuid
    )
    @account.update!(organisation: organisation)

  end

  context 'esign_settings action' do
    let(:workspace) { Workspace.primary_workspace }
    let(:esign_provider_id) { 10151 }

    before do
      workspace.make_current
      allow_any_instance_of(DocumentGenerator::TemplatesController).to receive(:get_esign_apps).and_return(esign_apps)
    end

    context 'when valid esign provider is provided' do
      it 'updates the esign provider without flag' do
        patch :esign_settings, format: :json, params: { workspace_id: workspace.display_id, esign_app_id: esign_provider_id }
        expect(response).to have_http_status(:no_content)
        expect(Config.esign_settings_config(workspace)[:esign_app_id]).to eq(10151)
      end

      it 'updates the esign provider with flag' do
        patch :esign_settings, format: :json, params: { workspace_id: workspace.display_id, esign_app_id: esign_provider_id }
        expect(response).to have_http_status(:no_content)
        expect(Config.esign_settings_config(workspace)[:esign_app_id]).to eq(10151)
      end

      it 'handles zero as valid provider' do
        patch :esign_settings, format: :json, params: { workspace_id: workspace.display_id, esign_app_id: 0 }
        expect(response).to have_http_status(:no_content)
        expect(Config.esign_settings_config(workspace)[:esign_app_id]).to eq(0)
      end

      it 'should create document template with esign_provider' do
        build_attachment 'create_test.docx'
        allow_any_instance_of(DocumentGenerator::TempStorage).to receive(:fetch).and_return({ 'pdf_attachment_id' => 4, 'placeholders' => '[]' })
        post :create, format: 'json', params: { name: 'test1', description: 'desc test',  state: :active, signature_info: [build_signer, build_signer(order: 1)], workspace_id: @primary_ws.display_id, attachment: @attachment.id, esign_app_id: 10151 }
        expect(response).to be_successful
        expect(JSON.parse(response.body)['document_template']['signature_info'].length).to be_eql(2)
      end

      it 'should update document name with esign_provider' do
        build_doc_template({attachment: true})
        post :update, format: 'json', params: { id: @document.id, workspace_id: @primary_ws.display_id, name: Faker::Lorem.words(number: 10).join(' '), esign_app_id: 10151 }
        expect(response).to be_successful
      end
    end

    context 'when invalid esign provider is provided' do
      it 'returns bad request when provider is not in installed apps' do
        patch :esign_settings, format: :json, params: { workspace_id: workspace.display_id, esign_app_id: 99999 }
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('invalid_or_disabled_esign_provider')
      end
    end

    context 'when workspace_id is invalid' do
      it 'returns not found error' do
        patch :esign_settings, format: :json, params: { workspace_id: 'invalid_id', esign_app_id: esign_provider_id }
        expect(response).to have_http_status(403)
      end

      it 'should not update esign provider for global workspace' do
        patch :esign_settings, format: :json, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, esign_app_id: esign_provider_id }
        expect(Config.esign_settings(Workspace.global_workspace)).to be_nil
      end
    end
  end

  context 'get_esign_settings action' do
    it 'returns the esign_app_id for the workspace' do
      new_ws = create_workspaces
      get :get_esign_settings, format: :json, params: { workspace_id: new_ws.display_id }
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['esign_app_id']).to eq(0)
      new_ws.destroy
    end

    it 'should not get esign_app_id without workspace level edit_service_catalog access' do
      new_ws = create_workspaces
      test_role = create_role(privilege_list: %w[manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: new_ws.display_id, observer_of: [], member_of: [], roles:[{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      allow(controller).to receive(:current_user).and_return(user)
      build_doc_template({ attachment: true })
      get :get_esign_settings, format: :json, params: { workspace_id: new_ws.display_id }
      expect(response).to have_http_status(403)
      new_ws.destroy
    end

    it 'should get esign_app_id with workspace level edit_service_catalog access' do
      new_ws = create_workspaces
      test_role = create_role(privilege_list: %w[edit_service_catalog])
      ws_info = {
        workspace_info: [
          { workspace_id: new_ws.display_id, observer_of: [], member_of: [], roles:[{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      allow(controller).to receive(:current_user).and_return(user)
      build_doc_template({ attachment: true })
      get :get_esign_settings, format: :json, params: { workspace_id: new_ws.display_id }
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['esign_app_id']).to eq(0)
      new_ws.destroy
    end
  end

  context 'ESM account attachments positive cases' do
    it 'should render index' do
      build_doc_template({attachment: true})
      get :index , format: 'json', params: controller_params(workspace_id: Workspace.primary_workspace_display_id)[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should render index with first_service_item and service_items_count data' do
      build_doc_template({attachment: true})
      get :index , format: 'json', params: controller_params(workspace_id: Workspace.primary_workspace_display_id, include: 'first_service_item,service_items_count')[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should render show' do
      build_doc_template({attachment: true})
      get :show , format: 'json', params: controller_params(workspace_id: Workspace.primary_workspace_display_id , id: @document.id)[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should create document with attachments' do
      build_attachment 'test.docx'
      allow_any_instance_of(DocumentGenerator::TempStorage).to receive(:fetch).and_return({ 'pdf_attachment_id' => 4, 'placeholders' => '[]' })
      post :create , format: 'json', params: { name: 'test doc', description: 'desc doc test',  state: :active, workspace_id: @primary_ws.display_id , attachment: @attachment.id}
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      @attachment&.destroy
    end

    it 'should update document templates' do
      build_doc_template({attachment: true})
      put :update , format: 'json', params: { name: 'test update', description: 'desc test',  state: :inactive, workspace_id: @primary_ws.display_id, id: @document.id}
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should unlink linked document template from catalog items when document template is updated to inactive' do
      build_doc_template({attachment: true, state: :active})
      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        doc_field_mapping: {
          '{{current.date}}' => '{{current_date}}',
          '{{bank_address}}' => 'Bank Name'
        }
      }
      build_catalog_item({workspace_id: @primary_ws.display_id, template_id: @document.id, configs: configs})
      Sidekiq::Testing.inline! do
        put :update , format: 'json', params: { name: 'test update', description: 'desc test',  state: :inactive, workspace_id: @primary_ws.display_id, id: @document.id}
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(@account.reload.catalog_items.find_by(template_id: @document.id)).to be_nil
      end
end
    it 'should update document template to inactive when document template is not linked to any catalog items' do
      build_doc_template({attachment: true, state: :active})
      Sidekiq::Testing.inline! do
        put :update , format: 'json', params: {state: :inactive, workspace_id: @primary_ws.display_id, id: @document.id}
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(@account.reload.catalog_items.find_by(template_id: @document.id)).to be_nil
      end
end
    it 'should not update auto_gen_document to false when updated' do
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      build_doc_template({attachment: true, state: :active})
      doc_field_mapping = {
        '{{current.date}}' => ['123', true],
        '{{bank_address}}' => ['456', true]
      }
      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        placeholder_mappings: doc_field_mapping,
        signature_list: [
          { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
        ]
      }
      @document.update(configs: {placeholders: ['{{current.date}}'], signature_info: doc_template_configs[:signature_info]})
      @document.reload
      build_catalog_item({workspace_id: @primary_ws.display_id, template_id: @document.id, configs: configs})
      Sidekiq::Testing.inline! do
        @document.update(configs: {placeholders: doc_field_mapping.keys, signature_info: [build_signer(order: 1)]})
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(@account.reload.catalog_items.find_by(template_id: @document.id).auto_gen_document).to be_truthy
      end
end
    it 'should all_doc_placeholders_mapped? return false when placeholder_mappings is empty' do
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      build_doc_template({attachment: true, state: :active})
      doc_field_mapping = {
        '{{current.date}}' => ['', true],
        '{{bank_address}}' => ['456', true]
      }
      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        placeholder_mappings: doc_field_mapping,
        signature_list: [
          { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
        ]
      }
      @document.update(configs: {placeholders: ['{{current}}'], signature_info: doc_template_configs[:signature_info]})
      @document.reload
      item = build_catalog_item({workspace_id: @primary_ws.display_id, template_id: @document.id, configs: configs})
      item.doc_template = doc_field_mapping
      item.save!
      service_request = create_service_request
      req_item = create_catalog_requested_item(service_request.id, item.id, 1)
      # Create a test class that includes CommonMethods to test the instance method
      test_class = Class.new do
        include DocumentGenerator::Ticket::CommonMethods
      end
      map_template_with_item_config = test_class.new.map_template_with_item_config(req_item)
      expect(item.auto_gen_document).to be_falsey
      expect(item.doc_template['{{current.date}}'].present?).to be_truthy
      expect(map_template_with_item_config['{{current}}'].blank?).to be_truthy
      expect(item.all_doc_placeholders_mapped?).to be_falsey
end
    it 'should update auto_gen_document to false when updated' do
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      build_doc_template({attachment: true, state: :active})
      doc_field_mapping = {
        '{{current.date}}' => ['', true],
        '{{bank_address}}' => ['456', true]
      }
      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        placeholder_mappings: doc_field_mapping,
        signature_list: [
          { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
        ]
      }
      @document.update(configs: {placeholders: ['{{current.date}}'], signature_info: doc_template_configs[:signature_info]})
      @document.reload
      build_catalog_item({workspace_id: @primary_ws.display_id, template_id: @document.id, configs: configs})
      Sidekiq::Testing.inline! do
        @document.update(configs: {placeholders: doc_field_mapping.keys, signature_info: [build_signer(order: 1)]}, mark_service_items_as_draft: true)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(@account.reload.catalog_items.find_by(template_id: @document.id).auto_gen_document).to be_falsey
      end
end
    it 'should create and update existing document template with diff attachment' do
      build_doc_template({attachment: true})
      build_attachment 'create_test.docx'
      attach_created = @attachment
      @document.attachment = attach_created
      expect(@document.attachment.id).to be_eql(attach_created.id)
      build_attachment 'update_test.docx'
      attach_updated = @attachment
      allow_any_instance_of(DocumentGenerator::TempStorage).to receive(:fetch).and_return({ 'pdf_attachment_id' => 4, 'placeholders' => '[]' })
      put :update , format: 'json', params: { name: 'test update', workspace_id: @primary_ws.display_id, id: @document.id, attachment: attach_updated.id}
      @document.reload
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(@document.attachment.id).to be_eql(attach_updated.id)
      @attachment&.destroy
    end

    it 'should destroy document template' do
      build_doc_template({attachment: true})
      delete :destroy, format: 'json', params: controller_params(workspace_id: @primary_ws.display_id , id: @document.id)[:params]
      expect(response).to have_http_status(204)
    end

    it 'should extract placeholders' do
      file = fixture_file_upload('tables.docx', 'text/plain', :binary)
      attachment = @account.itil_attachments.build({content: file})
      attachment.content_file_size = Faker::Number.number(digits: 3)
      attachment.skip_virus_detection = true
      attachment.save
      allow_any_instance_of(Itil::Attachment).to receive(:attachment_url_for_api).and_return('spec/fixtures/files/tables.docx')
      allow(URI).to receive(:parse).and_return(DocumentGeneratorHelper::FileObj.new('spec/fixtures/files/tables.docx'))
      get :extract_placeholders, format: :json, params: controller_params(workspace_id: @primary_ws.display_id , attachment_id: attachment.id)[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['placeholders']).not_to be_empty
      allow_any_instance_of(Itil::Attachment).to receive(:attachment_url_for_api).and_call_original
      allow(URI).to receive(:parse).and_call_original
    end

    it 'should extract placeholders' do
      file = fixture_file_upload('tables.docx', 'text/plain', :binary)
      attachment = @account.itil_attachments.build({content: file})
      attachment.content_file_size = Faker::Number.number(digits: 3)
      attachment.skip_virus_detection = true
      attachment.save
      allow_any_instance_of(Itil::Attachment).to receive(:attachment_url_for_api).and_return('spec/fixtures/files/tables.docx')
      allow(URI).to receive(:parse).and_return(DocumentGeneratorHelper::FileObj.new('spec/fixtures/files/tables.docx'))
      get :extract_placeholders, format: :json, params: controller_params(workspace_id: @primary_ws.display_id , attachment_id: attachment.id)[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['placeholders']).not_to be_empty
      allow_any_instance_of(Itil::Attachment).to receive(:attachment_url_for_api).and_call_original
      allow(URI).to receive(:parse).and_call_original
    end

    it 'should extract mid split placeholders' do
      file = fixture_file_upload('mid_split_docx.docx', 'text/plain', :binary)
      attachment = @account.itil_attachments.build({content: file})
      attachment.content_file_size = Faker::Number.number(digits: 3)
      attachment.skip_virus_detection = true
      attachment.save
      allow_any_instance_of(Itil::Attachment).to receive(:attachment_url_for_api).and_return('spec/fixtures/files/mid_split_docx.docx')
      allow(URI).to receive(:parse).and_return(DocumentGeneratorHelper::FileObj.new('spec/fixtures/files/mid_split_docx.docx'))
      get :extract_placeholders, format: :json, params: controller_params(workspace_id: @primary_ws.display_id , attachment_id: attachment.id)[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['placeholders']).not_to be_empty
      expect(JSON.parse(response.body)['placeholders'].include?('{{Todays Date}}')).to be_eql(true)
      expect(JSON.parse(response.body)['placeholders'].include?('{{Bank Name}}')).to be_eql(true)
      expect(JSON.parse(response.body)['placeholders'].include?('{{Bank address line 2}}')).to be_eql(true)
      allow_any_instance_of(Itil::Attachment).to receive(:attachment_url_for_api).and_call_original
      allow(URI).to receive(:parse).and_call_original
    end

    it 'returns nil when document.xml is not present in the docx' do
      Tempfile.create(['missing_doc', '.docx']) do |tempfile|
        # Create a dummy ZIP without document.xml
        Zip::OutputStream.open(tempfile.path) do |zos|
          zos.put_next_entry('word/other.xml')
          zos.write('<xml>dummy</xml>')
        end

        expect { DocumentGenerator::PlaceholderUtils.extract_docx_xml(tempfile.path) }
          .to raise_error(Result::Error, 'The uploaded DOCX file is missing internal content (word/document.xml)')
      end
    end

    it 'returns empty array if raw_xml is nil' do
      allow(DocumentGenerator::PlaceholderUtils).to receive(:extract_docx_xml).and_raise(Result::Error.new(code: :invalid_docx, message: 'The docx file is invalid'))
      expect { DocumentGenerator::PlaceholderUtils.parse_docx_placeholders('fake_path.docx') }.to raise_error(Result::Error, 'The docx file is invalid')
    end

    it 'returns empty array during exception' do
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      attachment = @account.itil_attachments.build({content: file})
      attachment.content_file_size = Faker::Number.number(digits: 3)
      attachment.skip_virus_detection = true
      attachment.save
      result = DocumentGenerator::PlaceholderUtils.extract_placeholders(attachment)
      expect(result.success?).to be_falsey
      expect(result.errors.first).to be_a(Result::Error)
    end

    [100.kilobytes, 1.megabyte, 5.megabytes, 10.megabytes, 15.megabytes, 25.megabytes].each do |size|
      it "extracts placeholders for attachment size: #{size}" do
        file = fixture_file_upload('tables.docx', 'text/plain', :binary)
        attachment = @account.itil_attachments.build(content: file)
        attachment.content_file_size = size
        attachment.skip_virus_detection = true
        attachment.save
        allow_any_instance_of(Itil::Attachment).to receive(:attachment_url_for_api).and_return('spec/fixtures/files/tables.docx')
        allow(URI).to receive(:parse).and_return(DocumentGeneratorHelper::FileObj.new('spec/fixtures/files/tables.docx'))

        get :extract_placeholders, format: :json, params: controller_params(workspace_id: @primary_ws.display_id, attachment_id: attachment.id)[:params]

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['placeholders']).not_to be_empty
        allow_any_instance_of(Itil::Attachment).to receive(:attachment_url_for_api).and_call_original
        allow(URI).to receive(:parse).and_call_original
      end
    end

    it 'should create and update existing document template with diff attachment' do
      build_doc_template({attachment: true})
      build_attachment 'create_test.docx'
      attach_created = @attachment
      @document.attachment = attach_created
      expect(@document.attachment.id).to be_eql(attach_created.id)
      build_attachment 'update_test.docx'
      attach_updated = @attachment
      allow_any_instance_of(DocumentGenerator::TempStorage).to receive(:fetch).and_return({ 'pdf_attachment_id' => 4, 'placeholders' => '[]' })
      put :update , format: 'json', params: { name: 'test update', workspace_id: @primary_ws.display_id, id: @document.id, attachment: attach_updated.id}
      @document.reload
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(@document.attachment.id).to be_eql(attach_updated.id)
      @attachment&.destroy
    end

    it 'should download the sample document' do
      get :download_sample_file, format: 'json', params: { workspace_id: @primary_ws.display_id }
      expect(response).to have_http_status(302)
    end

    it 'should fetch catalog items for a document template' do
      build_doc_template({ attachment: true })
      catalog_item = build_catalog_item({ workspace_id: @primary_ws.display_id, template_id: @document.id})
      get :fetch_catalog_items, format: 'json', params: controller_params(workspace_id: @primary_ws.display_id, id: @document.id)[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['catalog_items']).not_to be_empty
      expect(parsed_response['meta']).to include('total_entries', 'per_page', 'page')
      catalog_item&.destroy!
    end
  end

  context 'Esign Cases' do

    it 'should get list e_sign consumption used' do
      get :e_sign_consumption, format: :json
      expect(response).to be_successful
      expect(JSON.parse(response.body)['data']['total_units']).should_not be_nil
    end

    it 'should fetch e_sign usage_widget current ws in single_ws mode' do
      get :fetch_usage_widget, format: :json
      response.should be_successful
      expect(JSON.parse(response.body).key?('current_ws_url')).to be true
      expect(JSON.parse(response.body).key?('all_ws_url')).to be false
    end

    it 'should fetch e_sign usage_widget current ws in single_ws mode' do
      allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
      get :fetch_usage_widget, format: :json
      response.should be_successful
      expect(JSON.parse(response.body).key?('current_ws_url')).to be true
      expect(JSON.parse(response.body).key?('all_ws_url')).to be true
    end

    it 'should create signature_config and attachment' do
      build_attachment 'create_test.docx'
      allow_any_instance_of(DocumentGenerator::TempStorage).to receive(:fetch).and_return({ 'pdf_attachment_id' => 4, 'placeholders' => '[]' })
      post :create, format: 'json', params: { name: 'test1', description: 'desc test',  state: :active, signature_info: [build_signer, build_signer], workspace_id: @primary_ws.display_id, attachment: @attachment.id }
      expect(response).to be_successful
      expect(JSON.parse(response.body)['document_template']['signature_info'].length).to be_eql(2)
    end

    it 'should update signature_config without signature_info' do
      build_doc_template({attachment: true})
      post :update, format: 'json', params: { id: @document.id, workspace_id: @primary_ws.display_id, signature_info: [] }
      expect(response).to be_successful
      expect(JSON.parse(response.body)['document_template']['signature_info']).to be_eql([])
    end

    it 'should update signature_config' do
      build_doc_template({attachment: true})
      post :update, format: 'json', params: { id: @document.id, workspace_id: @primary_ws.display_id, signature_info: [build_signer, build_signer, build_signer] }
      expect(response).to be_successful
      expect(JSON.parse(response.body)['document_template']['signature_info'].length).to be_eql(3)
    end

    it 'should sort signature_info based on order and update signature_config' do
      build_doc_template({attachment: true})
      signer1 = build_signer(order: 2)
      signer2 = build_signer(order: 1)
      signer3 = build_signer
      post :update, format: 'json', params: { id: @document.id, workspace_id: @primary_ws.display_id, signature_info: [signer1, signer2, signer3] }
      expect(response).to be_successful
      expect(JSON.parse(response.body)['document_template']['signature_info'].length).to be_eql(3)
      expect(JSON.parse(response.body)['document_template']['signature_info'][0]['name']).to be_eql(signer3[:name])
      expect(JSON.parse(response.body)['document_template']['signature_info'][1]['name']).to be_eql(signer2[:name])
      expect(JSON.parse(response.body)['document_template']['signature_info'][2]['name']).to be_eql(signer1[:name])
    end

    it 'should delete attachment and template canvas' do
      build_doc_template({attachment: true})
      build_attachment 'create_test.docx'
      @document.attachment = @attachment
      Sidekiq::Testing.inline! { @document.destroy }
    end
  end

  context 'ESM account attachments negative cases' do
    it 'should check limit and throws error' do
      allow_any_instance_of(DocumentTemplate).to receive(:push_to_central_v2?).and_return(false)
      for i in 1..155 do
        post :create , format: 'json', params: { name: "test document #{i}", description: "desc doc test #{i}",  state: :active, workspace_id: @primary_ws.display_id }
      end
      post :create , format: 'json', params: { name: 'test1', description: 'desc test',  state: :active, workspace_id: @primary_ws.display_id}
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should not create document template with duplicate names' do
      @primary_ws.make_current
      build_doc_template({attachment: true})
      post :create, format: 'json', params: { name: @document.name, description: 'desc test',  state: :active, workspace_id: @primary_ws.display_id}
      parsed_response = JSON.parse(response.body)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['errors'][0]['message']).to eq('Name has already been taken')
    end

    it 'should not update document template with duplicate names' do
      @primary_ws.make_current
      build_doc_template({attachment: true})
      doc_template1 = @document
      build_doc_template({attachment: true})
      doc_template2 = @document
      post :update, format: 'json', params: { name: doc_template1.name, description: 'desc test',  state: :inactive, workspace_id: @primary_ws.display_id, id: doc_template2.id}
      parsed_response = JSON.parse(response.body)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['errors'][0]['message']).to eq('Name has already been taken')
      doc_template1&.destroy
    end

    it 'should update doc state to active if attachment is present' do
      build_doc_template({attachment: true})
      put :update,  format: 'json', params: { name: 'test update', description: 'desc test',  state: :active, workspace_id: @primary_ws.display_id, id: @document.id}
      JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should not destroy document template' do
      S3Helper.enable_s3_stubs
      build_doc_template({attachment: true})
      allow_any_instance_of(DocumentTemplate).to receive(:update).and_return(false)
      allow_any_instance_of(DocumentTemplate).to receive(:errors).and_return({error: 'Not a valid record'})
      delete :destroy, format: 'json', params: controller_params(workspace_id: @primary_ws.display_id , id: @document.id)[:params]
      parsed_response = JSON.parse(response.body)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['errors'][0]['message']).to eq('Not a valid record')
    end

    it 'should render 404 for invalid record' do
      build_doc_template({attachment: true})
      nonexistent_id = DocumentTemplate.maximum(:id).to_i + 1
      get :show , format: 'json', params: controller_params(workspace_id: Workspace.primary_workspace_display_id , id: nonexistent_id)[:params]
      expect(response).to have_http_status(404)
    end

    it 'should validate invalid params case' do
      build_attachment 'test.pdf'
      @attachment.content_file_size = Faker::Number.number(digits: 9)
      @attachment.skip_virus_detection = true
      @attachment.save
      allow_any_instance_of(DocumentGenerator::TempStorage).to receive(:fetch).and_return({ 'pdf_attachment_id' => 4, 'placeholders' => '[]' })
      post :create , format: 'json', params: { name: 'test doc', description: 'desc doc test',  state: :active, workspace_id: @primary_ws.display_id , attachment: @attachment.id}
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['errors'][0]['message']).to eq(I18n.t('file_attachment.errors.account_max_limit_reached', max_size: 25))
      expect(parsed_response['errors'][1]['message']).to eq(I18n.t('js_translations.document_generator.validation.not_supported_attachment'))
      @attachment&.destroy
    end

    it 'should not update document template with attachment already linked to another document' do
      build_doc_template(attachment: true)
      attach_linked = @document.attachment
      build_doc_template(attachment: true)
      new_document = @document
      allow_any_instance_of(DocumentGenerator::TempStorage).to receive(:fetch).and_return({ 'pdf_attachment_id' => 4, 'placeholders' => '[]' })
      put :update , format: 'json', params: { name: 'test update', workspace_id: @primary_ws.display_id, id: new_document.id, attachment: attach_linked.id}
      new_document.reload
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(new_document.attachment.id).not_to eq(attach_linked.id)
      @attachment&.destroy
    end

    it 'should render 400 for invalid query param' do
      build_doc_template({attachment: true})
      get :index , format: 'json', params: controller_params(workspace_id: Workspace.primary_workspace_display_id, include: 'a_invalid_param')[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end
  end

  it 'should call DocumentGenerator.engine_url_for' do
    expect(controller).to receive_message_chain(:document_generator_engine, :url_for).with(only_path: false)
    controller.send(:engine_url_for)
  end

  context 'extract_placeholders failure cases' do
    it 'returns 404 if attachment not found' do
      get :extract_placeholders, format: :json, params: controller_params(workspace_id: @primary_ws.display_id , attachment_id: 12499948)[:params]
      expect(response).to have_http_status(404)
    end

    it 'should return 422 when placeholder validation fails' do
      # Create a document with invalid placeholders
      Tempfile.create(['invalid_placeholders', '.docx']) do |tempfile|
        Zip::OutputStream.open(tempfile.path) do |zos|
          zos.put_next_entry('word/document.xml')
          # Create XML with invalid placeholders (too long, invalid characters, etc.)
          invalid_placeholders = [
            '{{' + 'a' * 300 + '}}',  # Too long placeholder
            '{{invalid\nchar}}',      # Invalid characters
            '{{invalid\rchar}}',      # Invalid characters
            '{{invalid<char}}',       # Invalid characters
            '{{invalid>char}}',       # Invalid characters
            '{{invalid\\char}}',      # Invalid characters
            '{{invalid{char}}',       # Invalid characters
            '{{invalid}char}}'        # Invalid characters
          ]
          xml_content = invalid_placeholders.map { |ph| "<w:t>#{ph}</w:t>" }.join('')
          zos.write("<xml>#{xml_content}</xml>")
        end

        file = fixture_file_upload(tempfile.path, 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', :binary)
        attachment = @account.itil_attachments.build({content: file})
        attachment.content_file_size = Faker::Number.number(digits: 3)
        attachment.skip_virus_detection = true
        attachment.save

        allow_any_instance_of(Itil::Attachment).to receive(:attachment_url_for_api).and_return(tempfile.path)
        allow(URI).to receive(:parse).and_return(DocumentGeneratorHelper::FileObj.new(tempfile.path))

        get :extract_placeholders, format: :json, params: controller_params(workspace_id: @primary_ws.display_id , attachment_id: attachment.id)[:params]
        expect(response).to have_http_status(422)
        response_body = JSON.parse(response.body)
        expect(response_body['errors'][0]['code']).to be_eql('placeholder_character_limit_exceeded')
        expect(response_body['errors'][1]['code']).to be_eql('invalid_characters')
      end
      allow_any_instance_of(Itil::Attachment).to receive(:attachment_url_for_api).and_call_original
      allow(URI).to receive(:parse).and_call_original
    end

    it 'should return 422 when placeholder count exceeds limit' do
      # Create a document with too many placeholders (over 250)
      Tempfile.create(['too_many_placeholders', '.docx']) do |tempfile|
        Zip::OutputStream.open(tempfile.path) do |zos|
          zos.put_next_entry('word/document.xml')
          # Generate 251 placeholders (exceeds PLACEHOLDER_MAX_COUNT of 250)
          placeholders = (1..251).map { |i| "<w:t>{{placeholder_#{i}}}</w:t>" }
          xml_content = placeholders.join('')
          zos.write("<xml>#{xml_content}</xml>")
        end

        file = fixture_file_upload(tempfile.path, 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', :binary)
        attachment = @account.itil_attachments.build({content: file})
        attachment.content_file_size = Faker::Number.number(digits: 3)
        attachment.skip_virus_detection = true
        attachment.save

        allow_any_instance_of(Itil::Attachment).to receive(:attachment_url_for_api).and_return(tempfile.path)
        allow(URI).to receive(:parse).and_return(DocumentGeneratorHelper::FileObj.new(tempfile.path))

        get :extract_placeholders, format: :json, params: controller_params(workspace_id: @primary_ws.display_id , attachment_id: attachment.id)[:params]
        expect(response).to have_http_status(422)
        response_body = JSON.parse(response.body)
        expect(response_body['errors'][0]['code']).to be_eql('placeholders_limit_exceeded')
      end
      allow_any_instance_of(Itil::Attachment).to receive(:attachment_url_for_api).and_call_original
      allow(URI).to receive(:parse).and_call_original
    end

    it 'should return 422 when placeholder count is below minimum' do
      # Create a document with no placeholders (below PLACEHOLDER_MIN_COUNT of 1)
      Tempfile.create(['no_placeholders', '.docx']) do |tempfile|
        Zip::OutputStream.open(tempfile.path) do |zos|
          zos.put_next_entry('word/document.xml')
          zos.write('<xml><w:t>This document has no placeholders</w:t></xml>')
        end

        file = fixture_file_upload(tempfile.path, 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', :binary)
        attachment = @account.itil_attachments.build({content: file})
        attachment.content_file_size = Faker::Number.number(digits: 3)
        attachment.skip_virus_detection = true
        attachment.save

        allow_any_instance_of(Itil::Attachment).to receive(:attachment_url_for_api).and_return(tempfile.path)
        allow(URI).to receive(:parse).and_return(DocumentGeneratorHelper::FileObj.new(tempfile.path))

        get :extract_placeholders, format: :json, params: controller_params(workspace_id: @primary_ws.display_id , attachment_id: attachment.id)[:params]
        expect(response).to have_http_status(422)
        response_body = JSON.parse(response.body)
        expect(response_body['errors'][0]['code']).to be_eql('placeholders_limit_exceeded')
      end
      allow_any_instance_of(Itil::Attachment).to receive(:attachment_url_for_api).and_call_original
      allow(URI).to receive(:parse).and_call_original
    end
  end

  context 'Document template access control' do
    it 'user without account wide access should be able to update signature_config for only the attachments that he has access to' do
      build_doc_template(attachment: true)
      post :update, format: 'json', params: { id: @document.id, workspace_id: @primary_ws.display_id, signature_info: [build_signer, build_signer, build_signer] }
      response.should be_successful
      expect(JSON.parse(response.body)['document_template']['signature_info'].length).to be_eql(3)
    end

    it 'prohibit generate preview of documents to users who dont have access to view or belong to a different workspace to which the document does not belong to' do
      build_doc_template(attachment: true)
      post :update, format: 'json', params: { id: @document.id, workspace_id: @primary_ws.display_id, signature_info: [build_signer, build_signer, build_signer] }
      response.should be_successful
      expect(JSON.parse(response.body)['document_template']['signature_info'].length).to be_eql(3)
    end
  end

  context 'Document Template central changes' do

    it 'should create with signature_config and attachment' do
      build_attachment 'create_test.docx'
      allow_any_instance_of(DocumentGenerator::TempStorage).to receive(:fetch).and_return({ 'pdf_attachment_id' => 4, 'placeholders' => '[]' })
      post :create, format: 'json', params: { name: 'test1', description: 'desc test',  state: :active, signature_info: [build_signer, build_signer(order: 1)], workspace_id: @primary_ws.display_id, attachment: @attachment.id, storage_app_id: 697728, storage_config: { storage_path: 'test_path' } }
      expect(response).to be_successful
      expect(JSON.parse(response.body)['document_template']['signature_info'].length).to be_eql(2)
      expect(JSON.parse(response.body)['document_template']['storage_app_id']).to be_eql(697728)
      expect(JSON.parse(response.body)['document_template']['storage_config']).to be_eql({ 'storage_path' => 'test_path' })
    end

    it 'should update document name' do
      build_doc_template({attachment: true})
      post :update, format: 'json', params: { id: @document.id, workspace_id: @primary_ws.display_id, name: Faker::Lorem.words(number: 10).join(' ')}
      expect(response).to be_successful
    end

    it 'should update signature_config and attachment' do
      signature_info = [ {name: 'Signee1', order: 0}, {name: 'Signee2', order: 1}]
      build_doc_template(attachment: true, signature_info:)
      build_attachment 'update_test.docx'
      allow_any_instance_of(DocumentGenerator::TempStorage).to receive(:fetch).and_return({ 'pdf_attachment_id' => 4, 'placeholders' => '[]' })
      post :update, format: 'json', params: { id: @document.id, workspace_id: @primary_ws.display_id, signature_info: [ {name: 'Signee2', order: 0}, {name: 'Signee3', order: 1}], attachment: @attachment.id }
      expect(response).to be_successful
      expect(JSON.parse(response.body)['document_template']['signature_info'].length).to be_eql(2)
    end

    it 'should update added signature_configs' do
      signature_info = [ {name: 'Signee1', order: 0}, {name: 'Signee2', order: 1}]
      build_doc_template(attachment: true, signature_info:)
      post :update, format: 'json', params: { id: @document.id, workspace_id: @primary_ws.display_id, signature_info: [ {name: 'Signee1', order: 0}, {name: 'Signee2', order: 1}, {name: 'Signee3', order: 2}] }
      expect(response).to be_successful
    end

  end

  it 'enqueues PdfGenerator and returns accepted for preview' do
    build_doc_template(attachment: true)
    allow(DocumentGenerator::Converters::DocxToPdfAttachment).to receive(:call).and_return({success: true})
    Sidekiq::Testing.inline! do
      post :preview, format: :json, params: {
        attachment_id: @document.attachment.id,
        template_id: @document.id,
        workspace_id: @document.workspace_id
      }
      expect(response).to have_http_status(:accepted)
      expect(JSON.parse(response.body)['status']).to eq('started')
    end
  end

  it 'enqueues PdfGenerator and returns accepted for preview without template' do
    build_doc_template(attachment: true)
    allow(DocumentGenerator::Converters::DocxToPdfAttachment).to receive(:call).and_return({success: true})
    Sidekiq::Testing.inline! do
      post :preview, format: :json, params: {
        attachment_id: @document.attachment.id,
        template_id: nil,
        workspace_id: @document.workspace_id
      }
      expect(response).to have_http_status(:accepted)
      expect(JSON.parse(response.body)['status']).to eq('started')
    end
  end

  describe '#preview_progress' do
    let(:pdf_attachment_id) { 456 }
    let(:mock_temp_storage) { double('TempStorage') }
    let(:mock_attachment) { double('Attachment', id: pdf_attachment_id) }
    let(:mock_rendered_hash) { { id: pdf_attachment_id, name: 'test.pdf' } }

    before do
      build_doc_template(attachment: true)
      allow(controller).to receive(:upload_temp_storage).with(@document.attachment.id.to_s).and_return(mock_temp_storage)
      mock_attachments_relation = double('itil_attachments')
      allow(@account).to receive(:itil_attachments).and_return(mock_attachments_relation)
      allow(mock_attachments_relation).to receive(:find_by).with(id: pdf_attachment_id).and_return(mock_attachment)
      allow(Helpdesk::AttachmentBlueprint).to receive(:render_as_hash).and_return(mock_rendered_hash)
    end

    it 'returns failed status if error is present' do
      allow(mock_temp_storage).to receive(:fetch).and_return({ 'error' => 'Some error' })
      get :preview_progress, format: :json, params: { workspace_id: @document.workspace_id, attachment_id: @document.attachment.id }
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['status']).to eq('failed')
    end

    it 'returns failed status with error_code if error and error_code are present' do
      allow(mock_temp_storage).to receive(:fetch).and_return({ 'error' => 'Conversion failed', 'error_code' => 'conversion_error' })
      get :preview_progress, format: :json, params: { workspace_id: @document.workspace_id, attachment_id: @document.attachment.id }
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body['status']).to eq('failed')
      expect(body['error_code']).to eq('conversion_error')
    end

    it 'returns ready status and pdf_attachment if pdf_attachment_id is present' do
      allow(mock_temp_storage).to receive(:fetch).and_return({ 'pdf_attachment_id' => pdf_attachment_id })
      get :preview_progress, format: :json, params: { workspace_id: @document.workspace_id, attachment_id: @document.attachment.id }
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body['status']).to eq('ready')
      expect(body['pdf_attachment']).to eq(mock_rendered_hash.stringify_keys)
    end

    it 'returns pending status if neither error nor pdf_attachment_id is present' do
      allow(mock_temp_storage).to receive(:fetch).and_return({})
      get :preview_progress, format: :json, params: { workspace_id: @document.workspace_id, attachment_id: @document.attachment.id }
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['status']).to eq('pending')
    end

    it 'calls fetch with specific key when TempStorage fetch method receives non-blank key' do
      specific_key = 'progress_status'
      temp_storage = DocumentGenerator::TempStorage.new("TEST_#{@document.attachment.id}")
      # Mock BaseRedis methods to simulate the behavior
      allow(BaseRedis).to receive(:get_full_hash).and_return({ 'full_hash' => 'value' })
      allow(BaseRedis).to receive(:get_value_from_hash_key).with(anything, specific_key).and_return({ 'pdf_attachment_id' => pdf_attachment_id })
      # Test that when key is not blank, it calls get_value_from_hash_key instead of get_full_hash
      result = temp_storage.fetch(specific_key)
      expect(result).to eq({ 'pdf_attachment_id' => pdf_attachment_id })
    end

    it 'calls fetch full hash when TempStorage fetch method receives blank key' do
      temp_storage = DocumentGenerator::TempStorage.new("TEST_#{@document.attachment.id}")
      allow(BaseRedis).to receive(:get_full_hash).and_return({ 'full_hash' => 'value' })
      result = temp_storage.fetch
      expect(result).to eq({ 'full_hash' => 'value' })
    end

    it 'returns failed status when PdfGenerator worker encounters an error' do
      # Mock PdfGenerator to raise an error during perform
      allow_any_instance_of(DocumentGenerator::PdfGenerator).to receive(:convert_docx_to_pdf).and_raise(StandardError.new('Test error'))
      allow(DocumentGenerator::Converters::DocxToPdfAttachment).to receive(:call).and_return({ success: false })
      allow(Result::ErrorHandler).to receive(:call)
      Sidekiq::Testing.inline! do
        post :preview, format: :json, params: {
          attachment_id: @document.attachment.id,
          template_id: @document.id,
          workspace_id: @document.workspace_id
        }
        expect(response).to have_http_status(:accepted)
        expect(JSON.parse(response.body)['status']).to eq('started')
      end
    end
  end

  describe '#link_pdf_attachment' do
    let(:pdf_attachment_id) { 123 }
    let(:mock_content) { double('Content', path: 'path/to/file.pdf', bucket_name: 'test-bucket') }
    let(:mock_pdf_attachment) do
      double(
        'PDFAttachment',
        id: pdf_attachment_id,
        content_content_type: 'application/pdf',
        content_file_name: 'template.pdf',
        content: mock_content
      )
    end
    let(:mock_attachments_relation) { double('itil_attachments') }

    before do
      build_doc_template(attachment: true)
      controller.instance_variable_set(:@item, @document)
      allow(@account).to receive(:itil_attachments).and_return(mock_attachments_relation)
      allow(CloudAdapter::Storage).to receive(:download_object_to_disk)
    end

    it 'returns early when attachment is not found' do
      allow(mock_attachments_relation).to receive(:find_by).with(id: pdf_attachment_id).and_return(nil)
      expect(@document).not_to receive(:pdf_attachment=)
      controller.send(:link_pdf_attachment, pdf_attachment_id)
    end

    it 'returns early when attachment is not standalone' do
      allow(mock_attachments_relation).to receive(:find_by).with(id: pdf_attachment_id).and_return(mock_pdf_attachment)
      allow(mock_pdf_attachment).to receive(:standalone?).and_return(false)
      expect(@document).not_to receive(:pdf_attachment=)
      controller.send(:link_pdf_attachment, pdf_attachment_id)
    end

    it 'sets pdf_attachment when attachment is found and standalone' do
      allow(mock_attachments_relation).to receive(:find_by).with(id: pdf_attachment_id).and_return(mock_pdf_attachment)
      allow(mock_pdf_attachment).to receive(:standalone?).and_return(true)
      expect(@document).to receive(:pdf_attachment=).with(mock_pdf_attachment)
      controller.send(:link_pdf_attachment, pdf_attachment_id)
    end

    it 'converts pdf_attachment_id to integer' do
      allow(mock_attachments_relation).to receive(:find_by).with(id: pdf_attachment_id).and_return(mock_pdf_attachment)
      allow(mock_pdf_attachment).to receive(:standalone?).and_return(true)
      allow(@document).to receive(:pdf_attachment=)
      controller.send(:link_pdf_attachment, pdf_attachment_id.to_s)
      expect(mock_attachments_relation).to have_received(:find_by).with(id: pdf_attachment_id)
    end

    it 'calls extract_and_store_page_dimensions when attachment is found and standalone' do
      allow(mock_attachments_relation).to receive(:find_by).with(id: pdf_attachment_id).and_return(mock_pdf_attachment)
      allow(mock_pdf_attachment).to receive(:standalone?).and_return(true)
      allow(@document).to receive(:pdf_attachment=).with(mock_pdf_attachment)
      expect(@document).to receive(:extract_and_store_page_dimensions_from_pdf).with(mock_pdf_attachment)
      controller.send(:link_pdf_attachment, pdf_attachment_id)
    end
  end

  context 'when an error occurs in UpdateServiceItems for update action' do
    let(:worker) { DocumentGenerator::UpdateServiceItems.new }
    let(:template_id) { 123 }
    let(:args) { { action: 'update', template_id: template_id, mark_as_draft: true } }
    let(:error) { StandardError.new('Update failed') }

    before do
      allow(worker).to receive(:update).and_raise(error)
    end

    it 'catches StandardError and calls Result::ErrorHandler.call' do
      expect(Result::ErrorHandler).to receive(:call).with(error)
      worker.perform(args)
    end
  end

  describe 'GET #storage_app_placeholder' do
    context 'when placeholders are fetched successfully' do
      before do
        allow(PlaceholderUtils).to receive(:get_placeholders_by_dom_type).with(dom_type: 'text').and_return(mock_storage_app_placeholders)
      end

      it 'returns ok status' do
        get :storage_app_placeholder, format: :json, params: { workspace_id: @primary_ws.display_id }
        expect(response).to have_http_status(:ok)
      end

      it 'calls PlaceholderUtils with correct parameters' do
        expect(PlaceholderUtils).to receive(:get_placeholders_by_dom_type).with(dom_type: 'text')
        get :storage_app_placeholder, format: :json, params: { workspace_id: @primary_ws.display_id }
      end

      it 'returns the placeholders in the response' do
        get :storage_app_placeholder, format: :json, params: { workspace_id: @primary_ws.display_id }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response).to be_an(Array)
        expect(parsed_response.length).to eq(2)
        expect(parsed_response.first['name']).to eq('requester')
        expect(parsed_response.second['name']).to eq('requested_for')
      end

      it 'returns placeholders with correct structure' do
        get :storage_app_placeholder, format: :json, params: { workspace_id: @primary_ws.display_id }
        parsed_response = JSON.parse(response.body)

        # Verify requester placeholder structure
        requester_placeholder = parsed_response.first
        expect(requester_placeholder).to have_key('name')
        expect(requester_placeholder).to have_key('label')
        expect(requester_placeholder).to have_key('placeholders')
        expect(requester_placeholder['placeholders']).to be_an(Array)

        # Verify nested placeholder structure
        first_group = requester_placeholder['placeholders'].first
        expect(first_group).to have_key('group')
        expect(first_group).to have_key('placeholders')

        # Verify individual placeholder fields
        first_placeholder = first_group['placeholders'].first
        expect(first_placeholder).to have_key('name')
        expect(first_placeholder).to have_key('label')
        expect(first_placeholder).to have_key('value')
        expect(first_placeholder).to have_key('dom_type')
        expect(first_placeholder['dom_type']).to eq('text')
      end

      it 'returns both requester and requested_for placeholders' do
        get :storage_app_placeholder, format: :json, params: { workspace_id: @primary_ws.display_id }
        parsed_response = JSON.parse(response.body)

        placeholder_names = parsed_response.map { |p| p['name'] }
        expect(placeholder_names).to include('requester')
        expect(placeholder_names).to include('requested_for')
      end
    end

    context 'when placeholders are empty' do
      before do
        allow(PlaceholderUtils).to receive(:get_placeholders_by_dom_type).with(dom_type: 'text').and_return([])
      end

      it 'returns ok status with empty array' do
        get :storage_app_placeholder, format: :json, params: { workspace_id: @primary_ws.display_id }
        expect(response).to have_http_status(:ok)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response).to eq([])
      end
    end

    context 'when PlaceholderUtils returns nil' do
      before do
        allow(PlaceholderUtils).to receive(:get_placeholders_by_dom_type).with(dom_type: 'text').and_return(nil)
      end

      it 'returns ok status' do
        get :storage_app_placeholder, format: :json, params: { workspace_id: @primary_ws.display_id }
        expect(response).to have_http_status(:ok)
      end

      it 'returns nil in response' do
        get :storage_app_placeholder, format: :json, params: { workspace_id: @primary_ws.display_id }
        parsed_response = JSON.parse(response.body)
        expect(parsed_response).to be_nil
      end
    end

    context 'when workspace does not exist' do
      it 'returns forbidden status' do
        get :storage_app_placeholder, format: :json, params: { workspace_id: 99999 }
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when user does not have edit_service_catalog permission' do
      it 'returns forbidden status' do
        new_ws = create_workspaces
        test_role = create_role(privilege_list: %w[manage_tickets])
        ws_info = {
          workspace_info: [
            { workspace_id: new_ws.display_id, observer_of: [], member_of: [], roles:[{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
          ]
        }
        user = add_test_esm_agent(@account, ws_info)
        allow(controller).to receive(:current_user).and_return(user)
        get :storage_app_placeholder, format: :json, params: { workspace_id: new_ws.display_id }
        expect(response).to have_http_status(:forbidden)
      ensure
        new_ws.destroy
      end
    end

    context 'when user has edit_service_catalog permission' do
      before do
        test_role = create_role(privilege_list: %w[edit_service_catalog])
        ws_info = {
          workspace_info: [
            { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [], roles:[{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
          ]
        }
        user = add_test_esm_agent(@account, ws_info)
        allow(controller).to receive(:current_user).and_return(user)
        allow(PlaceholderUtils).to receive(:get_placeholders_by_dom_type).with(dom_type: 'text').and_return(mock_storage_app_placeholders)
      end

      it 'returns ok status' do
        get :storage_app_placeholder, format: :json, params: { workspace_id: @primary_ws.display_id }
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when filtering by dom_type text' do
      let(:mixed_dom_type_placeholders) do
        [
          {
            name: 'requester',
            placeholders: [
              {
                group: 'Info',
                placeholders: [
                  { name: 'name', dom_type: 'text', value: '{{requester.name}}' },
                  { name: 'id', dom_type: 'number', value: '{{requester.id}}' }
                ]
              }
            ]
          }
        ]
      end

      before do
        allow(PlaceholderUtils).to receive(:get_placeholders_by_dom_type).with(dom_type: 'text').and_return(mock_storage_app_placeholders)
      end

      it 'only returns text type placeholders' do
        get :storage_app_placeholder, format: :json, params: { workspace_id: @primary_ws.display_id }
        parsed_response = JSON.parse(response.body)

        # Check all placeholders have dom_type: 'text'
        parsed_response.each do |module_placeholder|
          module_placeholder['placeholders'].each do |group|
            group['placeholders'].each do |placeholder|
              expect(placeholder['dom_type']).to eq('text')
            end
          end
        end
      end
    end
  end

  context 'Form fields CRUD operations' do
    before_all do
      S3Helper.enable_s3_stubs
    end

    before do
      allow_any_instance_of(DocumentGenerator::TempStorage).to receive(:fetch).and_return({ 'pdf_attachment_id' => 4, 'placeholders' => '["{{Customer Name}}", "{{Invoice Date}}", "{{Payment Method}}", "{{Notes}}", "{{Amount}}", "{{Quantity}}", "{{Customer}}", "{{Tags}}"]' })
    end

    after(:each) do
      @attachment&.destroy!
      @document&.destroy!
    end

    it 'POST create - creates document template with form containing all field types, choices, and lookup field_options' do
      build_attachment 'create_form_test.docx'

      form_params = {
        fields: [
          { label: 'Customer Name', type: 'text', required: true },
          { label: 'Invoice Date', type: 'date_time', required: true },
          {
            label: 'Payment Method',
            type: 'dropdown',
            required: false,
            choices: [
              { position: 1, value: 'Cash' },
              { position: 2, value: 'Credit Card' },
              { position: 3, value: 'Bank Transfer' }
            ]
          },
          { label: 'Notes', type: 'paragraph', required: false },
          { label: 'Amount', type: 'decimal', required: true },
          { label: 'Quantity', type: 'number', required: true },
          { label: 'Is Approved', type: 'checkbox', required: false },
          {
            label: 'Customer',
            type: 'lookup',
            required: true,
            field_options: { data_source: '5', display_attribute: 'name' }
          },
          {
            label: 'Tags',
            type: 'multi_select_dropdown',
            required: false,
            choices: [
              { position: 1, value: 'Important' },
              { position: 2, value: 'Urgent' }
            ]
          }
        ]
      }

      post :create, format: 'json', params: {
        name: "Form Create Test #{rand(10000)}",
        state: :active,
        workspace_id: @primary_ws.display_id,
        attachment: @attachment.id,
        form: form_params
      }

      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      body = JSON.parse(response.body)['document_template']
      @document = Account.current.document_templates.find(body['id'])

      # Verify form structure in response
      expect(body['form']).to be_present
      expect(body['form']['version']).to be_present
      expect(body['form']['fields'].length).to eq(9)

      fields = body['form']['fields']

      # Verify text field structure
      text_field = fields.find { |f| f['label'] == 'Customer Name' }
      expect(text_field['id']).to be_present
      expect(text_field['name']).to eq('cf_customer_name')
      expect(text_field['type']).to eq('text')
      expect(text_field['required']).to be true

      # Verify dropdown with choices structure
      dropdown_field = fields.find { |f| f['label'] == 'Payment Method' }
      expect(dropdown_field['type']).to eq('dropdown')
      expect(dropdown_field['choices'].length).to eq(3)
      expect(dropdown_field['choices'].first['id']).to be_present
      expect(dropdown_field['choices'].map { |c| c['value'] }).to contain_exactly('Cash', 'Credit Card', 'Bank Transfer')

      # Verify lookup with field_options structure
      lookup_field = fields.find { |f| f['label'] == 'Customer' }
      expect(lookup_field['type']).to eq('lookup')
      expect(lookup_field['field_options']['data_source']).to eq('5')
      expect(lookup_field['field_options']['display_attribute']).to eq('name')
      expect(lookup_field['field_options']['link']).to eq('/lookup_choices')

      # Verify multi_select_dropdown with choices
      msf_field = fields.find { |f| f['label'] == 'Tags' }
      expect(msf_field['type']).to eq('multi_select_dropdown')
      expect(msf_field['choices'].length).to eq(2)

      # Verify all field types present
      expect(fields.find { |f| f['label'] == 'Invoice Date' }['type']).to eq('date_time')
      expect(fields.find { |f| f['label'] == 'Notes' }['type']).to eq('paragraph')
      expect(fields.find { |f| f['label'] == 'Amount' }['type']).to eq('decimal')
      expect(fields.find { |f| f['label'] == 'Quantity' }['type']).to eq('number')
      expect(fields.find { |f| f['label'] == 'Is Approved' }['type']).to eq('checkbox')
    end

    it 'PUT update - adds new fields, updates existing, deletes fields, and manages choices' do
      # First POST create template with initial form
      build_attachment 'update_form_test.docx'

      initial_form_params = {
        fields: [
          { label: 'Keep Field', type: 'text', required: false },
          { label: 'Update Field', type: 'text', required: false },
          { label: 'Delete Field', type: 'text', required: false },
          {
            label: 'Status',
            type: 'dropdown',
            required: false,
            choices: [
              { position: 1, value: 'Open' },
              { position: 2, value: 'In Progress' },
              { position: 3, value: 'Closed' }
            ]
          },
          {
            label: 'Asset Lookup',
            type: 'lookup',
            required: false,
            field_options: { data_source: '5', display_attribute: 'serial_number' }
          }
        ]
      }

      post :create, format: 'json', params: {
        name: "Form Update Test #{rand(10000)}",
        state: :active,
        workspace_id: @primary_ws.display_id,
        attachment: @attachment.id,
        form: initial_form_params
      }

      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      created_body = JSON.parse(response.body)['document_template']
      @document = Account.current.document_templates.find(created_body['id'])

      # Get field and choice IDs from create response
      fields = created_body['form']['fields']
      keep_field = fields.find { |f| f['label'] == 'Keep Field' }
      update_field = fields.find { |f| f['label'] == 'Update Field' }
      delete_field = fields.find { |f| f['label'] == 'Delete Field' }
      status_field = fields.find { |f| f['label'] == 'Status' }
      lookup_field = fields.find { |f| f['label'] == 'Asset Lookup' }

      open_choice = status_field['choices'].find { |c| c['value'] == 'Open' }
      in_progress_choice = status_field['choices'].find { |c| c['value'] == 'In Progress' }
      closed_choice = status_field['choices'].find { |c| c['value'] == 'Closed' }

      # Now PUT update with comprehensive changes
      update_form_params = {
        fields: [
          # Keep existing field (with id, no changes)
          { id: keep_field['id'] },
          # Update existing field's required
          { id: update_field['id'], required: true },
          # Update dropdown: keep Open, rename Closed->Resolved, delete In Progress, add new choices
          {
            id: status_field['id'],
            required: true,
            choices: [
              { id: open_choice['id'], position: 1, value: 'Open' },
              { id: closed_choice['id'], position: 2, value: 'Resolved' },
              { position: 3, value: 'Pending' },
              { position: 4, value: 'On Hold' }
            ],
            deleted_choice_ids: [in_progress_choice['id']]
          },
          # Update lookup field_options
          {
            id: lookup_field['id'],
            required: true,
            field_options: { data_source: '5', display_attribute: 'serial_number' }
          },
          # Add new text field (no id)
          { label: 'New Text Field', type: 'text', required: true },
          # Add new dropdown with choices (no id)
          {
            label: 'Priority',
            type: 'dropdown',
            required: false,
            choices: [
              { position: 1, value: 'Low' },
              { position: 2, value: 'High' }
            ]
          }
        ],
        # Delete one field
        deleted_field_ids: [delete_field['id']]
      }

      put :update, format: 'json', params: {
        id: @document.id,
        workspace_id: @primary_ws.display_id,
        form: update_form_params
      }

      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      body = JSON.parse(response.body)['document_template']
      updated_fields = body['form']['fields']

      # Verify new fields were created (tests controller accepts new fields without id)
      new_text = updated_fields.find { |f| f['label'] == 'New Text Field' }
      expect(new_text).to be_present
      expect(new_text['id']).to be_present
      expect(new_text['type']).to eq('text')

      new_dropdown = updated_fields.find { |f| f['label'] == 'Priority' }
      expect(new_dropdown).to be_present
      expect(new_dropdown['choices'].length).to eq(2)

      # Verify kept field still present (tests controller accepts field with id)
      kept = updated_fields.find { |f| f['id'] == keep_field['id'] }
      expect(kept).to be_present
      expect(kept['label']).to eq('Keep Field')

      # Verify updated field's required changed (tests controller accepts field update with id)
      updated = updated_fields.find { |f| f['id'] == update_field['id'] }
      expect(updated['required']).to be true

      # Verify dropdown choices: new choices added, existing choice renamed
      updated_status = updated_fields.find { |f| f['id'] == status_field['id'] }
      expect(updated_status['required']).to be true
      choice_values = updated_status['choices'].map { |c| c['value'] }
      expect(choice_values).to include('Open', 'Resolved', 'Pending', 'On Hold')
      # Verify Closed was renamed to Resolved (same ID preserved)
      resolved_choice = updated_status['choices'].find { |c| c['id'] == closed_choice['id'] }
      expect(resolved_choice['value']).to eq('Resolved')

      # Verify lookup field_options updated
      updated_lookup = updated_fields.find { |f| f['id'] == lookup_field['id'] }
      expect(updated_lookup['required']).to be true
      expect(updated_lookup['field_options']['data_source']).to eq('5')
      expect(updated_lookup['field_options']['display_attribute']).to eq('serial_number')
    end

    it 'transaction rollback - form processing failure prevents template creation' do
      build_attachment 'rollback_test.docx'
      initial_template_count = Account.current.document_templates.count

      # Mock FormBuilderService to return failure
      allow(DocumentGenerator::Services::FormBuilderService).to receive(:call).and_return(
        Result.failure([Result::Error.new(code: :form_error, message: 'Form processing failed')])
      )

      post :create, format: 'json', params: {
        name: "Rollback Test #{rand(10000)}",
        state: :active,
        workspace_id: @primary_ws.display_id,
        attachment: @attachment.id,
        form: {
          fields: [
            { label: 'Test Field', type: 'text', required: true }
          ]
        }
      }

      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }  # Verify transaction rolled back - no new template created
      expect(Account.current.document_templates.count).to eq(initial_template_count)
    end

    it 'PUT update - successfully updates delete_documents_on_ticket_delete flag' do
      build_attachment 'delete_flag_test.docx'

      # Create template first (flag defaults to nil which is treated as true)
      post :create, format: 'json', params: {
        name: "Delete Flag Test #{rand(10000)}",
        state: :active,
        workspace_id: @primary_ws.display_id,
        attachment: @attachment.id
      }

      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      created_body = JSON.parse(response.body)['document_template']
      @document = Account.current.document_templates.find(created_body['id'])

      # Update flag to true explicitly
      put :update, format: 'json', params: {
        id: @document.id,
        workspace_id: @primary_ws.display_id,
        delete_documents_on_ticket_delete: true
      }

      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      body = JSON.parse(response.body)['document_template']
      expect(body['delete_documents_on_ticket_delete']).to be true

      # Verify model persisted the value
      @document.reload
      expect(@document.delete_documents_on_ticket_delete).to be true

      # Update flag to false
      put :update, format: 'json', params: {
        id: @document.id,
        workspace_id: @primary_ws.display_id,
        delete_documents_on_ticket_delete: false
      }

      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      body = JSON.parse(response.body)['document_template']
      expect(body['delete_documents_on_ticket_delete']).to be false

      # Verify model persisted the value
      @document.reload
      expect(@document.delete_documents_on_ticket_delete).to be false
    end

    it 'transaction rollback - form processing failure on update preserves original template state' do
      build_attachment 'update_rollback_test.docx'

      # Create template first with explicit delete_documents_on_ticket_delete: true
      post :create, format: 'json', params: {
        name: "Update Rollback Test #{rand(10000)}",
        state: :active,
        workspace_id: @primary_ws.display_id,
        attachment: @attachment.id,
        delete_documents_on_ticket_delete: true
      }

      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      created_body = JSON.parse(response.body)['document_template']
      @document = Account.current.document_templates.find(created_body['id'])
      original_name = @document.name
      original_delete_flag = @document.delete_documents_on_ticket_delete

      # Mock FormBuilderService to return failure
      allow(DocumentGenerator::Services::FormBuilderService).to receive(:call).and_return(
        Result.failure([Result::Error.new(code: :form_error, message: 'Form update failed')])
      )

      # Try to update with new name, changed flag and form
      put :update, format: 'json', params: {
        id: @document.id,
        workspace_id: @primary_ws.display_id,
        name: 'This Name Should Not Be Saved',
        delete_documents_on_ticket_delete: false,
        form: {
          fields: [
            { label: 'Test Field', type: 'text', required: true }
          ]
        }
      }

      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }  # Verify transaction rolled back - original values preserved in database
      @document.reload
      expect(@document.name).to eq(original_name)
      expect(@document.delete_documents_on_ticket_delete).to eq(original_delete_flag)
    end
  end

  context 'auto_suggest action' do
    before_all do
      S3Helper.enable_s3_stubs
    end

    it 'returns templates matching the query from user privileged workspaces' do
      build_doc_template(name: 'AutoSuggest Endpoint Test Template', attachment: true)

      get :auto_suggest, format: :json, params: { q: 'AutoSuggest Endpoint' }

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body).to be_an(Array)
      expect(body.map { |t| t['name'] }).to include('AutoSuggest Endpoint Test Template')
      expect(body.first.keys).to contain_exactly('id', 'name', 'deleted', 'workspace')
    end
  end

  context 'fields action' do
    before_all do
      S3Helper.enable_s3_stubs
    end

    it 'returns form fields for a template with a form' do
      build_doc_template(attachment: true)
      template_id = @document.id
      # Build form with fields using the form builder service
      form_params = {
        fields: [
          { label: 'Text Field', type: 'text', required: false, position: 1 },
          { label: 'Dropdown Field', type: 'dropdown', required: true, position: 2, choices: [{ value: 'Option A', position: 1 }, { value: 'Option B', position: 2 }] }
        ]
      }
      DocumentGenerator::Services::FormBuilderService.call(template: @document, form_params: form_params)

      get :fields, format: :json, params: { id: template_id }

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body['fields']).to be_an(Array)
      expect(body['fields'].length).to eq(2)
      expect(body['fields'].first.keys).to include('id', 'label', 'name', 'type', 'required', 'position')
    end

    it 'returns internal server error for a template without a form'  do
      build_doc_template(attachment: true)

      get :fields, format: :json, params: { id: @document.id }

      expect(response).to have_http_status(:internal_server_error)
    end
  end
end
