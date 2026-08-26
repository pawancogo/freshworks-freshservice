# frozen_string_literal: true

require 'spec_helper'
require_relative '../../spec_helper'
require_relative '../../document_generator_helper.rb'

RSpec.describe ESignature::SignatureRequestsController do
  routes { DocumentGenerator::Engine.routes }
  include WorkspaceHelper
  include DocumentGeneratorHelper
  include ChatbotSettingsHelper
  before { setup }

  def setup
    super
    @account.reload
    @agent.make_current
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
    allow_any_instance_of(ESignature::SignatureRequestsController).to receive(:allowed_to_access?).and_return(true)
    workspace_form = double('WorkspaceForm', fields: [], active_multi_select_fields: [], custom_fields: [], flat_fields: [])
    allow(@account).to receive(:workspace_form_from_cache).and_return(workspace_form)
    create_field_mappings if Workspace.current.ticket_fields.blank?
  end

  context 'E-signature Request Cases' do
    before do
      # catalog requested item creation
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true , configs: doc_template_configs})
      build_request_item
      catalog_requested_doc = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true)
      catalog_requested_doc.save
      @esign_code = Redis::RedisKeys.multi_key(:e_signature_status, Account.current.id, @catalog_requested_item.id)
    end

    it 'should enqueue signature requester worker' do
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @catalog_requested_item.requested_documents.last.id, attachable_type: 'Catalog::RequestedDocument' })
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id,
        attachment_id: helpdesk_attachment.id
      }
      post :create, format: 'json', params: controller_params(args, false)[:params]
      expect(response).to be_successful
      expect(JSON.parse(BaseRedis.get_key(@esign_code))['status']).to be_eql(DocumentGenerator::Constants::PENDING)
    end

    it 'create returns 400 when checklist is incomplete', unstub_s3: true do
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @catalog_requested_item.requested_documents.last.id, attachable_type: 'Catalog::RequestedDocument' })
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      allow_any_instance_of(Catalog::RequestedItem).to receive(:checklist_completed?).and_return(false)
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id,
        attachment_id: helpdesk_attachment.id
      }
      post :create, format: 'json', params: controller_params(args, false)[:params]
      expect(response.status).to eq(400)
      errors = JSON.parse(response.body)['errors'].first
      expect(errors['field']).to eql('stage')
    end

    it 'create succeeds when checklist is completed', unstub_s3: true do
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @catalog_requested_item.requested_documents.last.id, attachable_type: 'Catalog::RequestedDocument' })
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      allow_any_instance_of(Catalog::RequestedItem).to receive(:checklist_completed?).and_return(true)
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id,
        attachment_id: helpdesk_attachment.id
      }
      post :create, format: 'json', params: controller_params(args, false)[:params]
      expect(response).to be_successful
    end

    it 'should raise exception in signature requester worker' do
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments)
      esign_code = Redis::RedisKeys.multi_key(:e_signature_status, Account.current.id, @catalog_requested_item.id)
      args = {
        esign_args: {
          attachment_id: helpdesk_attachment.id,
          template_id: @document.id,
          requested_item_id: @catalog_requested_item.id,
          meta_data: {
            email_meta: :email_meta,
            signature_meta: :signature_meta,
            requester_note_meta: :requester_note_meta
          }
        },
        esign_code: esign_code
      }
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(ESignature::SignatureRequester, args) }
    end

    it 'should raise exception in signature requester worker' do
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments)
      esign_code = Redis::RedisKeys.multi_key(:e_signature_status, Account.current.id, @catalog_requested_item.id)
      allow_any_instance_of(Helpdesk::Attachment).to receive(:content_content_type).and_return('application/pdf')
      args = {
        esign_args: {
          attachment_id: helpdesk_attachment.id,
          template_id: @document.id,
          requested_item_id: @catalog_requested_item.id,
          meta_data: {
            email_meta: :email_meta,
            signature_meta: :signature_meta,
            requester_note_meta: :requester_note_meta
          }
        },
        esign_code: esign_code
      }
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(ESignature::SignatureRequester, args) }
    end

    it 'should send signature_request to dropbox sign' do
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      @account.features.esign_usage.create
      @account.signature_requests.where(requested_item_id: @catalog_requested_item.id).destroy_all
      sign_request_id = SecureRandom.uuid
      signature_request_response = {
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: sign_request_id,
        account_id: @account.id,
        status: 200,
        signatures: [{
          signature_id: SecureRandom.uuid,
          signer_email_address: Faker::Internet.email,
          status_code: :awaiting_signature,
          signer_name: Faker::Name.name,
          last_viewed_at: Time.zone.now,
          last_reminded_at: nil
          }]
      }
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @catalog_requested_item.requested_documents.last.id, attachable_type: 'Catalog::RequestedDocument' })
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id,
        attachment_id: helpdesk_attachment.id,
        template_id: @document.id
      }
      allow_any_instance_of(Account).to receive(:esm_test_esign_expiry_callback?).and_return(true)
      Sidekiq::Testing.inline! do
        post :create, format: 'json', params: controller_params(args, false)[:params]
      end
      expect(response).to be_successful
      expect(@account.signature_requests.find_by(sign_request_id: sign_request_id)).should_not be_nil
    ensure
      helpdesk_attachment.destroy
      @account.features.esign_usage.destroy
    end

    it 'should send signature_request to dropbox sign with native provider' do
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      @account.features.esign_usage.create
      @account.signature_requests.where(requested_item_id: @catalog_requested_item.id).destroy_all
      sign_request_id = SecureRandom.uuid
      signature_request_response = {
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: sign_request_id,
        account_id: @account.id,
        status: 200,
        signatures: [{
          signature_id: SecureRandom.uuid,
          signer_email_address: Faker::Internet.email,
          status_code: :awaiting_signature,
          signer_name: Faker::Name.name,
          last_viewed_at: Time.zone.now,
          last_reminded_at: nil
          }]
      }
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @catalog_requested_item.requested_documents.last.id, attachable_type: 'Catalog::RequestedDocument' })
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id,
        attachment_id: helpdesk_attachment.id,
        template_id: @document.id
      }
      allow_any_instance_of(Account).to receive(:esm_test_esign_expiry_callback?).and_return(true)
      Sidekiq::Testing.inline! do
        post :create, format: 'json', params: controller_params(args, false)[:params]
      end
      expect(response).to be_successful
      expect(@account.signature_requests.find_by(sign_request_id: sign_request_id)).should_not be_nil
    ensure
      helpdesk_attachment.destroy
      @account.features.esign_usage.destroy
    end

    it 'should remove esign_code from Redis on successful native signature request' do
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      @account.features.esign_usage.create
      @account.signature_requests.where(requested_item_id: @catalog_requested_item.id).destroy_all
      sign_request_id = SecureRandom.uuid
      signature_request_response = {
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: sign_request_id,
        account_id: @account.id,
        status: 200,
        signatures: [{
          signature_id: SecureRandom.uuid,
          signer_email_address: Faker::Internet.email,
          status_code: :awaiting_signature,
          signer_name: Faker::Name.name,
          last_viewed_at: Time.zone.now,
          last_reminded_at: nil
        }]
      }
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @catalog_requested_item.requested_documents.last.id, attachable_type: 'Catalog::RequestedDocument' })
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id,
        attachment_id: helpdesk_attachment.id,
        template_id: @document.id
      }
      allow_any_instance_of(Account).to receive(:esm_test_esign_expiry_callback?).and_return(true)

      # Stub the privilege check
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(User.current)
      allow(User.current).to receive(:privilege?).and_return(true)

      # Stub FileConverter to avoid FcsProxy initialization issues in worker context
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return(
        { success: true, data: { file_size: 1024 } }
      )
      post :create, format: 'json', params: controller_params(args, false)[:params]
      args = {
        esign_args: {
          attachment_id: helpdesk_attachment.id,
          template_id: @document.id,
          requested_item_id: @catalog_requested_item.id,
          requested_document_id: @catalog_requested_item.requested_documents.last.id,
          meta_data: {
            email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
            signature_meta: [{ name: Faker::Name.name, email_address: Faker::Internet.email }]
          }
        },
        esign_code: @esign_code
      }
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(ESignature::SignatureRequester, args)
        expect(BaseRedis.get_key(@esign_code)).to be_nil
      end
      expect(response).to be_successful
    end

    it 'should not send signature_request to dropbox with docusign provider' do
      @document.esign_app_id = 10151
      @document.save!
      @document.reload
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      @account.features.esign_usage.create
      @account.signature_requests.where(requested_item_id: @catalog_requested_item.id).destroy_all
      sign_request_id = SecureRandom.uuid
      signature_request_response = {
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: sign_request_id,
        account_id: @account.id,
        status: 200,
        signatures: [{
          signature_id: SecureRandom.uuid,
          signer_email_address: Faker::Internet.email,
          status_code: :awaiting_signature,
          signer_name: Faker::Name.name,
          last_viewed_at: Time.zone.now,
          last_reminded_at: nil
          }]
      }
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        doc_field_mapping: {
          '{{current.date}}' => '{{ticket.custom_date}}',
          '{{bank_address}}' => 'Bank Name'
        },
        signature_list: [
          { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
        ]
      }
      item = @catalog_requested_item.item
      item.configs = configs
      item.save!
      item.reload
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @catalog_requested_item.requested_documents.last.id, attachable_type: 'Catalog::RequestedDocument' })
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id,
        attachment_id: helpdesk_attachment.id,
        template_id: @document.id
      }
      allow_any_instance_of(Account).to receive(:esm_test_esign_expiry_callback?).and_return(true)
      Sidekiq::Testing.inline! do
        post :create, format: 'json', params: controller_params(args, false)[:params]
        expect(response.status).to be_eql(422)
      end
    ensure
      helpdesk_attachment.destroy
      @account.features.esign_usage.destroy
    end

    it 'should send signature_request and update requester_note_meta in requested_document' do
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      @account.features.esign_usage.create
      @account.signature_requests.where(requested_item_id: @catalog_requested_item.id).destroy_all
      catalog_requested_doc = @catalog_requested_item.requested_documents.last
      sign_request_id = SecureRandom.uuid
      signature_request_response = {
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: sign_request_id,
        account_id: @account.id,
        status: 200,
        signatures: [{
          signature_id: SecureRandom.uuid,
          signer_email_address: Faker::Internet.email,
          status_code: :awaiting_signature,
          signer_name: Faker::Name.name,
          last_viewed_at: Time.zone.now,
          last_reminded_at: nil
          }]
      }
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments)
      helpdesk_attachment.attachable_id = catalog_requested_doc.id
      helpdesk_attachment.attachable_type = catalog_requested_doc.class
      helpdesk_attachment.save!
      allow_any_instance_of(Account).to receive(:esm_test_esign_expiry_callback?).and_return(false)
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id,
        attachment_id: helpdesk_attachment.id,
        template_id: @document.id
      }
      Sidekiq::Testing.inline! do
        post :create, format: 'json', params: controller_params(args, false)[:params]
      end
      expect(response).to be_successful
      expect(@account.signature_requests.find_by(sign_request_id: sign_request_id)).should_not be_nil
      expect(catalog_requested_doc.reload.signature_meta['body']).to be_eql(args[:requester_note_meta][:body])
    ensure
      helpdesk_attachment.destroy
      @account.features.esign_usage.destroy
    end

    it 'should send signature_request to dropbox sign with necessary privilege' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets generate_view_docs generate_view_restricted_docs])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      agent.make_current
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      @account.features.esign_usage.create
      @account.signature_requests.where(requested_item_id: @catalog_requested_item.id).destroy_all
      sign_request_id = SecureRandom.uuid
      signature_request_response = {
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: sign_request_id,
        account_id: @account.id,
        status: 200,
        signatures: [{
          signature_id: SecureRandom.uuid,
          signer_email_address: Faker::Internet.email,
          status_code: :awaiting_signature,
          signer_name: Faker::Name.name,
          last_viewed_at: Time.zone.now,
          last_reminded_at: nil
          }]
      }
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @catalog_requested_item.requested_documents.last.id, attachable_type: 'Catalog::RequestedDocument' })
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id,
        attachment_id: helpdesk_attachment.id,
        template_id: @document.id
      }
      Sidekiq::Testing.inline! do
        post :create, format: 'json', params: controller_params(args, false)[:params]
      end
      expect(response).to be_successful
      expect(@account.signature_requests.find_by(sign_request_id: sign_request_id)).should_not be_nil
    ensure
      helpdesk_attachment.destroy
      @account.features.esign_usage.destroy
    end

    it 'should send signature_request to dropbox sign' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      agent.make_current
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      @account.features.esign_usage.create
      @account.signature_requests.where(requested_item_id: @catalog_requested_item.id).destroy_all
      sign_request_id = SecureRandom.uuid
      signature_request_response = {
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: sign_request_id,
        account_id: @account.id,
        status: 200,
        signatures: [{
          signature_id: SecureRandom.uuid,
          signer_email_address: Faker::Internet.email,
          status_code: :awaiting_signature,
          signer_name: Faker::Name.name,
          last_viewed_at: Time.zone.now,
          last_reminded_at: nil
          }]
      }
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @catalog_requested_item.requested_documents.last.id, attachable_type: 'Catalog::RequestedDocument' })
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id,
        attachment_id: helpdesk_attachment.id,
        template_id: @document.id
      }
      Sidekiq::Testing.inline! do
        post :create, format: 'json', params: controller_params(args, false)[:params]
      end
      expect(response.status).to be_eql(403)
      expect(@account.signature_requests.find_by(sign_request_id: sign_request_id)).should_not be_nil
    ensure
      helpdesk_attachment.destroy
      @account.features.esign_usage.destroy
    end

    it 'should send signature_request to dropbox sign' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets generate_view_docs generate_view_restricted_docs])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      agent.make_current
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      @account.features.esign_usage.create
      @account.signature_requests.where(requested_item_id: @catalog_requested_item.id).destroy_all
      sign_request_id = SecureRandom.uuid
      signature_request_response = {
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: sign_request_id,
        account_id: @account.id,
        status: 200,
        signatures: [{
          signature_id: SecureRandom.uuid,
          signer_email_address: Faker::Internet.email,
          status_code: :awaiting_signature,
          signer_name: Faker::Name.name,
          last_viewed_at: Time.zone.now,
          last_reminded_at: nil
          }]
      }
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @catalog_requested_item.requested_documents.last.id, attachable_type: 'Catalog::RequestedDocument' })
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      @catalog_requested_item.item.document_template.restricted = true
      @catalog_requested_item.item.document_template.save(validate: false)
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id,
        attachment_id: helpdesk_attachment.id,
        template_id: @document.id
      }
      Sidekiq::Testing.inline! do
        post :create, format: 'json', params: controller_params(args, false)[:params]
      end
      expect(response.status).to be_eql(204)
      expect(@account.signature_requests.find_by(sign_request_id: sign_request_id)).should_not be_nil
    ensure
      helpdesk_attachment.destroy
      @account.features.esign_usage.destroy
    end

    it 'should not create signature_usage without feature' do
      @account.features.esign_usage.destroy
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      @account.signature_requests.where(requested_item_id: @catalog_requested_item.id).destroy_all
      @account.signature_usage.where(requested_item_id: @catalog_requested_item.id).destroy_all
      sign_request_id = SecureRandom.uuid
      signature_request_response = {
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: sign_request_id,
        account_id: @account.id,
        status: 200,
        signatures: [{
          signature_id: SecureRandom.uuid,
          signer_email_address: Faker::Internet.email,
          status_code: :awaiting_signature,
          signer_name: Faker::Name.name,
          last_viewed_at: Time.zone.now,
          last_reminded_at: nil
          }]
      }
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @catalog_requested_item.requested_documents.last.id, attachable_type: 'Catalog::RequestedDocument' })
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id,
        attachment_id: helpdesk_attachment.id,
        template_id: @document.id
      }
      Sidekiq::Testing.inline! do
        post :create, format: 'json', params: controller_params(args, false)[:params]
      end
      response.should be_successful
      expect(@account.signature_requests.find_by(sign_request_id: sign_request_id)).should_not be_nil
      expect(@account.signature_usage.find_by(sign_request_id: sign_request_id)).to be_nil
    ensure
      helpdesk_attachment.destroy
    end

    it 'should create signature_usage with feature and esign_metering flag' do
      @account.features.esign_usage.create
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      @account.signature_requests.where(requested_item_id: @catalog_requested_item.id).destroy_all
      @account.signature_usage.where(requested_item_id: @catalog_requested_item.id).destroy_all
      sign_request_id = SecureRandom.uuid
      signature_request_response = {
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: sign_request_id,
        account_id: @account.id,
        status: 200,
        signatures: [{
          signature_id: SecureRandom.uuid,
          signer_email_address: Faker::Internet.email,
          status_code: :awaiting_signature,
          signer_name: Faker::Name.name,
          last_viewed_at: Time.zone.now,
          last_reminded_at: nil
          }]
      }
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @catalog_requested_item.requested_documents.last.id, attachable_type: 'Catalog::RequestedDocument' })
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id,
        attachment_id: helpdesk_attachment.id,
        template_id: @document.id
      }
      Sidekiq::Testing.inline! do
        post :create, format: 'json', params: controller_params(args, false)[:params]
      end
      response.should be_successful
      expect(@account.signature_usage.find_by(sign_request_id: sign_request_id)).should_not be_nil
    ensure
      helpdesk_attachment.destroy
      @account.features.esign_usage.destroy
    end

    it 'should create signature usage send central payload' do
      sign_request_id = SecureRandom.uuid
      @account.signature_usage.destroy_all
      @account.signature_usage.create(
        requested_item_id: @catalog_requested_item.id,
        ticket_id: @catalog_requested_item.service_request_id,
        status: :pending,
        workspace_id: @catalog_requested_item.service_request.workspace_id,
        sign_request_id: sign_request_id
      )
      freshpipe_jobs = FreshPipe.jobs.select { |job| job['args'][0]['version'] == 2 }
      payload = freshpipe_jobs.select { |job| job['args'][0]['params']['payload_type'] == "signature_usage_create" }.first['args'][0]['params']
      expect(payload['central_properties']['sign_request_id']).to be_eql(sign_request_id)
    end

    it 'should update signature usage to cancelled state send central payload' do
      sign_request_id = SecureRandom.uuid
      @account.signature_usage.destroy_all
      @account.signature_usage.create(
        requested_item_id: @catalog_requested_item.id,
        ticket_id: @catalog_requested_item.service_request_id,
        status: :pending,
        workspace_id: @catalog_requested_item.service_request.workspace_id,
        sign_request_id: sign_request_id
      )
      @account.signature_usage.find_by(sign_request_id: sign_request_id).cancelled!
      freshpipe_jobs = FreshPipe.jobs.select { |job| job['args'][0]['version'] == 2 }
      payload = freshpipe_jobs.select { |job| job['args'][0]['params']['payload_type'] == "signature_usage_update" }.first['args'][0]['params']
      expect(payload['central_properties']['sign_request_id']).to be_eql(sign_request_id)
    end

    it 'should send a remind to signee' do
      @account.signature_requests.destroy_all
      signature_request = build_signature_request(requested_item_id: @catalog_requested_item.id)
      @catalog_requested_item.requested_documents.last.update!(signature_request_id: signature_request.sign_request_id, status: :signature_awaiting)
      signature_request_response = {
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: signature_request.sign_request_id,
        account_id: @account.id,
        status: 200,
        signatures: [{
          signature_id: signature_request.signature_id,
          last_reminded_at: Time.zone.now
        }]
      }
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
      post :remind, format: 'json', params: controller_params({ requested_item_id: @catalog_requested_item.id, id: signature_request.id })[:params]
      expect(response).to be_successful
      expect(JSON.parse(response.body)['signature_requests']['meta_info']['last_reminded_at']).should_not be_nil
    end

    it 'should fail to send a remind to signee when error from dropbox' do
      @account.signature_requests.destroy_all
      signature_request = build_signature_request(requested_item_id: @catalog_requested_item.id)
      @catalog_requested_item.requested_documents.last.update!(signature_request_id: signature_request.sign_request_id, status: :signature_awaiting)
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({status: 403, body: {error: {error_msg: 'access_denied'}}.as_json}))
      post :remind, format: 'json', params: controller_params({ requested_item_id: @catalog_requested_item.id, id: signature_request.id })[:params]
      expect(response.status).to be_eql(403)
      expect(@account.signature_requests.count).to be_eql(1)
    end

    it 'should fail to send a remind to signee when requested document not in signature awaiting' do
      @account.signature_requests.destroy_all
      signature_request = build_signature_request(requested_item_id: @catalog_requested_item.id)
      @catalog_requested_item.requested_documents.last.update!(signature_request_id: signature_request.sign_request_id, status: :completed)
      post :remind, format: 'json', params: controller_params({ requested_item_id: @catalog_requested_item.id, id: signature_request.id })[:params]
      expect(response.status).to be_eql(400)
      expect(@account.signature_requests.count).to be_eql(1)
    end

    it 'should fail to send a remind to signee when signature request not in awaiting signature' do
      @account.signature_requests.destroy_all
      signature_request = build_signature_request(requested_item_id: @catalog_requested_item.id)
      signature_request.update!(state: :signed)
      @catalog_requested_item.requested_documents.last.update!(signature_request_id: signature_request.sign_request_id, status: :signature_awaiting)
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({status: 403, body: {error: {error_msg: 'access_denied'}}.as_json}))
      post :remind, format: 'json', params: controller_params({ requested_item_id: @catalog_requested_item.id, id: signature_request.id })[:params]
      expect(response.status).to be_eql(400)
      expect(@account.signature_requests.count).to be_eql(1)
    end

    it 'should fail to send a remind to signee when any previous signee is not signed' do
      @account.signature_requests.destroy_all
      sign_req_id = SecureRandom.hex
      signature_request_one = build_signature_request(sign_request_id: sign_req_id, requested_item_id: @catalog_requested_item.id, meta: {'order': 0})
      signature_request_one.update!(state: :awaiting_signature)
      signature_request_two = build_signature_request(sign_request_id: sign_req_id, requested_item_id: @catalog_requested_item.id, meta: {'order': 1})
      @catalog_requested_item.requested_documents.last.update!(signature_request_id: sign_req_id, status: :signature_awaiting)
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({status: 403, body: {error: {error_msg: 'access_denied'}}.as_json}))
      post :remind, format: 'json', params: controller_params({ requested_item_id: @catalog_requested_item.id, id: signature_request_two.id })[:params]
      expect(response.status).to be_eql(400)
      expect(@account.signature_requests.count).to be_eql(2)
    end

    # Validation Cases
    it 'should throw validation error if signee info is not valid' do
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Name.name }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id
      }
      post :create, format: 'json', params: controller_params(args, false)[:params]
      expect(response.status).to be_eql(400)
      validation_body = JSON.parse(response.body)['errors'][0]
      expect(validation_body['message']).to be_eql("It should be in the 'valid email address' format")
      expect(validation_body['field']).to be_eql('signature_meta')
    end

    it 'should throw validation error if requester_note_meta info is not valid' do
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @catalog_requested_item.requested_documents.last.id, attachable_type: 'Catalog::RequestedDocument' })
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence, from_email: Faker::Name.name , cc_emails: [Faker::Name.name], bcc_emails: [Faker::Name.name] },
        requested_item_id: @catalog_requested_item.id,
        attachment_id: helpdesk_attachment.id
      }
      post :create, format: 'json', params: controller_params(args, false)[:params]
      expect(response.status).to be_eql(400)
      validation_body = JSON.parse(response.body)['errors'][0]
      expect(validation_body['message']).to be_eql("It should be in the 'valid email address' format")
      expect(validation_body['field']).to be_eql('requester_note_meta')
    end

    it 'should throw validation error if email_meta not present' do
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      args = {
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id
      }
      post :create, format: 'json', params: controller_params(args, false)[:params]
      expect(response.status).to be_eql(400)
      validation_body = JSON.parse(response.body)['errors'][0]
      expect(validation_body['message']).to be_eql('This field cannot be empty')
      expect(validation_body['field']).to be_eql('email_meta')
    end

    it 'should throw validation error if signature_meta not present' do
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      args = {
        signature_meta: [],
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id
      }
      post :create, format: 'json', params: controller_params(args, false)[:params]
      expect(response.status).to be_eql(400)
      validation_body = JSON.parse(response.body)['errors'][0]
      expect(validation_body['message']).to be_eql('It should not be blank as this is a mandatory field')
      expect(validation_body['field']).to be_eql('signature_meta')
    end

    it 'should throw validation error if esign limit is reached for the account' do
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Name.name }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id
      }
      key = Redis::RedisKeys.multi_key(:e_signature_used_transaction_count, @account.id, :e_signature)
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      BaseRedis.set_key_and_expiry(key, Metering::Constants::TRANSACTION_LIMIT[:e_signature][plan_name], 1.month.seconds)
      post :create, format: 'json', params: controller_params(args, false)[:params]
      expect(response.status).to be_eql(400)
      validation_body = JSON.parse(response.body)['errors'][0]
      expect(validation_body['message']).to be_eql(I18n.t('js_translations.document_template.signature_limit_reached'))
      expect(validation_body['field']).to be_eql('signature_requests')
      BaseRedis.remove_key(key)
      Metering::Helper.metering_method(:e_signature, :e_signature_increment_count)
      Metering::Helper.metering_method(:e_signature, :e_signature_increment_count)
      BaseRedis.remove_key(key)
    end

    it 'should not send orchestration reminder usage - coverage' do
      key = Redis::RedisKeys.multi_key(:used_transaction_count, @account.id, :orchestration)
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      BaseRedis.set_key_and_expiry(key, Metering::Constants::FREE_UNIT[:orchestration][plan_name], 1.month.seconds)
      BaseRedis.remove_key(key)
      Metering::Helper.metering_method(:orchestration, :orchestration_increment_count)
      Metering::Helper.metering_method(:orchestration, :usage_detail)
      BaseRedis.remove_key(key)
    end

    it 'should return 404 when requested_item not found in create action' do
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @catalog_requested_item.requested_documents.last.id, attachable_type: 'Catalog::RequestedDocument' })
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Internet.email }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: 999999999,
        attachment_id: helpdesk_attachment.id
      }
      post :create, format: 'json', params: controller_params(args, false)[:params]
      expect(response.status).to be_eql(404)
    ensure
      helpdesk_attachment.destroy
    end

    it 'should send orchestration reminder usage - coverage' do
      allow_any_instance_of(Handler::MeteringHandler).to receive(:check_trans_threshold).and_return(50)
      key = Redis::RedisKeys.multi_key(:used_transaction_count, @account.id, :orchestration)
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      BaseRedis.set_key_and_expiry(key, Metering::Constants::FREE_UNIT[:orchestration][plan_name], 1.month.seconds)
      BaseRedis.remove_key(key)
      Metering::Helper.metering_method(:orchestration, :orchestration_increment_count)
      Metering::Helper.metering_method(:orchestration, :usage_detail)
      BaseRedis.remove_key(key)
    end

    it 'should send reminder mail for 50 percent esign usage' do
      key = Redis::RedisKeys.multi_key(:e_signature_used_transaction_count, @account.id, :e_signature)
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      BaseRedis.set_key_and_expiry(key, Metering::Constants::TRANSACTION_LIMIT[:e_signature][plan_name], 1.month.seconds)
      BaseRedis.remove_key(key)
      15.times do
        Metering::Helper.metering_method(:e_signature, :e_signature_increment_count)
      end
      data = Metering::Helper.metering_method(:e_signature, :usage_detail)
      account_admin = @account.account_managers
      trans_esign_usage_notifier = nil
      account_admin.where(email: account_admin.map(&:email)).group_by(&:language).each do |locale, agents|
        trans_esign_usage_notifier = UserNotifier.trans_esign_usage_notifier(@account, data[:comsumption_per], 'e_signature', {
          to_emails: agents.map(&:email),
          language: locale
        })
      end
      expect(trans_esign_usage_notifier.subject).to eq(I18n.t('js_translations.document_template.e_signature_transcation_mail.esign_usage_limit_alert_subject'))
      expect(trans_esign_usage_notifier.to).to eq(account_admin.map(&:email))
      expect(trans_esign_usage_notifier.from).to eq([Freshservice::Support.email])
      BaseRedis.remove_key(key)
    end

    it 'should send reminder mail for 100 percent exhausted esign usage' do
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :e_signature_used_transaction_count, 0, 0)
      Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name].times do
        Metering::Helper.metering_method(:e_signature, :e_signature_increment_count)
      end
      data = Metering::Helper.metering_method(:e_signature, :usage_detail)
      account_admin = @account.account_managers
      trans_esign_usage_notifier = nil
      account_admin.where(email: account_admin.map(&:email)).group_by(&:language).each do |locale, agents|
        trans_esign_usage_notifier = UserNotifier.trans_esign_usage_notifier(@account, data[:comsumption_per], 'e_signature', {
          to_emails: agents.map(&:email),
          language: locale
        })
      end
      expect(trans_esign_usage_notifier.subject).to eq(I18n.t('js_translations.document_template.e_signature_transcation_mail.esign_usage_full_limit_exhasted_subject'))
      expect(trans_esign_usage_notifier.to).to eq(account_admin.map(&:email))
      expect(trans_esign_usage_notifier.from).to eq([Freshservice::Support.email])
    end

    it 'should not send reminder mail for below 50 percent esign usage coverage' do
      key = Redis::RedisKeys.multi_key(:e_signature_used_transaction_count, @account.id, :e_signature)
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      BaseRedis.set_key_and_expiry(key, Metering::Constants::TRANSACTION_LIMIT[:e_signature][plan_name], 1.month.seconds)
      BaseRedis.remove_key(key)
      Metering::Helper.metering_method(:e_signature, :e_signature_increment_count)
      BaseRedis.remove_key(key)
    end

    it 'should throw validation error if esign limit is reached for the sandbox account' do
      args = {
        email_meta: { title: Faker::Lorem.sentence, message: Faker::Lorem.sentence, subject: Faker::Lorem.sentence },
        signature_meta:[{ name: Faker::Name.name, email_address: Faker::Name.name }],
        requester_note_meta: { body: Faker::Lorem.sentence },
        requested_item_id: @catalog_requested_item.id
      }
      key = Redis::RedisKeys.multi_key(:e_signature_used_transaction_count, @account.id, :e_signature)
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(true)
      BaseRedis.set_key_and_expiry(key, Metering::Constants::TRANSACTION_LIMIT[:e_signature][:sandbox], 1.month.seconds)
      post :create, format: 'json', params: controller_params(args, false)[:params]
      expect(response.status).to be_eql(400)
      validation_body = JSON.parse(response.body)['errors'][0]
      expect(validation_body['message']).to be_eql(I18n.t('js_translations.document_template.signature_limit_reached'))
      expect(validation_body['field']).to be_eql('signature_requests')
      BaseRedis.remove_key(key)
    end

    # 'Ticket Closed State case'
    it 'should cancel requests when ticket with signature_requests pending' do
      service_request = @catalog_requested_item.service_request
      allow_any_instance_of(Catalog::RequestedItem).to receive(:esign_document?).and_return(true)
      @account.signature_requests.destroy_all
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      @account.signature_requests.create(
        requested_item_id: @catalog_requested_item.id,
        signature_id: signature_id,
        email_id: Faker::Internet.email,
        name: Faker::Name.name,
        sign_request_id: sign_request_id,
        state: 'awaiting_signature'
      )
      @catalog_requested_item.requested_documents.last.update!(status: :signature_awaiting, signature_request_id: sign_request_id)
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({status: 200}))
      Sidekiq::Testing.inline! do
        service_request.status = Ticket::TicketField::TicketStatus::CLOSED
        service_request.safe_send(:clear_esign_requests)
      end
      expect(@account.signature_requests.count).to be_eql(0)
    end

    it 'should create signature_requests' do
      @catalog_requested_item.item_type = Catalog::ItemConstants::ITEM_TYPE[:document]
      @catalog_requested_item.save!
      service_request = @catalog_requested_item.service_request
      @account.signature_requests.destroy_all
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      @account.signature_requests.create(
        requested_item_id: @catalog_requested_item.id,
        signature_id: signature_id,
        email_id: Faker::Internet.email,
        name: Faker::Name.name,
        sign_request_id: sign_request_id
      )
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({status: 200}))
      Sidekiq::Testing.inline! do
        service_request.status = Ticket::TicketField::TicketStatus::CLOSED
        service_request.safe_send(:clear_esign_requests)
      end
      expect(@account.signature_requests.count).to be_eql(1)
    end

    it 'should match signature_id in signature_requests' do
      service_request = @catalog_requested_item.service_request
      @account.signature_requests.destroy_all
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      @account.signature_requests.create(
        requested_item_id: @catalog_requested_item.id,
        signature_id: signature_id,
        email_id: Faker::Internet.email,
        name: Faker::Name.name,
        sign_request_id: sign_request_id
      )
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({status: 200}))
      Sidekiq::Testing.inline! do
        service_request.status = Ticket::TicketField::TicketStatus::CLOSED
        service_request.safe_send(:clear_esign_requests)
      end
      expect(@account.signature_requests.first.signature_id).to be_eql(signature_id)
    end

    it 'should not enqueue cancel request worker when ticket with no esign requests' do
      service_request = @catalog_requested_item.service_request
      @account.signature_requests.destroy_all
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({status: 200}))
      Sidekiq::Testing.inline! do
        service_request.safe_send(:clear_esign_requests)
      end
    end

    it 'should not delete signature request when cancel request is failed' do
      service_request = @catalog_requested_item.service_request
      allow_any_instance_of(Catalog::RequestedItem).to receive(:esign_document?).and_return(true)
      @account.signature_requests.destroy_all
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      @account.signature_requests.create(
        requested_item_id: @catalog_requested_item.id,
        signature_id: signature_id,
        email_id: Faker::Internet.email,
        name: Faker::Name.name,
        sign_request_id: sign_request_id
      )
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({status: 400}))
      Sidekiq::Testing.inline! do
        service_request.safe_send(:clear_esign_requests)
      end
      expect(@account.signature_requests.count).to be_eql(1)
    end

    it 'should log when cancel request is failed' do
      service_request = @catalog_requested_item.service_request
      allow_any_instance_of(Catalog::RequestedItem).to receive(:esign_document?).and_return(true)
      @account.signature_requests.destroy_all
      expect(Rails.logger).to receive(:tagged).with('SIGNATURE-REQUESTER-DESTROYER').at_least(1).times.and_call_original
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      @account.signature_requests.create(
        requested_item_id: @catalog_requested_item.id,
        signature_id: signature_id,
        email_id: Faker::Internet.email,
        name: Faker::Name.name,
        sign_request_id: sign_request_id,
        state: 'awaiting_signature'
      )
      @catalog_requested_item.requested_documents.last.update!(status: :signature_awaiting, signature_request_id: sign_request_id)
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({status: 400, body: ''}))
      expect do
        Sidekiq::Testing.inline! do
          service_request.instance_variable_set('@model_changes', { deleted: [false, true] })
          service_request.safe_send(:clear_esign_requests)
        end
      end.to raise_error(Result::Error)
      expect(@account.signature_requests.count).to be_eql(1)
    end

    it 'should send RTS event with current user when user is logged in' do
      create_chatbot_setting unless @account.chatbot_setting
      requested_document = @catalog_requested_item.requested_documents.last
      current_user = User.current
      # Mock RtsProxy to prevent actual HTTP call but allow RTS::Sender logic to execute
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(double(success?: true, body: {}))
      # Expect Rts::Sender to be instantiated and verify the JWT payload contains current user ID
      expect(Rts::Sender).to receive(:new).and_wrap_original do |method, **args|
        sender = method.call(**args)
        # Access the private method to verify the JWT payload uses current user ID
        jwt_payload = sender.send(:jwt_payload)
        expect(jwt_payload[:userId]).to eq("gen-ai-#{Catalog::RequestedDocument::DOCUMENT_RTS_EVENT_CONTEXT_TYPE}-#{current_user.id}")
        sender
      end
      requested_document.skip_rts_event = false
      requested_document.update!(status: :completed)
    end

    it 'should send RTS event with system user when current user is not set' do
      create_chatbot_setting unless @account.chatbot_setting
      requested_document = @catalog_requested_item.requested_documents.last
      system_user = @account.system_user_from_cache
      # Mock RtsProxy to prevent actual HTTP call
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(double(success?: true, body: {}))
      # Temporarily clear User.current to simulate worker context
      original_user = User.current
      # Expect Rts::Sender to be instantiated and verify the JWT payload falls back to system user
      expect(Rts::Sender).to receive(:new).and_wrap_original do |method, **args|
        # Clear User.current inside the mock to simulate worker context
        User.current = nil
        sender = method.call(**args)
        # Access the private method to verify the JWT payload uses system user ID as fallback
        jwt_payload = sender.send(:jwt_payload)
        expect(jwt_payload[:userId]).to eq("gen-ai-#{Catalog::RequestedDocument::DOCUMENT_RTS_EVENT_CONTEXT_TYPE}-#{system_user.id}")
        sender
      end
      requested_document.skip_rts_event = false
      requested_document.update!(status: :signature_awaiting)
    ensure
      # Restore User.current
      User.current = original_user if original_user
    end
  end

  private

  def create_field_mappings
    create_ticket_field_mapping(@account.id, { workspace_id: @primary_ws.display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
    Workspace.current.clear_ticket_fields_from_cache
  end
end
