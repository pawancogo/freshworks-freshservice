# frozen_string_literal: true
require 'spec_helper'
require_relative '../../spec_helper'
require Rails.root.join('spec/support/itil/approval_helper.rb')
require Rails.root.join("spec/support/business_rule_helper.rb")
require(Rails.root.join('components/multi_lingual/spec/helpers/multi_lingual/translations_helper.rb'))
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

module Ticket
  RSpec.describe RequestedItemsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::RequestedItemsTestHelper)
    include(::BusinessRuleHelper)
    include(::Cmdb::CmdbTestHelper)
    include(::Cmdb::ProductHelper)
    include(::Itil::ApprovalHelper)
    include ::WorkspaceHelper
    include ::Catalog::ItemHelper
    include RolesHelper
    include UsersHelper
    include WorkspacesHelper
    include AttachmentHelper
    include DocumentGenerator::Ticket::CommonMethods
    include MultiLingual::TranslationsHelper
    include NoteHelper
    include DocumentGeneratorHelper
    setup :activate_authlogic

    # CI S3 GET for the template can 404; avoid OpenURI entirely for this flow (URI.parse stubs
    # must not match Paperclip S3 URLs—they share the same .../original/tables.docx path).
    before do
      @doc_fixture_path = 'spec/fixtures/files/tables.docx'
      fixture_abs = Rails.root.join(@doc_fixture_path).expand_path.to_s
      allow_any_instance_of(DocumentGenerator::ResolvePlaceholders).to receive(:prepare_input_docx_file) do |_instance, tempfile|
        tempfile.binmode
        tempfile.write(File.binread(fixture_abs))
        tempfile.flush
      end
    end

    context 'ESM Document Template Case' do
      before_all do
        @doc_fixture_path = 'spec/fixtures/files/tables.docx'
        @account = Account.fetch_by_id(@account.id).make_current
        # workspace creation
        @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @primary_ws = Workspace.primary_workspace
        @primary_ws.make_current
        return if @account.organisation
        organisation = Organisation.create!(
          name: 'Test Organisation',
          org_uid: SecureRandom.uuid
        )
        @account.update!(organisation: organisation)
        # field mapping creation
        create_ticket_field_mapping(@account.id, { workspace_id: @primary_ws.display_id })
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
        Workspace.current.clear_ticket_fields_from_cache
        # service request and catalog item creation
        build_request_item
      end

      before(:each) do
        allow(CloudAdapter::Cdn).to receive(:cdn_enabled?).and_return(false)
        allow_any_instance_of(Ticket::RequestedItemsController).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      end

      def mock_enable_document_preview_privileges
        allow_any_instance_of(User).to receive(:privilege?).with(:edit_ticket_properties, nil, options: { workspace_id: @primary_ws.display_id }).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:reply_ticket, nil, options: { workspace_id: @primary_ws.display_id }).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:generate_view_docs,  @service_request, options: { workspace_id: @primary_ws.display_id }).and_return(true)
      end

      def read_document_xml(zip_file)
        entry = zip_file.find { |e| e.name == 'word/document.xml' }
        return nil unless entry
        entry.get_input_stream.read.force_encoding('UTF-8')
      end

      context '#template_properties' do

        before do
          allow_any_instance_of(Ticket::RequestedItemsController).to receive(:allowed_to_access?).and_return(true)
          primary_workspace = Workspace.primary_workspace
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets edit_ticket_properties reply_ticket generate_view_docs generate_view_restricted_docs])
          ws_info = {
            workspace_info: [
              { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
            ]
          }
          agent = add_test_esm_agent(@account, ws_info)
          log_in(agent)
          agent.make_current
          allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
          item = @catalog_requested_item.item
          configs = {
            auto_gen_document: false,
            subject: 'Request for {{requested_for}} : {{item.name}}',
            doc_field_mapping: {
              '{{current.date}}' => 'Today',
              '{{bank.address}}' => 'test',
              '{{employee.name}}' => "<div onclick='hack()'>Click me</div>",
              '{{employee.salary}}' => "This is a 'quote' and a \"double quote\"",
              '{{purpose}}' => 'Tom & Jerry',
              '{{hr.signature}}' => '5 > 3 && 2 < 4',
              '{{employee.signature}}' => 'hello'
            },
            signature_list: []
          }
          item.configs = item.configs.merge(configs)
          item.save!
          item.reload
        end
        it 'should return template properties successfully' do
          allow(controller).to receive(:document_template_properties).and_return({ doc_template_props: { '{{current.date}}' => 'Today' }, esign_props: [] })
          @catalog_requested_item.item.document_template.restricted = true
          @catalog_requested_item.item.document_template.save(validate: false)
          @catalog_requested_item.restricted_document?
          get :template_properties, params: controller_params(ticket_id: @catalog_requested_item.service_request.display_id, id: @catalog_requested_item.id)[:params]
          expect(response.status).to eq(200)
        end

        it 'should include pdf_attachment_url when pdf_attachment exists' do
          doc_template = @catalog_requested_item.item.document_template
          doc_fixture_path = 'spec/fixtures/files/tables.docx'
          attachment = create_attachment('itil_attachments', doc_fixture_path)
          doc_template.pdf_attachment = attachment
          doc_template.save!
          doc_template.reload
          allow(controller).to receive(:document_template_properties).and_return({ doc_template_props: { '{{current.date}}' => 'Today' }, esign_props: [] })
          get :template_properties, params: controller_params(ticket_id: @catalog_requested_item.service_request.display_id, id: @catalog_requested_item.id, view_mode: 'true')[:params]
          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['document_properties']['pdf_attachment_url'].present?).to eq(true)
        end

        it 'should include pdf_attachment_url when pdf_attachment exists' do
          doc_template = @catalog_requested_item.item.document_template
          doc_fixture_path = 'spec/fixtures/files/tables.docx'
          attachment = create_attachment('itil_attachments', doc_fixture_path)
          doc_template.pdf_attachment = attachment
          doc_template.placeholders = ['{{current.date}}', '{{bank.address}}', '{{employee.name}}', '{{employee.salary}}', '{{purpose}}', '{{hr.signature}}', '{{employee.signature}}']
          doc_template.save!
          doc_template.reload
          placeholder_mappings = {
            '{{current.date}}' => ['Today', true],
            '{{bank.address}}' => ['test', true],
            '{{employee.name}}' => ['test', true],
            '{{employee.salary}}' => ['100', true],
            '{{purpose}}' => ['Tom & Jerry', true],
            '{{hr.signature}}' => ['', true],
            '{{employee.signature}}' => ['hello', true]
          }
          @catalog_requested_item.item.doc_template = placeholder_mappings
          @catalog_requested_item.item.save!
          @catalog_requested_item.item.reload
          allow(controller).to receive(:document_template_properties).and_return({ doc_template_props: placeholder_mappings.transform_values { |placeholder| placeholder[0] }, esign_props: [] })
          get :template_properties, params: controller_params(ticket_id: @catalog_requested_item.service_request.display_id, id: @catalog_requested_item.id, view_mode: 'true')[:params]
          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['document_properties']['pdf_attachment_url'].present?).to eq(true)
        end

        context 'when template_key is field_name' do
          before do
            doc_template = @catalog_requested_item.item.document_template
            doc_template.build_form(name: 'Test Form', account_id: @account.id)

            # Create form fields
            doc_template.form.fields = [
              { name: 'cf_customer_name', label: 'Customer Name', type: 1, required: true, column_type_blob: true, default: false },
              { name: 'cf_amount', label: 'Amount', type: 13, required: false, column_type_blob: true, default: false },
              { name: 'cf_date', label: 'Date', type: 7, required: false, column_type_blob: true, default: false }
            ]
            doc_template.form.save! # Save the form after assigning fields
            doc_template.save!
            doc_template.reload
            # Set template_field_mappings
            @catalog_requested_item.item.configs = {
              'template_field_mappings' => {
                'cf_customer_name' => { 'value' => 'John Doe', 'type' => 'text' },
                'cf_amount' => { 'value' => '100.5', 'type' => 'decimal' }
              }
            }
            @catalog_requested_item.item.save!
          end

          it 'returns template_properties in field_name format with type and value' do
            get :template_properties, params: controller_params(
              ticket_id: @catalog_requested_item.service_request.display_id,
              id: @catalog_requested_item.id,
              template_key: 'field_name'
            )[:params]

            expect(response.status).to eq(200)
            response_body = JSON.parse(response.body)
            template_props = response_body['template_properties']

            expect(template_props['cf_customer_name']).to eq({ 'type' => 'text', 'value' => 'John Doe' })
            expect(template_props['cf_amount']).to eq({ 'type' => 'decimal', 'value' => '100.5' })
          end

          it 'handles missing form field gracefully' do

            @catalog_requested_item.item.configs = {
              'template_field_mappings' => {
                'cf_nonexistent' => { 'value' => 'Some Value', 'type' => 'text' }
              }
            }
            @catalog_requested_item.item.save!

            get :template_properties, params: controller_params(
              ticket_id: @catalog_requested_item.service_request.display_id,
              id: @catalog_requested_item.id,
              template_key: 'field_name'
            )[:params]

            expect(response.status).to eq(200)
            response_body = JSON.parse(response.body)
            template_props = response_body['template_properties']
            # Should not include fields that don't exist in form
            expect(template_props).not_to have_key('cf_nonexistent')
          end

          it 'handles different field types correctly' do
            doc_template = @catalog_requested_item.item.document_template
            doc_template.build_form(name: 'Test Form', account_id: @account.id)
            doc_template.form.fields = [
              { name: 'cf_checkbox', label: 'Checkbox', type: 5, required: false, column_type_blob: true, default: false},
              { name: 'cf_dropdown', label: 'Dropdown', type: 2, required: false, column_type_blob: true, default: false }
            ]

            doc_template.form.save! # Save the form after assigning fields
            doc_template.save!
            doc_template.reload

            @catalog_requested_item.item.configs = {
              'template_field_mappings' => {
                'cf_checkbox' => { 'value' => true, 'type' => 'checkbox' },
                'cf_dropdown' => { 'value' => 'choice1', 'type' => 'dropdpwn' }
              }
            }
            @catalog_requested_item.item.save!

            get :template_properties, params: controller_params(
              ticket_id: @catalog_requested_item.service_request.display_id,
              id: @catalog_requested_item.id,
              template_key: 'field_name'
            )[:params]

            expect(response.status).to eq(200)
            response_body = JSON.parse(response.body)
            template_props = response_body['template_properties']
            expect(template_props['cf_checkbox']['type']).to eq('checkbox')
            expect(template_props['cf_dropdown']['type']).to eq('dropdown')
          end
        end
      end

      context 'resolve and resolve_placeholders with esm_html_placeholder' do

        it 'should automatically send signature_request to esign provider' do
          allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
          doc_template_configs = {
            signature_info: [build_signer(order: 0)]
          }
          configs = {
            auto_gen_document: true,
            subject: 'Request for {{requested_for}} : {{item.name}}',
            doc_field_mapping: {
              '{{current.date}}' => '{{current_date}}',
              '{{bank_address}}' => 'Bank Name'
            },
            signature_list: [
              { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
            ]
          }
          build_request_item(configs)
          @document.esign_app_id = DocTemplate::Constants::NATIVE_APP_ID
          @document.configs = doc_template_configs
          @document.save!
          @document.reload
          sign_request_id = SecureRandom.uuid
          signature_request_response = {
            requested_item_id: @catalog_requested_item.id,
            sign_request_id: sign_request_id,
            account_id: @account.id,
            status: 200,
            signatures: configs[:signature_list].collect do |sign|
              {
                signature_id: SecureRandom.uuid,
                signer_email_address: sign[:signeeEmail],
                status_code: :awaiting_signature,
                signer_name: sign[:signeeName],
                last_viewed_at: Time.zone.now,
                last_reminded_at: nil
              }
            end
          }
          item = @catalog_requested_item.item
          item.configs = item.configs.merge(configs)
          item.save!
          item.reload
          allow_any_instance_of(Account).to receive(:esm_test_esign_expiry_callback?).and_return(true)
          allow_any_instance_of(Workspace).to receive(:bcc_email).and_return(Faker::Internet.email)
          allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
          allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
          allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
          args = { requested_item_id: @catalog_requested_item.id }
          esign_worker = DocumentGenerator::Ticket::ESignatureAutoGenerationWorker
          Sidekiq::Testing.inline! { esign_worker.perform_async(args) }
          expect(Account.current.signature_requests.find_by(sign_request_id: sign_request_id)).should_not be_nil
        end

        it 'should not send signature_request to esign provider' do
          allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
          doc_template_configs = {
            signature_info: [build_signer(order: 0)]
          }
          configs = {
            auto_gen_document: true,
            subject: 'Request for {{requested_for}} : {{item.name}}',
            doc_field_mapping: {
              '{{current.date}}' => '{{current_date}}',
              '{{bank_address}}' => 'Bank Name'
            },
            signature_list: [
              { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: 'test' }
            ]
          }
          build_request_item(configs)
          @document.esign_app_id = DocTemplate::Constants::NATIVE_APP_ID
          @document.configs = doc_template_configs
          @document.save!
          @document.reload
          sign_request_id = SecureRandom.uuid
          signature_request_response = {
            requested_item_id: @catalog_requested_item.id,
            sign_request_id: sign_request_id,
            account_id: @account.id,
            status: 200,
            signatures: configs[:signature_list].collect do |sign|
              {
                signature_id: SecureRandom.uuid,
                signer_email_address: sign[:signeeEmail],
                status_code: :awaiting_signature,
                signer_name: sign[:signeeName],
                last_viewed_at: Time.zone.now,
                last_reminded_at: nil
              }
            end
          }
          item = @catalog_requested_item.item
          item.configs = item.configs.merge(configs)
          item.save!
          item.reload
          allow_any_instance_of(Account).to receive(:esm_test_esign_expiry_callback?).and_return(true)
          allow_any_instance_of(Workspace).to receive(:bcc_email).and_return(Faker::Internet.email)
          allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
          allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
          allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
          args = { requested_item_id: @catalog_requested_item.id }
          esign_worker = DocumentGenerator::Ticket::ESignatureAutoGenerationWorker
          Sidekiq::Testing.inline! { esign_worker.perform_async(args) }
          expect(Account.current.signature_requests.find_by(sign_request_id: sign_request_id)).to be_nil
        end
      end

      context 'active_requested_document' do
        it 'return null for no active requested document' do
          mock_enable_document_preview_privileges
          params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
          get :active_requested_document, params: params
          expect(response.status).to eq(200)
          expect(JSON.parse(response.body)).to be_eql(nil)
        end

        it 'returns active requested document' do
          document = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: 1, user_id: User.first.id, active: true)
          document.save
          mock_enable_document_preview_privileges
          params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
          get :active_requested_document, params: params
          expect(response.status).to eq(200)
          expect(JSON.parse(response.body)).to be_eql(
            {'cancelled_at' => nil, 'cancelled_by' => {}, 'expired_at' => nil, 'id' => document.id, 'status' => 'default', 'esign_app_id' => nil, 'requested_item_id' => @catalog_requested_item.id, 'error_code' => nil, 'meta' => {}}
          )
        end

        it 'returns active requested document with esign status' do
          document = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: 1, user_id: User.first.id, active: true)
          document.save
          mock_enable_document_preview_privileges
          params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
          allow(BaseRedis).to receive(:get_key).with(anything).and_call_original
          allow(BaseRedis).to receive(:get_key).with(ESignature::Utils.esign_code(@catalog_requested_item)).and_return({status: 'pending'}.to_json)
          get :active_requested_document, params: params
          expect(response.status).to eq(200)
          expect(JSON.parse(response.body)).to be_eql({'cancelled_at' => nil, 'cancelled_by' => {}, 'expired_at' => nil, 'id' => document.id, 'status' => 'default', 'meta' => {'status' => 'pending'}, 'esign_app_id' => nil, 'requested_item_id' => @catalog_requested_item.id, 'error_code' => nil })
        end
      end

      context '#document_fulfillment_settings' do
        before_all do
          @workspace = Account.current.workspaces.find_by(primary: true)
          build_doc_template(name: 'Test Document', workspace_id: @workspace.display_id, attachment: true)
        end

        it 'should return document fulfillment settings' do
          params = controller_params(ticket_id: @service_request.display_id)[:params]
          get :document_fulfillment_settings, params: params
          resp = {'service_items' => [{'document_fulfillment_settings' => {'esign_document' => false, 'resolved_esign_app_id' => DocTemplate::Constants::NATIVE_APP_ID, 'restricted_document' => false}, 'id' => @catalog_requested_item.item.id}]}
          expect((JSON.parse(response.body))).to eq(resp)
        end

        it 'should return nil for document fulfillment settings' do
          service_request = create_new_service_request({workspace_id: @primary_ws.display_id})
          params = controller_params(ticket_id: service_request.display_id)[:params]
          get :document_fulfillment_settings, params: params
          resp = {'service_items' => []}
          expect((JSON.parse(response.body))).to eq(resp)
        end

        it 'should return nil for document fulfillment settings' do
          allow_any_instance_of(Catalog::Item).to receive(:document_template).and_return(nil)
          params = controller_params(ticket_id: @service_request.display_id)[:params]
          get :document_fulfillment_settings, params: params
          resp = {'service_items' => [{'document_fulfillment_settings' => nil, 'id' => @catalog_requested_item.item.id}]}
          expect((JSON.parse(response.body))).to eq(resp)
        end
      end

      context 'BULK Active Requested document' do
        before_all do
          build_doc_template(name: 'Test Document', workspace_id: @primary_ws.display_id, attachment: true)
          build_requested_document(template_id: @document.id, user_id: User.first.id, requested_item_id: @catalog_requested_item.id, active: true, status: :signature_awaiting)
        end

        let(:response_keys) { %w(id status cancelled_at expired_at esign_app_id cancelled_by esign_provider_name requested_item) }

        it 'returns active requested document' do
          mock_enable_document_preview_privileges
          params = controller_params(ticket_id: @service_request.display_id)[:params]
          get :active_requested_documents, params: params
          expect(response.status).to eq(200)
          expect(parsed_response['requested_documents'].first.keys).to be_eql(response_keys)
        end

        it 'returns active requested document with esign status' do
          mock_enable_document_preview_privileges
          params = controller_params(ticket_id: @service_request.display_id)[:params]
          get :active_requested_documents, params: params
          expect(response.status).to eq(200)
          expect(parsed_response['requested_documents'].first.keys).to be_eql(response_keys)
        end

        it 'return null for no active requested document' do
          Catalog::RequestedDocument.where(requested_item_id: @catalog_requested_item.id).destroy_all
          mock_enable_document_preview_privileges
          params = controller_params(ticket_id: @service_request.display_id)[:params]
          get :active_requested_documents, params: params
          expect(response.status).to eq(200)
          expect(parsed_response['requested_documents']).to be_eql([])
        end
      end

      it 'should render document_preview' do
        mock_enable_document_preview_privileges
        resolved_properties = {
          '{{current.date}}': Time.zone.today,
          '{{bank.address}}': Faker::Lorem.paragraph,
          '{{employee.name}}': Faker::Lorem.characters(number: 10),
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
        get :document_preview, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        expect(response.status).to eq(200)
      end

      it 'should render document_preview' do
        mock_enable_document_preview_privileges
        resolved_properties = {
          '{{current.date}}': Time.zone.today,
          '{{bank.address}}': Faker::Lorem.paragraph,
          '{{employee.name}}': Faker::Lorem.characters(number: 10),
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
        get :document_preview, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        expect(response.status).to eq(200)
      end

      it 'should render pending status fetch_draft_document' do
        mock_enable_document_preview_privileges
        resolved_properties = {
          '{{current.date}}': Time.zone.today,
          '{{bank.address}}': Faker::Lorem.paragraph,
          '{{employee.name}}': Faker::Lorem.characters(number: 10),
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
        get :fetch_draft_document, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        expect(JSON.parse(response.body)).to be_eql({'status' => 'pending'})
      end

      it 'should render pending status fetch_draft_document' do
        resolved_properties = {
          '{{current.date}}': Time.zone.today,
          '{{bank.address}}': Faker::Lorem.paragraph,
          '{{employee.name}}': Faker::Lorem.characters(number: 10),
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
        get :fetch_draft_document, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        expect(JSON.parse(response.body)).to be_eql({'status' => 'pending'})
      end

      context '#fetch_draft_document error handling' do
        before do
          mock_enable_document_preview_privileges
          @preview_code = SecureRandom.hex(16)
          @doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id, preview_code: @preview_code)[:params]
        end

        it 'should return unprocessable_entity when status is FAILED and error_code is another_generation_in_progress' do
          error_response = {
            status: ::DocumentGenerator::Constants::FAILED,
            error_code: 'another_generation_in_progress',
          }
          BaseRedis.set_key_and_expiry(@preview_code, error_response.to_json)

          get :fetch_draft_document, params: @doc_preview_params

          expect(response.status).to eq(422)
          expect(BaseRedis.get_key(@preview_code)).to be_nil
        end

        it 'should return unprocessable_entity when status is FAILED and error_code is previous_signature_cancellation_failed' do
          error_response = {
            status: ::DocumentGenerator::Constants::FAILED,
            error_code: 'previous_signature_cancellation_failed',
          }
          BaseRedis.set_key_and_expiry(@preview_code, error_response.to_json)

          get :fetch_draft_document, params: @doc_preview_params

          expect(response.status).to eq(422)
          expect(BaseRedis.get_key(@preview_code)).to be_nil
        end

        it 'should return ok when status is FAILED but error_code is not another_generation_in_progress' do
          error_response = {
            status: ::DocumentGenerator::Constants::FAILED,
            error_code: 'generic_error',
          }
          BaseRedis.set_key_and_expiry(@preview_code, error_response.to_json)

          get :fetch_draft_document, params: @doc_preview_params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['status']).to eq(::DocumentGenerator::Constants::FAILED)
          expect(response_body['error_code']).to eq('generic_error')
          expect(BaseRedis.get_key(@preview_code)).to be_nil
        end

        it 'should return ok when status is FAILED but error_code is missing' do
          error_response = {
            status: ::DocumentGenerator::Constants::FAILED,
          }
          BaseRedis.set_key_and_expiry(@preview_code, error_response.to_json)

          get :fetch_draft_document, params: @doc_preview_params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['status']).to eq(::DocumentGenerator::Constants::FAILED)
          expect(BaseRedis.get_key(@preview_code)).to be_nil
        end

        it 'should return ok when status is PENDING even if error_code is another_generation_in_progress' do
          error_response = {
            status: ::DocumentGenerator::Constants::PENDING,
            error_code: 'another_generation_in_progress',
          }
          BaseRedis.set_key_and_expiry(@preview_code, error_response.to_json)

          get :fetch_draft_document, params: @doc_preview_params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['status']).to eq(::DocumentGenerator::Constants::PENDING)
          expect(BaseRedis.get_key(@preview_code)).to be_nil
        end

        it 'should return ok when status is COMPLETED even if error_code is another_generation_in_progress' do
          error_response = {
            status: ::DocumentGenerator::Constants::COMPLETED,
            error_code: 'another_generation_in_progress',
          }
          BaseRedis.set_key_and_expiry(@preview_code, error_response.to_json)

          get :fetch_draft_document, params: @doc_preview_params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['status']).to eq(::DocumentGenerator::Constants::COMPLETED)
          expect(BaseRedis.get_key(@preview_code)).to be_nil
        end

        it 'should return ok when status is FAILED and error_code is another_generation_in_progress but with different case' do
          error_response = {
            status: ::DocumentGenerator::Constants::FAILED,
            error_code: 'ANOTHER_GENERATION_IN_PROGRESS',
          }
          BaseRedis.set_key_and_expiry(@preview_code, error_response.to_json)

          get :fetch_draft_document, params: @doc_preview_params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['status']).to eq(::DocumentGenerator::Constants::FAILED)
          expect(response_body['error_code']).to eq('ANOTHER_GENERATION_IN_PROGRESS')
          expect(BaseRedis.get_key(@preview_code)).to be_nil
        end

        it 'should return ok when preview_data contains successful response' do
          success_response = {
            status: ::DocumentGenerator::Constants::COMPLETED,
            attachment_url: 'attachment-url',
            preview_code: @preview_code
          }
          BaseRedis.set_key_and_expiry(@preview_code, success_response.to_json)

          get :fetch_draft_document, params: @doc_preview_params

          expect(response.status).to eq(200)
          response_body = JSON.parse(response.body)
          expect(response_body['status']).to eq(::DocumentGenerator::Constants::COMPLETED)
          expect(response_body['attachment_url']).to eq('attachment-url')
          expect(BaseRedis.get_key(@preview_code)).to be_nil
        end

        it 'should remove preview_code from Redis after fetching' do
          error_response = {
            status: ::DocumentGenerator::Constants::FAILED,
            error_code: 'another_generation_in_progress',
          }
          BaseRedis.set_key_and_expiry(@preview_code, error_response.to_json)
          expect(BaseRedis.get_key(@preview_code)).to be_present

          get :fetch_draft_document, params: @doc_preview_params

          expect(BaseRedis.get_key(@preview_code)).to be_nil
        end
      end

      it 'should render pending status fetch_update_preview' do
        allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
        mock_enable_document_preview_privileges
        resolved_properties = {
          '{{current.date}}': Time.zone.today,
          '{{bank.address}}': Faker::Lorem.paragraph,
          '{{employee.name}}': Faker::Lorem.characters(number: 10),
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
        get :fetch_update_preview, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        expect(JSON.parse(response.body)).to be_eql({'status' => 'pending'})
      end

      it 'should not render document_preview without reply ticket access' do
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_alerts])
        primary_ws = Workspace.primary_workspace
        ws_info = {
          workspace_info: [
            { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        allow(controller).to receive(:api_current_user).and_return(agent)
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
        get :document_preview, params: doc_preview_params
        expect(response.status).to eq(403)
      end

      it 'should sanitize xss document_preview' do
        mock_enable_document_preview_privileges
        resolved_properties = {
          '{{current.date}}': '<script>alert(1)<script>',
          '{{bank.address}}': 'sss<wwww<img src=x onerror=“alert(‘XSS’)“xx@xx.com',
          '{{employee.name}}': '<<img onerror=alert(49609) src>',
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
        get :document_preview, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        expect(response.status).to eq(200)
      end

      it 'should not render and not resolve_placeholders' do
        allow_any_instance_of(Helpdesk::Attachment).to receive(:save!).and_return(false)
        docu_gen = DocumentGenerator::ResolvePlaceholders.new({ attachment_id: @attachment.id, resolved_properties: {}, generator_type: 'docx'})
        expect { docu_gen.resolve_placeholders(@catalog_requested_item) }.to raise_error(NoMethodError)
      end

      it 'should generate document' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets edit_ticket_properties reply_ticket generate_view_docs generate_view_restricted_docs])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        agent.make_current
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
        build_request_item
        Catalog::RequestedDocument.new({template_id: @document.id, user_id: User.first.id, note_id: nil, active: true, requested_item_id: @catalog_requested_item.id}).save(validate: false)
        Helpdesk::Attachment.new({attachable_id: Catalog::RequestedDocument.last.id, attachable_type: 'Catalog::RequestedDocument', account_id: Account.current.id}).save(validate: false)
        allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new('Testing New', 200))
        controller.instance_variable_set(:@file_content, 'Testing New')
        allow_any_instance_of(DocumentGenerator::GeneratePdf).to receive(:file_content).and_return('Testing New')
        helpdesk_attachment = create_attachment('attachments', @doc_fixture_path)
        get :generate_document, params: controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id, attachment_id: helpdesk_attachment.id, parent_entity_id: @catalog_requested_item.id, generator_type: 'pdf')[:params]
        expect(response.status).to eq(200)
      end

      it 'should delete note and attachment mapping' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets edit_ticket_properties reply_ticket generate_view_docs generate_view_restricted_docs])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        agent.make_current
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
        build_request_item
        note = create_note({ ticket_id: @service_request.id, source: 7, user_id: @agent.id })
        requested_document = Catalog::RequestedDocument.new({template_id: @document.id, user_id: User.first.id, note_id: note.id, active: true, requested_item_id: @catalog_requested_item.id})
        requested_document.save(validate: false)
        attachment = Helpdesk::Attachment.new({attachable_id: note.id, attachable_type: 'Helpdesk::Note', account_id: Account.current.id})
        attachment.save!
        delete :destroy, params: controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
        expect(attachment.reload.attachment_mapping).to be_nil
        expect(attachment.reload.attachable.deleted?).to eq(true)
      end

      it 'should return false when document_template is nil' do
        build_request_item
        @document.update(restricted: true)
        note = create_note({ ticket_id: @service_request.id, source: 7, user_id: @agent.id })
        requested_document = Catalog::RequestedDocument.new({template_id: @document.id, user_id: User.first.id, note_id: note.id, active: true, requested_item_id: @catalog_requested_item.id})
        requested_document.save(validate: false)
        attachment = Helpdesk::Attachment.new({attachable_id: note.id, attachable_type: 'Helpdesk::Note', account_id: Account.current.id})
        attachment.save!
        @document.destroy
        expect(attachment.requested_document_restricted?).to be false
      end

      it 'should not create a draft document when parent_entity_id is nil' do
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
        allow_any_instance_of(DocumentGenerator::Base).to receive(:read_file_as_data_url).and_return({})
        preview_code = Faker::Number.number(digits: 5)
        args = { parent_entity_id: nil, preview_code: preview_code, generator_type: 'docx' }
        doc_generator = ::DocumentGenerator::Base.new(args)
        doc_generator.safe_send(:create_draft_attachment)
      end

      it 'should not create a draft document when parent_entity_id is invalid' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets reply_ticket edit_ticket_properties generate_view_docs generate_view_restricted_docs])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        agent.make_current
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
        allow_any_instance_of(DocumentGenerator::Base).to receive(:read_file_as_data_url).and_return({})
        allow(Catalog::RequestedItem).to receive(:find).and_return(nil)
        preview_code = Faker::Number.number(digits: 5)
        args = { parent_entity_id: 9999, preview_code: preview_code, generator_type: 'docx' }
        doc_generator = ::DocumentGenerator::Base.new(args)
        doc_generator.safe_send(:create_draft_attachment)
      end

      it 'should not create a draft document when requested_item is nil' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets reply_ticket edit_ticket_properties generate_view_docs generate_view_restricted_docs])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        agent.make_current
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
        allow_any_instance_of(DocumentGenerator::Base).to receive(:read_file_as_data_url).and_return({})
        allow(Catalog::RequestedItem).to receive(:find).and_return(nil)
        helpdesk_attachment = create_attachment('attachments', @doc_fixture_path)
        args = { parent_entity_id: nil, requester_name: 'test', attachment_id: helpdesk_attachment.id, generator_type: 'pdf' }
        doc_generator = ::DocumentGenerator::GeneratePdf.new(args)
        expect { doc_generator.generate_pdf }.to raise_error(NoMethodError)
      end

      it 'should not generate document when parent_entity_id is nil' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets reply_ticket edit_ticket_properties generate_view_docs generate_view_restricted_docs])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        agent.make_current
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
        allow_any_instance_of(DocumentGenerator::Base).to receive(:read_file_as_data_url).and_return({})
        allow(Catalog::RequestedItem).to receive(:find).and_return(nil)
        helpdesk_attachment = create_attachment('attachments', @doc_fixture_path)
        args = { parent_entity_id: -1, requester_name: 'test', attachment_id: helpdesk_attachment.id, generator_type: 'pdf' }
        doc_generator = ::DocumentGenerator::GeneratePdf.new(args)
        expect { doc_generator.generate_pdf }.to raise_error(NoMethodError)
      end

      it 'should generate document' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets reply_ticket edit_ticket_properties generate_view_docs generate_view_restricted_docs])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        agent.make_current
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
        allow_any_instance_of(DocumentGenerator::Base).to receive(:read_file_as_data_url).and_return({})
        allow(Catalog::RequestedItem).to receive(:find).and_return(nil)
        helpdesk_attachment = create_attachment('attachments', @doc_fixture_path)
        args = { parent_entity_id: @catalog_requested_item.id, requester_name: 'test', attachment_id: helpdesk_attachment.id, generator_type: 'pdf' }
        doc_generator = ::DocumentGenerator::GeneratePdf.new(args)
        expect { doc_generator.generate_pdf }.to raise_error(NoMethodError)
      end

      context 'Aspose Cloud File Converter' do

        it 'calls convert_docx_to_pdf and sets @json_response, covering dummy attachment creation and file conversion' do
          primary_workspace = Workspace.primary_workspace
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets reply_ticket edit_ticket_properties generate_view_docs generate_view_restricted_docs])
          ws_info = {
            workspace_info: [
              { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
            ]
          }
          agent = add_test_esm_agent(@account, ws_info)
          log_in(agent)
          agent.make_current
          allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::AMS_USER_ACCOUNT_ENABLED).and_return('enabled')
          allow(BaseRedis).to receive(:get_key).with(ESignature::Utils.esign_code(@catalog_requested_item)).and_return({status: 'pending'}.to_json)
          allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
          allow_any_instance_of(DocumentGenerator::Base).to receive(:read_file_as_data_url).and_return({})
          allow(Catalog::RequestedItem).to receive(:find).and_call_original
          helpdesk_attachment = create_attachment('attachments', @doc_fixture_path)
          requested_document = build_requested_document(template_id: @document.id, user_id: User.first.id, requested_item_id: @catalog_requested_item.id, active: true, status: :signature_awaiting)
          helpdesk_attachment.attachable = requested_document
          helpdesk_attachment.save!
          args = { parent_entity: @catalog_requested_item, requester_name: 'test', attachment_id: helpdesk_attachment.id, generator_type: 'pdf' }
          doc_generator = ::DocumentGenerator::GeneratePdf.new(args)
          allow(CloudAdapter::Storage).to receive(:url_for).and_return('http://dummy-s3-url')
          allow(FileConverter::Service).to receive(:new).and_return(
            double(call: { success: true, data: { file_size: 12345 } })
          )
          allow(Helpdesk::AttachmentBlueprint).to receive(:render_as_json).and_call_original

          doc_generator.generate_pdf
          expect(doc_generator.preview_response).to be_present
          expect(doc_generator.preview_response['attachment_url']).to include('http://dummy-s3-url')
          expect(doc_generator.draft_attachment).not_to be_nil
          expect(doc_generator.draft_attachment.content_file_name).to include('pdf')
        end

        it 'should destroy dummy_attachment if DOCX to PDF conversion fails' do
          primary_workspace = Workspace.primary_workspace
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets reply_ticket edit_ticket_properties generate_view_docs generate_view_restricted_docs])
          ws_info = {
            workspace_info: [
              { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
            ]
          }
          agent = add_test_esm_agent(@account, ws_info)
          log_in(agent)
          agent.make_current
          allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::AMS_USER_ACCOUNT_ENABLED).and_return('enabled')
          allow(BaseRedis).to receive(:get_key).with(ESignature::Utils.esign_code(@catalog_requested_item)).and_return({status: 'pending'}.to_json)
          allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
          allow_any_instance_of(DocumentGenerator::Base).to receive(:read_file_as_data_url).and_return({})
          allow(Catalog::RequestedItem).to receive(:find).and_call_original
          helpdesk_attachment = create_attachment('attachments', @doc_fixture_path)
          requested_document = build_requested_document(template_id: @document.id, user_id: User.first.id, requested_item_id: @catalog_requested_item.id, active: true, status: :signature_awaiting)
          helpdesk_attachment.attachable = requested_document
          helpdesk_attachment.save!
          args = { requester_name: 'test', attachment_id: helpdesk_attachment.id, generator_type: 'pdf' }
          doc_generator = ::DocumentGenerator::GeneratePdf.new(args)
          allow(CloudAdapter::Storage).to receive(:url_for).and_return('http://dummy-s3-url')
          allow(FileConverter::Service).to receive(:new).and_return(
            double(call: { success: false, data: { file_size: 12345 } })
          )
          allow(Helpdesk::AttachmentBlueprint).to receive(:render_as_json).and_call_original

          expect { doc_generator.generate_pdf }.to raise_error(StandardError)
          expect(doc_generator.draft_attachment).to be_nil
        end
      end

      it 'should able to view document preview' do
        @account.clear_restricted_workspace_ids_from_cache
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets reply_ticket edit_ticket_properties generate_view_docs generate_view_restricted_docs])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_agent(@account, ws_info)
        log_in(agent)
        agent.make_current
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
        mock_enable_document_preview_privileges
        resolved_properties = {
          '{{current.date}}': '<script>alert(1)<script>',
          '{{bank.address}}': 'sss<wwww<img src=x onerror=“alert(‘XSS’)“xx@xx.com',
          '{{employee.name}}': '<<img onerror=alert(49609) src>',
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
        get :document_preview, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        expect(response.status).to eq(200)
      end

      it 'should able to view document preview' do
        @account.clear_restricted_workspace_ids_from_cache
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets reply_ticket edit_ticket_properties])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_agent(@account, ws_info)
        log_in(agent)
        agent.make_current
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
        resolved_properties = {
          '{{current.date}}': '<script>alert(1)<script>',
          '{{bank.address}}': 'sss<wwww<img src=x onerror=“alert(‘XSS’)“xx@xx.com',
          '{{employee.name}}': '<<img onerror=alert(49609) src>',
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
        get :document_preview, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        expect(response.status).to eq(403)
      end

      it 'should able to view document preview' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets reply_ticket edit_ticket_properties generate_view_docs generate_view_restricted_docs])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_agent(@account, ws_info)
        log_in(agent)
        agent.make_current
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
        @catalog_requested_item.item.document_template.restricted = true
        @catalog_requested_item.item.document_template.save(validate: false)
        @catalog_requested_item.restricted_document?
        resolved_properties = {
          '{{current.date}}': '<script>alert(1)<script>',
          '{{bank.address}}': 'sss<wwww<img src=x onerror=“alert(‘XSS’)“xx@xx.com',
          '{{employee.name}}': '<<img onerror=alert(49609) src>',
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
        get :document_preview, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        expect(response.status).to eq(200)
      end

      it 'should not able to view document preview when no privilege is provided' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets reply_ticket edit_ticket_properties])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_agent(@account, ws_info)
        log_in(agent)
        agent.make_current
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
        @catalog_requested_item.restricted_document?
        resolved_properties = {
          '{{current.date}}': '<script>alert(1)<script>',
          '{{bank.address}}': 'sss<wwww<img src=x onerror=“alert(‘XSS’)“xx@xx.com',
          '{{employee.name}}': '<<img onerror=alert(49609) src>',
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
        get :document_preview, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        expect(response.status).to eq(403)
      end

      it 'should able to view document preview when privilege is provided' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets reply_ticket edit_ticket_properties generate_view_docs generate_view_restricted_docs])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_agent(@account, ws_info)
        log_in(agent)
        agent.make_current
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
        @catalog_requested_item.restricted_document?
        resolved_properties = {
          '{{current.date}}': '<script>alert(1)<script>',
          '{{bank.address}}': 'sss<wwww<img src=x onerror=“alert(‘XSS’)“xx@xx.com',
          '{{employee.name}}': '<<img onerror=alert(49609) src>',
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id)[:params]
        get :document_preview, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        expect(response.status).to eq(200)
      end

      it 'should throw 403 when no privilege is provided with hr_data_management_enabled' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets edit_ticket_properties reply_ticket])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        agent.make_current
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
        build_request_item
        Catalog::RequestedDocument.new({template_id: @document.id, user_id: User.first.id, note_id: nil, active: true, requested_item_id: @catalog_requested_item.id}).save(validate: false)
        Helpdesk::Attachment.new({attachable_id: Catalog::RequestedDocument.last.id, attachable_type: 'Catalog::RequestedDocument', account_id: Account.current.id}).save(validate: false)
        allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new('Testing New', 200))
        controller.instance_variable_set(:@file_content, 'Testing New')
        allow_any_instance_of(DocumentGenerator::GeneratePdf).to receive(:file_content).and_return('Testing New')
        helpdesk_attachment = create_attachment('attachments', @doc_fixture_path)
        get :generate_document, params: controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id, attachment_id: helpdesk_attachment.id, parent_entity_id: @catalog_requested_item.id, generator_type: 'pdf')[:params]
        expect(response.status).to eq(403)
      end

      it 'should generate document when privilege is provided with hr_data_management_enabled' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets edit_ticket_properties reply_ticket generate_view_docs generate_view_restricted_docs])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        agent.make_current
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
        build_request_item
        Catalog::RequestedDocument.new({template_id: @document.id, user_id: User.first.id, note_id: nil, active: true, requested_item_id: @catalog_requested_item.id}).save(validate: false)
        Helpdesk::Attachment.new({attachable_id: Catalog::RequestedDocument.last.id, attachable_type: 'Catalog::RequestedDocument', account_id: Account.current.id}).save(validate: false)
        allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new('Testing New', 200))
        controller.instance_variable_set(:@file_content, 'Testing New')
        allow_any_instance_of(DocumentGenerator::GeneratePdf).to receive(:file_content).and_return('Testing New')
        helpdesk_attachment = create_attachment('attachments', @doc_fixture_path)
        get :generate_document, params: controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id, attachment_id: helpdesk_attachment.id, parent_entity_id: @catalog_requested_item.id, generator_type: 'pdf')[:params]
        expect(response.status).to eq(200)
      end

      it 'should not check blue/green dependency for document_preview ' do
        allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
        mock_enable_document_preview_privileges
        resolved_properties = {
          '{{current.date}}': '<script>alert(1)<script>',
          '{{bank.address}}': 'sss<wwww<img src=x onerror=“alert(‘XSS’)“xx@xx.com',
          '{{employee.name}}': '<<img onerror=alert(49609) src>',
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        helpdesk_attachment = create_attachment('itil_attachments', @doc_fixture_path)
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id, attachment_id: helpdesk_attachment.id)[:params]
        post :document_preview, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        preview_code = JSON.parse(response.body)['preview_code']
        expect(preview_code).to be_present
        args = { attachment_id: helpdesk_attachment.id, requested_item_id: @catalog_requested_item.id, resolved_properties: resolved_properties, preview_code: preview_code, generator_type: 'docx' }
        allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new('Testing New', 200))
        Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Catalog::UpdatePreview, args) }
        expect(BaseRedis.get_key(preview_code)).to be_present
        expect(response.status).to eq(200)
      end

      it 'should not check blue/green dependency for document_preview ' do
        allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
        mock_enable_document_preview_privileges
        resolved_properties = {
          '{{current.date}}': '<script>alert(1)<script>',
          '{{bank.address}}': 'sss<wwww<img src=x onerror=“alert(‘XSS’)“xx@xx.com',
          '{{employee.name}}': '<<img onerror=alert(49609) src>',
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        helpdesk_attachment = create_attachment('itil_attachments', @doc_fixture_path)
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id, attachment_id: helpdesk_attachment.id)[:params]
        post :document_preview, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        preview_code = JSON.parse(response.body)['preview_code']
        expect(preview_code).to be_present
        args = { attachment_id: helpdesk_attachment.id, requested_item_id: @catalog_requested_item.id, resolved_properties: resolved_properties, preview_code: preview_code, generator_type: 'docx', user_id: User.first.id }
        allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new('Testing New', 200))
        Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Catalog::UpdatePreview, args) }
        expect(BaseRedis.get_key(preview_code)).to be_present
        expect(response.status).to eq(200)
      end

      it 'should not check blue/green dependency for document_preview ' do
        allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
        mock_enable_document_preview_privileges
        resolved_properties = {
          '{{current.date}}': '<script>alert(1)<script>',
          '{{bank.address}}': 'sss<wwww<img src=x onerror=“alert(‘XSS’)“xx@xx.com',
          '{{employee.name}}': '<<img onerror=alert(49609) src>',
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        helpdesk_attachment = create_attachment('itil_attachments', @doc_fixture_path)
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id, attachment_id: helpdesk_attachment.id)[:params]
        post :document_preview, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        preview_code = JSON.parse(response.body)['preview_code']
        expect(preview_code).to be_present
        args = { attachment_id: helpdesk_attachment.id, requested_item_id: @catalog_requested_item.id, resolved_properties: resolved_properties, preview_code: preview_code, generator_type: 'docx', user_id: -1 }
        allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new('Testing New', 200))
        Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Catalog::UpdatePreview, args) }
        expect(BaseRedis.get_key(preview_code)).to be_present
        expect(response.status).to eq(200)
      end

      it 'should not check blue/green dependency for document_preview ' do
        allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
        resolved_properties = {
          '{{current.date}}': '<script>alert(1)<script>',
          '{{bank.address}}': 'sss<wwww<img src=x onerror=“alert(‘XSS’)“xx@xx.com',
          '{{employee.name}}': '<<img onerror=alert(49609) src>',
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        helpdesk_attachment = create_attachment('itil_attachments', @doc_fixture_path)
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id, attachment_id: helpdesk_attachment.id)[:params]
        post :document_preview, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        preview_code = JSON.parse(response.body)['preview_code']
        expect(preview_code).to be_present
        args = { attachment_id: helpdesk_attachment.id, requested_item_id: @catalog_requested_item.id, resolved_properties: resolved_properties, preview_code: preview_code, generator_type: 'docx', user_id: User.current.id }
        allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new('Testing New', 200))
        Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Catalog::UpdatePreview, args) }
        expect(BaseRedis.get_key(preview_code)).to be_present
        expect(response.status).to eq(200)
      end

      it 'should not check blue/green dependency for document_preview ' do
        allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
        resolved_properties = {
          '{{current.date}}': '<script>alert(1)<script>',
          '{{bank.address}}': 'sss<wwww<img src=x onerror=“alert(‘XSS’)“xx@xx.com',
          '{{employee.name}}': '<<img onerror=alert(49609) src>',
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        helpdesk_attachment = create_attachment('itil_attachments', @doc_fixture_path)
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id, attachment_id: helpdesk_attachment.id)[:params]
        post :document_preview, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        preview_code = JSON.parse(response.body)['preview_code']
        expect(preview_code).to be_present
        args = { attachment_id: helpdesk_attachment.id, requested_item_id: @catalog_requested_item.id, resolved_properties: resolved_properties, preview_code: preview_code, generator_type: 'docx', user_id: nil }
        allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new('Testing New', 200))
        Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Catalog::UpdatePreview, args) }
        expect(BaseRedis.get_key(preview_code)).to be_present
        expect(response.status).to eq(200)
      end

      it 'should check blue/green dependency for document_preview' do
        allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
        mock_enable_document_preview_privileges
        resolved_properties = {
          '{{current.date}}': '<script>alert(1)<script>',
          '{{bank.address}}': 'sss<wwww<img src=x onerror=“alert(‘XSS’)“xx@xx.com',
          '{{employee.name}}': '<<img onerror=alert(49609) src>',
          '{{employee.salary}}': Faker::Number.number(digits: 5).to_s,
          '{{purpose}}': Faker::Lorem.characters(number: 10),
          '{{hr.signature}}': Faker::Lorem.characters(number: 5),
          '{{employee.signature}}': Faker::Lorem.paragraph
        }
        helpdesk_attachment = create_attachment('itil_attachments', @doc_fixture_path)
        doc_preview_params = controller_params(ticket_id: @service_request.display_id, id: @catalog_requested_item.id, attachment_id: helpdesk_attachment.id)[:params]
        post :document_preview, params: doc_preview_params.merge({resolved_properties: resolved_properties})
        preview_code = JSON.parse(response.body)['preview_code']
        args = { attachment_id: helpdesk_attachment.id, requested_item_id: @catalog_requested_item.id, resolved_properties: resolved_properties, generator_type: 'docx' }
        allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new('Testing New', 200))
        Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Catalog::UpdatePreview, args) }
        expect(BaseRedis.get_key(preview_code)).to be_blank
        expect(response.status).to eq(200)
      end

      it 'should check blue/green dependency for document_preview' do
        allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
        prop_value = { 'test1' => { key1: 'value1' }, 'test2' => { 'key1' => 'value1' }, '123' => 'value3' }
        document_resolve_placeholder(@catalog_requested_item, prop_value)
      end

      it 'should generate document with no content' do
        helpdesk_attachment = create_attachment('attachments', @doc_fixture_path)
        preview_code = Faker::Number.number(digits: 5)
        args = { attachment_id: helpdesk_attachment.id, preview_code: preview_code, generator_type: 'pdf' }
        allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new(nil, 400))
        expect do
          Sidekiq::Testing.inline! { Catalog::DocumentGenerator.perform_async(args) }
        end.to raise_error(NoMethodError, /undefined method 'generated_file_name' for nil/)
        result = JSON.parse(BaseRedis.get_key(preview_code))
        expect(result['status']).to eq(DocumentGenerator::Constants::FAILED)
      ensure
        helpdesk_attachment&.destroy
      end

      it 'should generate document with no content' do
        helpdesk_attachment = create_attachment('attachments', @doc_fixture_path)
        preview_code = Faker::Number.number(digits: 5)
        args = { attachment_id: helpdesk_attachment.id, preview_code: preview_code, generator_type: 'pdf' }
        allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new(nil, 400))
        expect do
          Sidekiq::Testing.inline! { Catalog::DocumentGenerator.perform_async(args) }
        end.to raise_error(NoMethodError, /undefined method 'generated_file_name' for nil/)
        result = JSON.parse(BaseRedis.get_key(preview_code))
        expect(result['status']).to eq(DocumentGenerator::Constants::FAILED)
      ensure
        helpdesk_attachment&.destroy
      end

      it 'should respond with service_request type - document template ' do
        allow_any_instance_of(Ticket::RequestedItemsController).to(receive(:ember_source?).and_return(true))
        get :index, params: controller_params(ticket_id: @service_request.display_id)[:params]
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['requested_items'].size).to be_eql(1)
        expect(JSON.parse(response.body)['requested_items'][0]['fulfilled']).to be_falsey
      end

      it 'should respond with service_request type when requested via mobile api' do
        allow_any_instance_of(Ticket::RequestedItemsController).to(receive(:is_native_mobile?).and_return(true))
        get :index, params: controller_params(ticket_id: @service_request.display_id)[:params]
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['requested_items'].size).to be_eql(1)
        expect(JSON.parse(response.body)['requested_items'][0]['stage']).should_not be_nil
      end

      it 'should respond with archived service_request type - document template' do
        allow_any_instance_of(Ticket::RequestedItemsController).to(receive(:ember_source?).and_return(true))
        allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
        allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
        allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
        build_request_item(Ticket::TicketField::TicketStatus::CLOSED)
        @service_request.due_by = Time.now.in_time_zone(current_account.time_zone)
        @service_request.save!
        Archive::TicketWorker.new.perform(@service_request.id)
        get :index, params: controller_params(ticket_id: @service_request.display_id)[:params]
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['requested_items'].size).to be_eql(1)
        expect(JSON.parse(response.body)['requested_items'][0]['fulfilled']).to be_falsey
      end

      it 'should respond with archived service_request type - document template with sharer access' do
        allow_any_instance_of(Ticket::RequestedItemsController).to(receive(:ember_source?).and_return(true))
        allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
        allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
        allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
        build_request_item(Ticket::TicketField::TicketStatus::CLOSED)
        @service_request.due_by = Time.now.in_time_zone(current_account.time_zone)
        @service_request.save!
        Archive::TicketWorker.new.perform(@service_request.id)
        get :index, params: controller_params(ticket_id: @service_request.display_id)[:params]
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['requested_items'].size).to be_eql(1)
        expect(JSON.parse(response.body)['requested_items'][0]['fulfilled']).to be_falsey
      end

      private

      def create_new_service_request(options = {})
        service_request = FactoryBot.build(:ticket)
        service_request.ticket_type = 'Service Request'
        service_request.requester_id = options[:requester_id] || User.first.id
        service_request.display_id = nil
        service_request.status = options[:status] if options[:status]
        service_request.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
        service_request.save!
        service_request
      end

      def build_request_item(status = Ticket::TicketField::TicketStatus::OPEN)
        service_category = create_service_category(workspace_id: @primary_ws.display_id)
        @service_request = create_new_service_request({workspace_id: @primary_ws.display_id , status: status})
        @attachment = create_attachment('itil_attachments', @doc_fixture_path)
        @document = create_doc_template(@primary_ws, @attachment)
        catalog_item = create_service_item(service_category.id, {workspace_id: @primary_ws.display_id, template_id: @document.id, configs: {"attachment_mandatory":false}})
        @catalog_requested_item = create_catalog_requested_item(@service_request.id, catalog_item.id, 0, Catalog::ItemConstants::ITEM_TYPE[:document])
      end

      def create_attachment(attachment_type, fixture_path)
        file = fixture_file_upload(fixture_path, 'text/plain', :binary)
        attachment = @account.safe_send(attachment_type).build({content: file})
        attachment.content_file_size = Faker::Number.number(digits: 3)
        attachment.skip_virus_detection = true
        attachment.save
        attachment
      end

      def create_doc_template(workspace, attachment = nil)
        doc_template = workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
        doc_template.attachment = attachment if attachment.present?
        doc_template.save
        doc_template
      end

      class FileObj
        def initialize(url)
          @url = url
        end
        def open
          @url
        end
      end

      class MockLambdaResponse
        attr_reader :status_code
        def initialize(file_content, status_code)
          @file_bytes = file_content
          @status_code = status_code
        end
        def payload
          Payload.new(@file_bytes)
        end
        class Payload
          def initialize(file_content)
            @file_bytes = file_content
          end
          def string
            { fileBytes: @file_bytes }.to_json
          end
        end
      end
    end

    before do
      setup
      @account.ticket_fields.all_custom_fields.destroy_all
      @category = create_service_category
      @item = create_service_item(@category.id)
      @ticket_id = create_service_request(item_id: @item.id)
      @ticket = get_ticket(@ticket_id)
      @req_item = @ticket.requested_catalog_items.first
      common_setup
    end
    def common_setup
      stub_public_api
    end
    def wrap_cname(params = {})
      { :requested_item => params }
    end

    def build_attachment
      attachment = @account.attachments.build(content: ActionDispatch::Http::UploadedFile.new(filename: +'image.gif', tempfile: File.new(Rails.root.join('spec/fixtures/files/image.gif'))), attachable_type: 'UserDraft')
      attachment.save
      attachment
    end

    context 'business rules show cases' do
      it 'should return hidden fields for requested item' do
        Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
        stub_private_api
        agent_user = (@account.agents.first&.user) || add_test_agent(@account).user
        agent_user.make_current
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent_user)

        if @req_item.item.custom_fields.blank?
          cf_item = create_service_item_with_custom_fields(@category.id, { label_value: [:text] })
          @req_item.update!(item_id: cf_item.id)
        end
        field_name = @req_item.item.custom_fields.first.name
        business_rule = FactoryBot.build_stubbed(:business_rule, item_id: @req_item.item.id,
                                                 rule_data: { action_data: { 'action' => [{ name: [field_name], property: 'hide' }] }, condition_data: { all: nil }} )
        allow(Workspace).to receive(:ws_execution_rules_order).and_return([business_rule])
        get(:show, controller_params(ticket_id: @ticket_id, id: @req_item.id, view: 'more_info'))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['requested_item']['item']['custom_fields'][0]['name']).to eq(response['business_rules']['hidden_req_item_fields'][@req_item.id.to_s][0])
      end

      it 'should return non editable fields for requested item' do
        Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
        stub_private_api
        agent_user = (@account.agents.first&.user) || add_test_agent(@account).user
        agent_user.make_current
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent_user)
        business_rule = FactoryBot.build_stubbed(:business_rule, item_id: @req_item.item.id,
                                                 rule_data: { action_data: { 'action' => [{ name: ['attachment_ids'], property: 'disable' }] }, condition_data: { all: nil }} )
        allow(Workspace).to receive(:ws_execution_rules_order).and_return([business_rule])
        get(:show, controller_params(ticket_id: @ticket_id, id: @req_item.id, view: 'more_info'))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['business_rules']['non_editable_item_fields'][@req_item.id.to_s][0]).to eq('attachment_ids')
      end
    end

    it("index public") do
      get(:index, controller_params(:ticket_id => (@ticket_id)))
    end
    it("index with multiple requested items public") do
      get(:index, controller_params(:ticket_id => (@ticket_id), :parent => true))
      pattern = [bad_request_error_pattern("parent", "Unexpected/invalid field in request", :code => "invalid_field")]
      assert_response(400)
      match_json(pattern)
    end
    it("index private default") do
      stub_private_api
      get(:index, controller_params(:ticket_id => (@ticket_id)))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response.size).to(eq(1))
      requested_item = response[0]
      expect(requested_item["item"]["is_parent"]).to(be_nil)
      expect(requested_item["item"]["deleted"]).to(eq(false))
    end

    it('index ember source') do
      plan_name = @account.plan_name.to_s.camelcase.to_sym
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      stub_private_api
      allow_any_instance_of(Ticket::RequestedItemsController).to(receive(:ember_source?).and_return(true))
      meta_pattern = { hardware_ci_type_id: Cmdb::CiType.hardware.id, consumable_ci_type_id: Cmdb::CiType.consumable.id, e_signature_limit_reached: false }
      get(:index, controller_params(:ticket_id => (@ticket_id)))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["requested_items"].size).to(eq(1))
      expect(response['meta']).to(eq(meta_pattern.as_json))
    end

    context 'when account is in MSP mode', account_mode: :msp do
      before do
        # allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(false)
        allow_any_instance_of(Ticket::RequestedItemsController).to(receive(:ember_source?).and_return(true))
        stub_private_api
        plan_name = @account.plan_name.to_s.camelcase.to_sym
        Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      end

      let(:category) { create_service_category(nil, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, account_id: Account.current.id) }
      let(:item) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }
      let(:ticket_id) { create_service_request(item_id: item.id) }

      it('index ember source when CMDB feature is not included') do
        get(:index, controller_params(ticket_id: (ticket_id)))
        expect(response).to have_http_status(:ok)
        response = parse_response(@response.body)
        expect(response['requested_items'].size).to(eq(1))
        expect(response['meta']).to(eq({}))
      end
    end

    it("index ember source with accept locale") do
      stub_private_api
      allow_any_instance_of(Ticket::RequestedItemsController).to(receive(:ember_source?).and_return(true))
      allow_any_instance_of(Ticket::RequestedItemsController).to(receive(:verify_ticket_permission).and_return(true))
      request.headers["Accept-Language"] = "fr"
      get(:index, controller_params(:ticket_id => (@ticket_id)))
      expect(I18n.locale).to(eq(:en))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["requested_items"].size).to(eq(1))
    end

    it 'should send fulfilled qty for hardware requested item' do
      stub_private_api
      allow_any_instance_of(Ticket::RequestedItemsController).to(receive(:ember_source?).and_return(true))
      hardware_ci_type = Cmdb::CiType.hardware
      hardware_service_item = create_service_item(@category.id, {item_type: Catalog::ItemConstants::ITEM_TYPE[:permanent], ci_type_id: hardware_ci_type.id})
      ticket = create_sr_ticket
      requested_quantity = 5
      requested_item = create_catalog_requested_item(ticket.id, hardware_service_item.id, 1, quantity: requested_quantity)
      ci = []
      (0..1).each do |i|
        ci << create_config_item(name: "test_fulfill_#{i}_#{Time.zone.now.to_i}", ci_type_id: hardware_ci_type.id)
        requested_item.fulfilled_items.create({item_id: ci[i].id, requestable_type: 'Helpdesk::Ticket', requestable_id: ticket.id})
      end

      get :index, controller_params(ticket_id: ticket.display_id)

      assert_response(200)
      response = parse_response(@response.body)
      expect(response['requested_items'].size).to(eq(1))
      expect(response['requested_items'][0]['fulfilled_quantity']).to be_eql(ci.size)
    end

    it 'should send fulfilled qty for consumable requested item' do
      stub_private_api
      allow_any_instance_of(Ticket::RequestedItemsController).to(receive(:ember_source?).and_return(true))
      consumable_ci_type = Cmdb::CiType.consumable
      consumable_service_item = create_service_item(@category.id, {item_type: Catalog::ItemConstants::ITEM_TYPE[:permanent], ci_type_id: consumable_ci_type.id})
      ticket = create_sr_ticket
      requested_quantity = 5
      fulfilled_qty = 0
      requested_item = create_catalog_requested_item(ticket.id, consumable_service_item.id, 1, quantity: requested_quantity)
      (0..1).each do |i|
        ci = create_config_item(name: "test_fulfill_#{i}_#{Time.zone.now.to_i}", ci_type_id: consumable_ci_type.id, level_field_attributes: ({ "quantity_#{consumable_ci_type.id}" => 10 }))
        requested_item.fulfilled_items.create({item_id: ci.id, requestable_type: 'Helpdesk::Ticket', requestable_id: ticket.id, Cmdb::Request.quantity_field => 1})
        fulfilled_qty += 1
      end

      get :index, controller_params(ticket_id: ticket.display_id)

      assert_response(200)
      response = parse_response(@response.body)
      expect(response['requested_items'].size).to(eq(1))
      expect(response['requested_items'][0]['fulfilled_quantity']).to be_eql(fulfilled_qty)
    end

    it 'should set fulfilled qty to zero for consumable requested item if consumable asset is fulfilled from 2 requested item' do
      stub_private_api
      allow_any_instance_of(Ticket::RequestedItemsController).to(receive(:ember_source?).and_return(true))
      consumable_ci_type = Cmdb::CiType.consumable
      consumable_service_item = create_service_item(@category.id, {item_type: Catalog::ItemConstants::ITEM_TYPE[:permanent], ci_type_id: consumable_ci_type.id})
      ticket = create_sr_ticket
      requested_quantity = 5
      create_catalog_requested_item(ticket.id, consumable_service_item.id, 1, quantity: requested_quantity)
      create_catalog_requested_item(ticket.id, consumable_service_item.id, 1, quantity: requested_quantity)
      ci = create_config_item(name: "test_fulfill_#{Time.zone.now.to_i}", ci_type_id: consumable_ci_type.id, level_field_attributes: ({ "quantity_#{consumable_ci_type.id}" => 10 }))
      ticket.cmdb_requests.create(item_id: ci.id, Cmdb::Request.quantity_field => 10)

      get :index, controller_params(ticket_id: ticket.display_id)

      assert_response(200)
      response = parse_response(@response.body)
      expect(response['requested_items'].size).to(eq(2))
      response['requested_items'].each do |requested_item|
        expect(requested_item['fulfilled_quantity']).to be_eql(0)
      end
    end

    it("invalid more info of requested item") do
      stub_private_api
      get(:show, controller_params(:ticket_id => (@ticket_id), :id => "X", :view => "more_info"))
      assert_response(404)
      get(:show, controller_params(:ticket_id => (@ticket_id), :id => 0, :view => "more_info"))
      assert_response(404)
    end
    it("more info of requested item") do
      stub_private_api
      sr = get_ticket(@ticket_id)
      requested_item = sr.requested_catalog_items.first
      catalog_item = requested_item.item
      get(:show, controller_params(:ticket_id => (@ticket_id), :id => requested_item.id, :view => "more_info"))
    end
    it('more info of requested item, checking for service_request reload if not called from show') do
      stub_private_api
      allow_any_instance_of(Ticket::RequestedItemsController).to(receive(:show?).and_return(false))
      sr = get_ticket(@ticket_id)
      requested_item = sr.requested_catalog_items.first
      get(:show, controller_params(ticket_id: (@ticket_id), id: requested_item.id, view: 'more_info'))
    end
    it("more info of requested item with custom field check") do
      stub_private_api
      sr = get_ticket(@ticket_id)
      requested_item = sr.requested_catalog_items.first
      item = requested_item.item
      get(:show, controller_params(:ticket_id => (@ticket_id), :id => requested_item.id, :view => "more_info"))
    end

    context 'ITAM lookup fields handling' do
      it 'raise error when there is no catalog item (show)' do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        stub_private_api
        category = create_service_category
        item = create_service_item_with_lookup_fields(category.id) # non-ITAM lookup fields
        sr_display_id, requested_item = build_sr_with_item(item)
        requested_item.update(item_id: nil)
        expect { get(:show, controller_params(ticket_id: sr_display_id, id: requested_item.id, view: 'more_info')) }.to raise_error(NoMethodError)
      end

      it 'will return 200 even when ITAM lookup fields are not there (show)' do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        stub_private_api
        category = create_service_category
        item = create_service_item_with_lookup_fields(category.id) # non-ITAM lookup fields
        sr_display_id, requested_item = build_sr_with_item(item)
        get(:show, controller_params(ticket_id: (sr_display_id), id: requested_item.id, view: 'more_info'))
        expect(response.status).to eq(200)
      end

      it 'preloads CI hash for single ITAM lookup field value (show)' do
        stub_private_api
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        sample_id1 = Faker::Number.number(digits: 1)
        sample_id2 = Faker::Number.number(digits: 1)
        url = "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}"
        stub_request(:get, url).with(query: hash_including({ 'page' => '1', 'per_page' => '1000' })).to_return(status: 200, body: { 'assets': [{ 'asset_id': sample_id1, 'name': 'A' }, { 'asset_id': sample_id2, 'name': 'B' }]}.to_json, headers: { 'Content-Type' => 'application/json' })
        category = create_service_category
        item = create_service_item_with_both_assets_and_itam_assets_lookup_fields(category.id)
        sr_display_id, requested_item = build_sr_with_item(item)

        item.lookup_fields.each do |lf|
          lf_val = requested_item.build_lookup_field_value
          lf_val.module_id = LookupFields::Constants::LOOKUP_FIELD_SUPPORTED_MODULES[:service_catalog]
          lf_val.send("#{lf.column_name}=", sample_id1) if lf.field_options['data_source'] == LookupFields::Constants::ITAM_DATA_SOURCES_BY_TOKEN[:itam_assets].to_s
          requested_item.save!
        end

        get(:show, controller_params(ticket_id: (sr_display_id), id: requested_item.id, view: 'more_info'))
        expect(response.status).to eq(200)
      end

      it 'preloads CI hash for multi ITAM multilookup field values (show)' do
        stub_private_api
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        sample_id1 = Faker::Number.number(digits: 1)
        sample_id2 = Faker::Number.number(digits: 1)
        url = "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}"
        stub_request(:get, url).with(query: hash_including({ 'page' => '1', 'per_page' => '1000' })).to_return(status: 200, body: { 'assets': [{ 'asset_id': sample_id1, 'name': 'A' }, { 'asset_id': sample_id2, 'name': 'B' }]}.to_json, headers: { 'Content-Type' => 'application/json' })
        category = create_service_category
        item = create_service_item_with_itam_assets_multilookup_fields(category.id)
        sr_display_id, requested_item = build_sr_with_item(item)

        multi_field = item.multi_lookup_fields.first
        requested_item.build_multi_select_value(multi_dropdown_data: { multi_field.column_name => [sample_id1, sample_id2] })
        requested_item.save!

        get(:show, controller_params(ticket_id: (sr_display_id), id: requested_item.id, view: 'more_info'))
        expect(response.status).to eq(200)
      end
    end

    it 'returns custom attachment fields with urls for the requested item' do
      stub_private_api
      # Build a requested item that actually has an attachment custom field
      item_with_attach_cf = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
      field = item_with_attach_cf.flat_fields.find(&:attachment_field?)
      sr = create_new_service_request(workspace_id: Workspace.primary_workspace.display_id)
      requested_item = create_catalog_requested_item(sr.id, item_with_attach_cf.id, 1)

      # Attach two itil attachments to requested item as field attachments with correct parent_type
      att_one = build_fixture_attachment('/image33kb.jpg', :attachments)
      att_one.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)
      att_two = build_fixture_attachment('/image33kb.jpg', :attachments)
      att_two.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)

      get(:custom_attachment_fields, controller_params(ticket_id: sr.display_id, id: requested_item.id))
      expect(response.status).to eq(200)
      body = JSON.parse(response.body)
      expect(body['custom_attachment_fields']).to be_an(Array)
      expect(body['custom_attachment_fields'].length).to eq(2)
    end

    it 'returns empty array when no field attachments present' do
      stub_private_api
      # Build a requested item with attachment field but no field attachments
      item_with_attach_cf = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
      sr = create_new_service_request(workspace_id: Workspace.primary_workspace.display_id)
      requested_item = create_catalog_requested_item(sr.id, item_with_attach_cf.id, 1)

      get(:custom_attachment_fields, controller_params(ticket_id: sr.display_id, id: requested_item.id))
      expect(response.status).to eq(200)
      body = JSON.parse(response.body)
      expect(body['custom_attachment_fields']).to eq([])
    end

    it('show more info of requested item without content custom field') do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_custom_dropdown_field_and_content_field(@category.id)
      sr_display_id = create_service_request(item_id: new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      get(:show, controller_params(ticket_id: (sr_display_id), id: requested_item.id, view: 'more_info'))
      assert_response(200)
      rsp = JSON.parse(@response.body).deep_symbolize_keys
      item = rsp[:requested_item][:item]
      expect(item[:custom_fields].select { |field| field[:field_type] if field[:field_type] == 'custom_static_rich_text' }.size).to(eq(0))
      stub_public_api
    end
    it("show requested item") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_multiselect_dropdown_field(@category.id)
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      get(:show, controller_params(:ticket_id => sr_display_id, :id => requested_item.id))
      assert_response(200)
    end
    it("show requested item with number custom field") do
      begin
        (stub_private_api
        @category = create_service_category
        new_service_item = create_service_item_with_custom_number_field(@category.id, :label => :number)
        sr_display_id = create_service_request(:item_id => new_service_item.id)
        sr = get_ticket(sr_display_id)
        requested_item = sr.requested_catalog_items.last
        put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, :custom_fields => ({ :number => "12345" })))
        get(:show, controller_params(:ticket_id => sr_display_id, :id => requested_item.id))
        assert_response(200)
        actual_response = JSON.parse(@response.body).deep_symbolize_keys
        expect("12345").to(eq(actual_response[:requested_item][:custom_fields][:number])))
        stub_public_api
      end
    end
    it("show requested item with accept locale") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_multiselect_dropdown_field(@category.id)
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      request.headers["Accept-Language"] = "fr"
      get(:show, controller_params(:ticket_id => sr_display_id, :id => requested_item.id))
      expect(:fr).to(eq(I18n.locale))
      assert_response(200)
    end
    it('should not show approver hidden fields of requested item when approver_visible_fields flag is passed') do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_custom_number_field(@category.id, label: :test_number, displayed_to_approver: false)
      sr_display_id = create_service_request(item_id: new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      get(:show, controller_params(ticket_id: sr_display_id, id: requested_item.id, approver_visible_fields: true))
      assert_response(200)
      actual_response = JSON.parse(@response.body).deep_symbolize_keys
      expect(actual_response[:requested_item][:custom_fields].size).to(eq(0))
    end
    it('should show approver hidden fields of requested item when approver_visible_fields flag is not passed') do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_custom_number_field(@category.id, label: :test_number, displayed_to_approver: false)
      sr_display_id = create_service_request(item_id: new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      get(:show, controller_params(ticket_id: sr_display_id, id: requested_item.id))
      assert_response(200)
      actual_response = JSON.parse(@response.body).deep_symbolize_keys
      expect(actual_response[:requested_item][:custom_fields].size).to(eq(1))
    end
    it("update stage of requested item invalid") do
      stub_private_api
      sr = get_ticket(@ticket_id)
      requested_item = sr.requested_catalog_items.first
      params = {}
      patch(:update_stage, construct_params({ :ticket_id => (@ticket_id), :id => 0 }, params))
      assert_response(404)
      params = { :stage => Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested], :name => "Test" }
      patch(:update_stage, construct_params({ :ticket_id => (@ticket_id), :id => requested_item.id }, params))
      assert_response(400)
      match_json(validation_failure_message("name", "Unexpected/invalid field in request", "invalid_field"))
      params = { :stage => Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested], :remarks => "cancellation reason remarks text" }
      patch(:update_stage, construct_params({ :ticket_id => (@ticket_id), :id => requested_item.id }, params))
      assert_response(400)
      match_json(validation_failure_message("remarks", "Unexpected/invalid field in request", "invalid_field"))
      params = { :stage => Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled] }
      patch(:update_stage, construct_params({ :ticket_id => (@ticket_id), :id => requested_item.id }, params))
      assert_response(400)
      match_json(validation_failure_message("remarks", "It should not be blank as this is a mandatory field", "invalid_value"))
    end
    it("update stage of requested item invalid remarks length") do
      stub_private_api
      sr = Helpdesk::Ticket.find_by(:display_id => (@ticket_id))
      requested_item = sr.requested_catalog_items.first
      params = { :stage => Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled], :remarks => Faker::Lorem.characters(number: 257) }
      patch(:update_stage, construct_params({ :ticket_id => (@ticket_id), :id => requested_item.id }, params))
      assert_response(400)
      match_json(validation_failure_message("remarks", "Has 257 characters, it can have maximum of 255 characters", "invalid_value"))
    end
    it("update stage of requested item") do
      stub_private_api
      sr = get_ticket(@ticket_id)
      requested_item = sr.requested_catalog_items.first
      params = { :stage => Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered] }
      patch(:update_stage, construct_params({ :ticket_id => (@ticket_id), :id => requested_item.id }, params))
      assert_response(200)
      requested_item.reload
      expect(requested_item.stage).to(eq(Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered]))
      match_json(update_stage_pattern(requested_item))
      params = { :stage => Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:partially_fulfilled] }
      patch(:update_stage, construct_params({ :ticket_id => (@ticket_id), :id => requested_item.id }, params))
      assert_response(200)
      requested_item.reload
      actual_response = JSON.parse(@response.body).deep_symbolize_keys
      expect(requested_item.stage).to(eq(Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:partially_fulfilled]))
      match_json(update_stage_pattern(requested_item))
      params = { :stage => Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled], :remarks => "Testing" }
      patch(:update_stage, construct_params({ :ticket_id => (@ticket_id), :id => requested_item.id }, params))
      assert_response(200)
      requested_item.reload
      actual_response = JSON.parse(@response.body).deep_symbolize_keys
      expect(requested_item.stage).to(eq(Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled]))
      match_json(update_stage_pattern(requested_item))
    end
    it("update stage of loaned requested item") do
      stub_private_api
      sr = get_ticket(@ticket_id)
      sr.requested_catalog_items.destroy_all
      catalog_item = @account.catalog_items.last
      catalog_item.item_type = Catalog::ItemConstants::ITEM_TYPE[:loaner]
      catalog_item.save!
      add_service_request(@ticket_id, :item_id => catalog_item.id)
      sr.reload
      requested_item = sr.requested_catalog_items.first
      requested_item.from_date = (Date.today - 1)
      requested_item.to_date = (Date.today + 1)
      requested_item.save!
      params = { :stage => Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:reserved] }
      patch(:update_stage, construct_params({ :ticket_id => (@ticket_id), :id => requested_item.id }, params))
      assert_response(200)
      requested_item.reload
      expect(requested_item.stage).to(eq(Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:reserved]))
      match_json(update_stage_pattern(requested_item))
      params = { :stage => Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled], :remarks => "Test with remarks" }
      patch(:update_stage, construct_params({ :ticket_id => (@ticket_id), :id => requested_item.id }, params))
      assert_response(200)
      requested_item.reload
      expect(requested_item.stage).to(eq(Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled]))
      match_json(update_stage_pattern(requested_item))
    end
    it("deleting an requested item invalid") do
      stub_private_api
      delete(:destroy, construct_params(:ticket_id => (@ticket_id), :id => 0))
      assert_response(404)
      sr = get_ticket(@ticket_id)
      requested_item = sr.requested_catalog_items.first
      delete(:destroy, construct_params(:ticket_id => (@ticket_id), :id => requested_item.id))
      assert_response(403)
    end
    it("deleting an requested item") do
      stub_private_api
      add_service_request(@ticket_id)
      sr = get_ticket(@ticket_id)
      requested_item_id = sr.requested_catalog_items.last.id
      delete(:destroy, construct_params(:ticket_id => (@ticket_id), :id => requested_item_id))
      assert_response(204)
    end
    it("editing an requested item invalid id") do
      stub_private_api
      get(:edit, controller_params(:ticket_id => (@ticket_id), :id => "abc"))
      assert_response(404)
    end
    it("editing an requested item") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_multiselect_dropdown_field(@category.id)
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      get(:edit, controller_params(:ticket_id => sr_display_id, :id => requested_item.id))
      assert_response(200)
    end
    it("updating an requested item invalid id") do
      stub_private_api
      put(:update, construct_params({ :ticket_id => (@ticket_id), :id => "abc" }, {}))
      assert_response(400)
    end
    it("updating an requested item with loaner fields") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id, :item_type => Catalog::ItemConstants::ITEM_TYPE[:permanent])
      add_service_request(@ticket_id, :item_id => new_service_item.id)
      sr = get_ticket(@ticket_id)
      requested_item = sr.requested_catalog_items.last
      location_id = @account.cmdb_locations.first.id
      params = { :from_date => "2021-02-16T05:30:00Z", :to_date => "2021-02-16T05:30:00Z", :location_id => location_id }
      put(:update, construct_params({ :ticket_id => (@ticket_id), :id => requested_item.id }, params))
      assert_response(400)
    end
    it("updating an loaned requested item with invalid loaner fields") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id, :item_type => Catalog::ItemConstants::ITEM_TYPE[:loaner])
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.first
      location_id = @account.cmdb_locations.first.id
      requested_item.from_date = Time.zone.parse("2021-02-17T05:30:00Z")
      requested_item.to_date = Time.zone.parse("2021-02-18T05:30:00Z")
      requested_item.save!
      params = { :from_date => "2021-02-17T05:30:00Z", :to_date => "2021-02-16T05:30:00Z", :location_id => location_id }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(400)
      requested_item.stage = Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled]
      requested_item.save!
      params = { :from_date => "2021-02-18T05:30:00Z", :to_date => "2021-02-19T05:30:00Z", :location_id => location_id }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(400)
    end
    it("updating an requested item") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id)
      new_service_item.quantity_visibility = true
      new_service_item.save!
      add_service_request(@ticket_id, :item_id => new_service_item.id)
      sr = get_ticket(@ticket_id)
      requested_item = sr.requested_catalog_items.last
      params = { :quantity => 2 }
      put(:update, construct_params({ :ticket_id => (@ticket_id), :id => requested_item.id }, params))
      assert_response(200)
    end

    it 'updates a section field with column_name string_ri_51 in a requested item' do
      allow_any_instance_of(Account).to receive(:catalog_extra_fields?).and_return(true)
      @category = create_service_category
      item = create_service_item(@category.id)
      item.fields = [build_dynamic_one_section_data]
      field = item.fields.first
      field.column_name = 'string_ri_51'
      item.save!
      sr_display_id = create_service_request(item_id: item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      requested_item_value = requested_item.requested_item_value
      requested_item_value.send("#{field.column_name}=", field.choices.first.value)
      params = { custom_fields: { field.api_name => field.choices.second.value } }
      put(:update, construct_params({ ticket_id: sr_display_id, id: requested_item.id }, params))
      assert_response(200)
      expect(requested_item_value.reload.send(field.column_name)).to eq(field.choices.second.value)
    end
    it("updating an loaned requested item") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id, :item_type => Catalog::ItemConstants::ITEM_TYPE[:loaner])
      sr_display_id, requested_item_id = create_loaned_sr(new_service_item.id, "2021-02-11T05:30:00Z", "2021-02-12T05:30:00Z")
      location_id = @account.cmdb_locations.first.id
      params = { :from_date => "2021-02-16T05:30:00Z", :to_date => "2021-02-17T05:30:00Z", :location_id => location_id }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item_id }, params))
      assert_response(200)
    end
    it("updating an loaned requested item with custom fields") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id, :item_type => Catalog::ItemConstants::ITEM_TYPE[:loaner])
      new_service_item = add_custom_fields_to_item(new_service_item)
      c_fields_hash = frame_cf_params(new_service_item)
      sr_display_id, requested_item_id = create_loaned_sr(new_service_item.id, "2021-02-11T05:30:00Z", "2021-02-12T05:30:00Z")
      params = { :custom_fields => c_fields_hash }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item_id }, params))
      assert_response(200)
    end
    it("updating an loaned requested item with only from date") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id, :item_type => Catalog::ItemConstants::ITEM_TYPE[:loaner])
      sr_display_id, requested_item_id = create_loaned_sr(new_service_item.id, "2021-02-11T05:30:00Z", "2021-02-15T05:30:00Z")
      params = { :from_date => "2021-02-12T05:30:00Z" }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item_id }, params))
      assert_response(200)
    end
    it("updating an loaned requested item with only to date") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id, :item_type => Catalog::ItemConstants::ITEM_TYPE[:loaner])
      sr_display_id, requested_item_id = create_loaned_sr(new_service_item.id, "2021-02-11T05:30:00Z", "2021-02-15T05:30:00Z")
      params = { :to_date => "2021-02-16T05:30:00Z" }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item_id }, params))
      assert_response(200)
    end
    it("updating an loaned requested item date extension unavailable") do
      stub_private_api
      @category = create_service_category
      config_item = create_config_item(:ci_type_id => @account.ci_types.hardware.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key("loaner"))
      new_service_item = create_service_item(@category.id, :item_type => 2, :ci_type_id => @account.ci_types.hardware.id, :product_id => config_item.product_id)
      sr_display_id, requested_item_id = create_loaned_sr(new_service_item.id, "2021-02-11T05:30:00Z", "2021-02-12T05:30:00Z")
      create_loaned_sr(new_service_item.id, "2021-02-12T06:00:00Z", "2021-02-13T05:30:00Z")
      location_id = @account.cmdb_locations.first.id
      params = { :from_date => "2021-02-16T05:30:00Z", :to_date => "2021-02-17T05:30:00Z", :location_id => location_id }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item_id }, params))
      assert_response(400)
    end
    it("updating an loaned requested item without from date") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id, :item_type => Catalog::ItemConstants::ITEM_TYPE[:loaner])
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      location_id = @account.cmdb_locations.first.id
      params = { :from_date => "2021-02-16T05:30:00Z", :to_date => "2021-02-17T05:30:00Z", :location_id => location_id }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(400)
    end
    it("updating an loaned requested item with only from date invalid") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id, :item_type => Catalog::ItemConstants::ITEM_TYPE[:loaner])
      sr_display_id, requested_item_id = create_loaned_sr(new_service_item.id, "2021-02-11T05:30:00Z", "2021-02-15T05:30:00Z")
      params = { :from_date => "2021-02-10T05:30:00Z" }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item_id }, params))
      assert_response(400)
    end
    it("updating an requested item with multi dd field invalid") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_multiselect_dropdown_field(@category.id)
      c_fields_hash = invalid_cf_values(new_service_item)
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      params = { :custom_fields => c_fields_hash }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(400)
    end
    it("updating an requested item with multi custom fields") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_multiselect_dropdown_field(@category.id)
      c_fields_hash = frame_cf_params(new_service_item)
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      params = { :custom_fields => c_fields_hash }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(200)
    end
    it("updating an requested item with multi lookup field invalid") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_multiselect_lookup_field(@category.id)
      c_fields_hash = invalid_cf_values(new_service_item)
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      params = { :custom_fields => c_fields_hash }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(400)
    end
    it("updating an requested item with multi lookup field") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_multiselect_lookup_field(@category.id)
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      params = { :custom_fields => get_multiselect_lookup_field_data_param(new_service_item.fields) }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(200)
    end

    it('should not update requested item with invalid lookup field value') do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_bo_lookup_fields(@category.id)
      field = new_service_item.fields.last
      sr_display_id = create_service_request(item_id: new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      params = { custom_fields: { field.api_name => 2 } }
      put(:update, construct_params({ ticket_id: sr_display_id, id: requested_item.id }, params))
      assert_response(400)
    end

    it("updating an requested item with requester label custom field") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_custom_fields(@category.id, :label_value => ([:requester, :agent, :asset]))
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      params = { :custom_fields => ({ :requester => 123, :agent => 456.78, :asset => true }) }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(200)
    end
    it("updating an requested item with action label custom field") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_custom_fields(@category.id, :label_value => ([:action, :agent, :asset]))
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      params = { :custom_fields => ({ :action => 123, :agent => 456.78, :asset => true }) }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(200)
    end
    it("updating an requested item with conflicting labels for custom field") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_custom_fields(@category.id, :label_value => ([:class, :params, :support_portal]))
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      params = { :custom_fields => ({ :class => 123, :params => 456.78, :support_portal => true }) }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(200)
    end
    it("updating an requested item with dynamic section field with empty params") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_dynamic_section(@category.id, :required => false)
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, :custom_fields => ({})))
      assert_response(200)
    end
    it("updating an requested item with dynamic section field to nil") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_dynamic_section(@category.id, :required => false)
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      params = { :custom_fields => ({ new_service_item.fields.first.api_name.to_sym => nil }) }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(200)
    end
    it("updating an requested item with req lookup field invalid") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_requester_lookup_fields(@category.id)
      c_fields_hash = invalid_cf_values(new_service_item)
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      params = { :custom_fields => c_fields_hash }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(400)
    end

    it 'should not create requested item with invalid all users lookup field value' do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_all_users_lookup_fields(@category.id)
      user = @account.users.where.not(id: @agent.id).sample
      user.deleted = true
      user.save(validate: false)
      field = new_service_item.fields.first
      c_fields = { field.api_name => user.id }
      params = { item_id: new_service_item.id, custom_fields: c_fields }
      post :create, construct_params({ ticket_id: @ticket_id }, params)
      assert_response(400)
      JSON.parse(response.body)['errors'][0]['message'].should eq("Invalid value #{field.label}: #{user.id}")
    end

    it("updating an requested item with req lookup field") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_requester_lookup_fields(@category.id)
      c_fields_hash = frame_cf_params(new_service_item)
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      params = { :custom_fields => c_fields_hash }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(200)
    end
    it("updating an requested item with req lookup field id sent as string") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_requester_lookup_fields(@category.id)
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      params = { :custom_fields => ({ new_service_item.fields.first.api_name => @account.requesters.first.id.to_s }) }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(200)
    end
    it("updating an requested item with dependent field") do
      begin
        (stub_private_api
        @category = create_service_category
        new_service_item = create_service_item_with_custom_nested_fields(@category.id)
        field = new_service_item.fields.first
        sr_display_id = create_service_request(:item_id => new_service_item.id)
        sr = get_ticket(sr_display_id)
        requested_item = sr.requested_catalog_items.last
        params = { :custom_fields => ({ field.api_name => field.choices.sample.value }) }
        put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
        assert_response(200))
        stub_public_api
      end
    end
    it("updating an requested item with dynamic section should clear nested fields") do
      begin
        (stub_private_api
        @category = create_service_category
        new_service_item = create_service_item_with_dynamic_section_for_first_choice(@category.id, :required => false)
        field = new_service_item.fields.first
        sr_display_id = create_service_request(:item_id => new_service_item.id)
        sr = get_ticket(sr_display_id)
        requested_item = sr.requested_catalog_items.last
        requested_item_value = requested_item.requested_item_value
        nested_field = field.sec_fields.select { |sf| sf.dependent? }.first
        set_values_hash = { field => field.choices.first.value, nested_field => nested_field.choices.first.value, nested_field.fields.first => nested_field.choices.first.dependent_ids[:choice].first, nested_field.fields.first.fields.first => nested_field.fields.first.choices.first.dependent_ids[:choice].first }
        set_values_hash.each do |f, v|
          requested_item_value.send("#{f.column_name}=", v)
        end
        params = { :custom_fields => ({ field.api_name => field.choices.second.value }) }
        put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
        assert_response(200)
        expect(requested_item_value.reload.send("#{nested_field.column_name}")).to(be_nil)
        expect(requested_item_value.send("#{nested_field.fields.first.column_name}")).to(be_nil)
        expect(requested_item_value.send("#{nested_field.fields.first.fields.first.column_name}")).to(be_nil))
        stub_public_api
      end
    end
    it('updating a dynamic section of a request with fields with values in unselected choice should be successful') do
      begin
        stub_private_api
        @category = create_service_category
        new_service_item = create_si_with_ds_with_2_choices_with_cb_fields(@category.id, required: false)
        field = new_service_item.fields.first
        sr_display_id = create_service_request(item_id: new_service_item.id)
        sr = get_ticket(sr_display_id)
        requested_item = sr.requested_catalog_items.last
        request_params = { custom_fields: ({ field.api_name => field.choices.first.value }) }

        # This will make checkbox_1 and checkbox_2 as false
        # and checkbox_3 and checkbox_4 as nil, since we selected 1st choice
        put(:update, construct_params({ ticket_id: sr_display_id, id: requested_item.id }, request_params))

        requested_item.reload
        assert_response(200)
        expect(requested_item.checkbox_1).to be false
        expect(requested_item.checkbox_2).to be false
        expect(requested_item.checkbox_3).to be_nil
        expect(requested_item.checkbox_4).to be_nil

        # Manually altering nil value of checkbox_3(which belongs to choice 2) to true
        params = ActionController::Parameters.new()
        params['requested_item_value_attributes'] = {'checkbox_3' => true, field.api_name => field.choices.first.value }
        permitted_params = params.permit!
        requested_item.update(permitted_params)
        requested_item.save!
        requested_item.reload
        request_params = { custom_fields: { field.api_name => field.choices.first.value, 'checkbox_2' => true }}

        # when trying to update a checkbox of choice 1, the not nil value of checkbox_3 which belongs to choice 2
        # should not create a problem and should be set to nil
        put(:update, construct_params({ ticket_id: sr_display_id, id: requested_item.id }, request_params))

        assert_response(200)
        requested_item = Catalog::RequestedItem.find(requested_item.id)
        expect(requested_item.checkbox_1).to be false
        expect(requested_item.checkbox_2).to be true
        expect(requested_item.checkbox_3).to be_nil
        expect(requested_item.checkbox_4).to be_nil
        stub_public_api
      end
    end
    it("updating an requested item with dynamic section should clear lookup and multi fields") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_all_dynamic_section_fields(@category.id, :required => false)
      field = new_service_item.fields.first
      lookup_field = new_service_item.fields.first.fields.select { |f| f.lookup_field? }.first
      multi_lookup_field = new_service_item.fields.first.fields.select { |f| f.multi_lookup_field? }.first
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      lookup_field_value = requested_item.build_lookup_field_value
      lookup_field_value.module_id = LookupFields::Constants::LOOKUP_FIELD_SUPPORTED_MODULES[:service_catalog]
      lookup_field_value.send("#{lookup_field.column_name}=", Account.current.cmdb_locations.sample.id)
      requested_item.build_multi_select_value(:multi_dropdown_data => ({ multi_lookup_field.column_name => ([Account.current.cmdb_locations.first.id, Account.current.cmdb_locations.second.id]) }))
      requested_item.save
      params = { :custom_fields => ({ field.api_name => field.choices.second.value }) }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(200)
      expect(requested_item.lookup_field_value.reload.send("#{lookup_field.column_name}")).to(be_nil)
    end
    it("updating an requested item with dependent field all levels") do
      begin
        (stub_private_api
        @category = create_service_category
        new_service_item = create_service_item_with_custom_nested_fields(@category.id)
        c_fields_hash = frame_cf_params(new_service_item)
        sr_display_id = create_service_request(:item_id => new_service_item.id)
        sr = get_ticket(sr_display_id)
        requested_item = sr.requested_catalog_items.last
        params = { :custom_fields => c_fields_hash }
        put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
        assert_response(200))
        stub_public_api
      end
    end
    it("updating an requested item with dependent field all levels public api") do
      stub_public_api
      @category = create_service_category
      new_service_item = create_service_item_with_custom_nested_fields(@category.id)
      sr_display_id = create_service_request(:item_id => new_service_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      field = new_service_item.fields.first
      # Public API expects custom_fields keys as field.api_name / nested nf.api_name(true)
      # (see Catalog::RequestItemsFieldValidation#validate_nested_fields and get_nested_field_data_param).
      # Label-parameterized keys are ignored for validation and leave stale est_* values → should_be_blank.
      nested = field.nested_fields
      cf = { field.api_name => 'category 1' }
      cf[nested.first.api_name(true)] = 'subcategory 1'
      cf[nested.last.api_name(true)] = 'item 1' if nested.size > 1
      params = { custom_fields: cf }
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
      assert_response(200)
    end
    it("updating an requested item with number field as integer") do
      begin
        (stub_private_api
        @category = create_service_category
        new_service_item = create_service_item_with_custom_number_field(@category.id, :label => :number)
        sr_display_id = create_service_request(:item_id => new_service_item.id)
        sr = get_ticket(sr_display_id)
        requested_item = sr.requested_catalog_items.last
        params = { :custom_fields => ({ :number => 922337203 }) }
        put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
        assert_response(200))
        stub_public_api
      end
    end
    it("updating an requested item with number field as string") do
      begin
        (stub_private_api
        @category = create_service_category
        new_service_item = create_service_item_with_custom_number_field(@category.id, :label => :number)
        sr_display_id = create_service_request(:item_id => new_service_item.id)
        sr = get_ticket(sr_display_id)
        requested_item = sr.requested_catalog_items.last
        params = { :custom_fields => ({ :number => "922337203" }) }
        put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
        assert_response(200))
        stub_public_api
      end
    end
    it("updating an requested item with number field greater than max limit") do
      begin
        (stub_private_api
        @category = create_service_category
        new_service_item = create_service_item_with_custom_number_field(@category.id, :label => :number)
        sr_display_id = create_service_request(:item_id => new_service_item.id)
        sr = get_ticket(sr_display_id)
        requested_item = sr.requested_catalog_items.last
        params = { :custom_fields => ({ :number => "9223372036854775808" }) }
        put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
        assert_response(400))
        stub_public_api
      end
    end
    it("updating an requested item with number field less than min limit") do
      begin
        (stub_private_api
        @category = create_service_category
        new_service_item = create_service_item_with_custom_number_field(@category.id, :label => :number)
        sr_display_id = create_service_request(:item_id => new_service_item.id)
        sr = get_ticket(sr_display_id)
        requested_item = sr.requested_catalog_items.last
        params = { :custom_fields => ({ :number => -9223372036854775808 }) }
        put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, params))
        assert_response(400))
        stub_public_api
      end
    end
    it("creating an requested item invalid item id") do
      stub_private_api
      params = { :item_id => "abc", :quantity => 3 }
      post(:create, construct_params({ :ticket_id => (@ticket_id) }, params))
      assert_response(400)
    end
    it("adding an requested item with req lookup field invalid") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_requester_lookup_fields(@category.id)
      new_service_item.quantity_visibility = true
      new_service_item.save!
      c_fields_hash = invalid_cf_values(new_service_item)
      params = { :item_id => new_service_item.id, :quantity => 3, :custom_fields => c_fields_hash }
      post(:create, construct_params({ :ticket_id => (@ticket_id) }, params))
      assert_response(400)
    end
    it("creating an requested item") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id)
      new_service_item.quantity_visibility = true
      new_service_item.save!
      params = { :item_id => new_service_item.id, :quantity => 3 }
      post(:create, construct_params({ :ticket_id => (@ticket_id) }, params))
      assert_response(200)
    end
    it("allow adding an requested item with approval business rules") do
      begin
        (stub_private_api
        allow_any_instance_of(Account).to(receive(:br_system_action_enabled?).and_return(true))
        br_create_options = { :module_type => 1, :rule_data => ({ :form_type => 3, :user_type => 1, :action_data => ({ :action => ([{ :name => ([BusinessRules::Constants::ADD_SERVICE_ITEM]), :property => "show" }]) }), :condition_data => ({ :all => nil }) }) }
        rule = create_business_rule(br_create_options)
        ticket = Helpdesk::Ticket.find_by(:display_id => (@ticket_id))
        test_agent = add_test_agent
        create_service_request_approval(:approvable => ticket, :member_id => test_agent.id, :status => Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        category = create_service_category
        new_service_item = create_service_item(category.id)
        new_service_item.quantity_visibility = true
        new_service_item.save!
        params = { :item_id => new_service_item.id, :quantity => 3 }
        post(:create, construct_params({ :ticket_id => (@ticket_id) }, params))
        assert_response(200))
        rule.destroy
      end
    end
    it("restrict adding an requested item with approval business rules") do
      begin
        stub_private_api
        allow_any_instance_of(Account).to(receive(:br_system_action_enabled?).and_return(true))
        br_create_options = { module_type: 1, flags: 13, rule_data: { form_type: 3, user_type: 1, rule_type: 3, action_data: { action: [{ name: [BusinessRules::Constants::ADD_SERVICE_ITEM], property: 'disable' }] }, condition_data: { all: nil } } }
        rule = create_business_rule(br_create_options)
        category = create_service_category
        new_service_item = create_service_item(category.id)
        new_service_item.quantity_visibility = true
        new_service_item.save!
        params = { :item_id => new_service_item.id, :quantity => 3 }
        post(:create, construct_params({ :ticket_id => (@ticket_id) }, params))
        assert_response(400)
        rule.destroy
      end
    end
    it("allow updating an requested item with approval business rules") do
      begin
        (stub_private_api
        allow_any_instance_of(Account).to(receive(:br_system_action_enabled?).and_return(true))
        br_create_options = { :module_type => 1, :rule_data => ({ :form_type => 3, :user_type => 1, :action_data => ({ :action => ([{ :name => ([BusinessRules::Constants::EDIT_SERVICE_ITEM]), :property => "show" }]) }), :condition_data => ({ :all => nil }) }) }
        rule = create_business_rule(br_create_options)
        category = create_service_category
        new_service_item = create_service_item(category.id)
        new_service_item.quantity_visibility = true
        new_service_item.save!
        add_service_request(@ticket_id, :item_id => new_service_item.id)
        ticket = get_ticket(@ticket_id)
        test_agent = add_test_agent
        create_service_request_approval(:approvable => ticket, :member_id => test_agent.id, :status => Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        requested_item = ticket.requested_catalog_items.last
        params = { :quantity => 2 }
        put(:update, construct_params({ :ticket_id => (@ticket_id), :id => requested_item.id }, params))
        assert_response(200))
        rule.destroy
      end
    end
    it("creating an loaner requested item with non loaner requested item present") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id, :item_type => 2)
      location_id = Account.current.cmdb_locations.last.id
      params = { :item_id => new_service_item.id, :location_id => location_id, :from_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601 }
      post(:create, construct_params({ :ticket_id => (@ticket_id) }, params))
      assert_response(400)
    end
    it("creating an loaner requested item with loaner requested item present") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id, :item_type => 2)
      location_id = Account.current.cmdb_locations.last.id
      ticket_id = create_service_request(:item_id => create_service_item(@category.id, :item_type => 2).id)
      params = { :item_id => new_service_item.id, :location_id => location_id, :from_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601 }
      post(:create, construct_params({ :ticket_id => ticket_id }, params))
      assert_response(403)
    end
    it("creating an loaner requested item without requested item present") do
      stub_private_api
      @category = create_service_category
      config_item = create_config_item(:ci_type_id => @account.ci_types.hardware.id, :usage_type => Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key("loaner"))
      new_service_item = create_service_item(@category.id, :item_type => 2, :ci_type_id => @account.ci_types.hardware.id, :product_id => config_item.product_id)
      location_id = Account.current.cmdb_locations.last.id
      params = { :item_id => new_service_item.id, :location_id => location_id, :from_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601, :avail_asset => config_item.id }
      ticket = get_ticket
      ticket.update(:cmdb_requests_attributes => ({ "item_ids" => ([@account.config_items.first.id]) }))
      post(:create, construct_params({ :ticket_id => ticket.display_id }, params))
      assert_response(200)
      expect(ticket.cmdb_requests.reload.size.zero?).to(eq(true))
      expect(1).to(eq(ticket.requested_catalog_items.reload.first.cmdb_requests.size))
    end
    it("creating an loaner requested item without requested item present with invalid dates") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id, :item_type => 2)
      location_id = Account.current.cmdb_locations.last.id
      params = { :item_id => new_service_item.id, :location_id => location_id, :from_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601 }
      ticket = get_ticket
      post(:create, construct_params({ :ticket_id => ticket.display_id }, params))
      assert_response(400)
    end
    it("creating an loaner requested item without requested item present with invalid asset") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id, :item_type => 2)
      location_id = Account.current.cmdb_locations.last.id
      params = { :item_id => new_service_item.id, :location_id => location_id, :from_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601, :avail_asset => (Account.current.config_items.last.id + 10000) }
      ticket = get_ticket
      post(:create, construct_params({ :ticket_id => ticket.display_id }, params))
      assert_response(400)
    end
    it("creating an loaner requested item without requested item present with invalid location id") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id, :item_type => 2)
      location_id = (Account.current.cmdb_locations.last.id + 1000)
      params = { :item_id => new_service_item.id, :location_id => location_id, :from_date => (Time.zone.now.beginning_of_hour + 1.day).iso8601, :to_date => (Time.zone.now.beginning_of_hour + 2.days).iso8601 }
      ticket = get_ticket
      post(:create, construct_params({ :ticket_id => ticket.display_id }, params))
      assert_response(400)
    end
    it("creating an requested item with requester label custom field") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item_with_custom_fields(@category.id, :label_value => ([:requester, :agent, :asset]))
      new_service_item.quantity_visibility = true
      new_service_item.save!
      params = { :item_id => new_service_item.id, :quantity => 3, :custom_fields => ({ :requester => 123, :agent => 456.78, :asset => true }) }
      post(:create, construct_params({ :ticket_id => (@ticket_id) }, params))
      assert_response(200)
    end
    it("creating an requested item racing wf") do
      stub_private_api
      @category = create_service_category
      new_service_item = create_service_item(@category.id)
      new_service_item.quantity_visibility = true
      new_service_item.save!
      ticket = Account.current.tickets.find_by(:display_id => (@ticket_id))
      ticket.reports_hash[:total_qty_requested] = 3
      ticket.save(validate: false)
      params = { :item_id => new_service_item.id, :quantity => 3 }
      post(:create, construct_params({ :ticket_id => (@ticket_id) }, params))
      expect(params[:quantity]).to(eq(ticket.reports_hash[:total_qty_requested]))
      assert_response(200)
    end
    it("updating a requested item with stage") do
      @category = create_service_category
      new_service_item = create_service_item(@category.id)
      new_service_item.quantity_visibility = true
      new_service_item.save!
      add_service_request(@ticket_id, :item_id => new_service_item.id)
      sr = get_ticket(@ticket_id)
      requested_item = sr.requested_catalog_items.last
      params = { :stage => 1, :quantity => 2 }
      put(:update, construct_params({ :ticket_id => (@ticket_id), :id => requested_item.id }, params))
      assert_response(200)
    end
    it("updating a requested item with stage for resolved ticket") do
      begin
        (@category = create_service_category
        new_service_item = create_service_item(@category.id)
        new_service_item.quantity_visibility = true
        new_service_item.save!
        add_service_request(@ticket_id, :item_id => new_service_item.id)
        sr = get_ticket(@ticket_id)
        sr.status = 4
        sr.save
        requested_item = sr.requested_catalog_items.last
        params = { :stage => 1 }
        put(:update, construct_params({ :ticket_id => (@ticket_id), :id => requested_item.id }, params))
        assert_response(200))
        if sr then
          sr.status = 2
          sr.save
        end
      end
    end
    it("disable custom field using business rule update") do
      stub_private_api
      @category = create_service_category
      new_br_item = create_service_item_with_custom_fields(@category.id, :required => true, :label_value => ([:br_number, :br_decimal, :br_checkbox]))
      decimal_field = new_br_item.fields.detect { |f| f.label.eql?("br_decimal") }
      checkbox_field = new_br_item.fields.detect { |f| f.label.eql?("br_checkbox") }
      br_create_options = { :module_type => 2, :item_id => new_br_item.id, :rule_data => ({ :form_type => 3, :user_type => 3, :action_data => ({ :action => ([{ :name => ([decimal_field.name, checkbox_field.name]), :property => "disable" }]) }), :condition_data => ({ :all => nil }) }) }
      rule = create_business_rule(br_create_options)
      sr_display_id = create_service_request(:item_id => new_br_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, :custom_fields => ({ :br_number => 123, :br_decimal => 256.78, :br_checkbox => true })))
      assert_response(400)
      expect(response.body.match(/Business Rules Violated/).present?).to(eq(true))
      new_br_item.destroy
      rule.destroy
    end
    it("mandate custom field using business rule update") do
      stub_private_api
      @category = create_service_category
      new_br_item = create_service_item_with_custom_fields(@category.id, :label_value => ([:br_number, :br_decimal, :br_checkbox]))
      number_field = new_br_item.fields.detect { |f| f.label.eql?("br_number") }
      br_create_options = { :module_type => 2, :item_id => new_br_item.id, :rule_data => ({ :form_type => 3, :user_type => 3, :action_data => ({ :action => ([{ :name => ([number_field.name]), :property => "mandate" }]) }), :condition_data => ({ :all => nil }) }) }
      rule = create_business_rule(br_create_options)
      sr_display_id = create_service_request(:item_id => new_br_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, :custom_fields => ({ :br_decimal => 256.78 })))
      assert_response(400)
      expect(response.body.match(/Business Rules Violated/).present?).to(eq(true))
      new_br_item.destroy
      rule.destroy
    end
    it("unmandate custom field using business rule update") do
      stub_private_api
      @category = create_service_category
      new_br_item = create_service_item_with_custom_fields(@category.id, :required => true, :label_value => ([:br_number, :br_decimal, :br_checkbox]))
      decimal_field = new_br_item.fields.detect { |f| f.label.eql?("br_decimal") }
      checkbox_field = new_br_item.fields.detect { |f| f.label.eql?("br_checkbox") }
      br_create_options = { :module_type => 2, :item_id => new_br_item.id, :rule_data => ({ :form_type => 3, :user_type => 3, :action_data => ({ :action => ([{ :name => ([decimal_field.name, checkbox_field.name]), :property => "unmandate" }]) }), :condition_data => ({ :all => nil }) }) }
      rule = create_business_rule(br_create_options)
      sr_display_id = create_service_request(:item_id => new_br_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, :custom_fields => ({ :br_number => 123 })))
      assert_response(200)
      expect(JSON.parse(response.body).key?("requested_item")).to(eq(true))
      new_br_item.destroy
      rule.destroy
    end
    it("unmandate custom field using business rule update public api") do
      @category = create_service_category
      new_br_item = create_service_item_with_custom_fields(@category.id, :required => true, :label_value => ([:br_number, :br_decimal, :br_checkbox]))
      decimal_field = new_br_item.fields.detect { |f| f.label.eql?("br_decimal") }
      checkbox_field = new_br_item.fields.detect { |f| f.label.eql?("br_checkbox") }
      br_create_options = { :module_type => 2, :item_id => new_br_item.id, :rule_data => ({ :form_type => 3, :user_type => 3, :action_data => ({ :action => ([{ :name => ([decimal_field.name, checkbox_field.name]), :property => "unmandate" }]) }), :condition_data => ({ :all => nil }) }) }
      rule = create_business_rule(br_create_options)
      sr_display_id = create_service_request(:item_id => new_br_item.id)
      sr = get_ticket(sr_display_id)
      requested_item = sr.requested_catalog_items.last
      put(:update, construct_params({ :ticket_id => sr_display_id, :id => requested_item.id }, :custom_fields => ({ :br_number => 123 })))
      assert_response(400)
      new_br_item.destroy
      rule.destroy
    end
    it("disable custom field using business rule create") do
      stub_private_api
      @category = create_service_category
      new_br_item = create_service_item_with_custom_fields(@category.id, :required => true, :label_value => ([:br_number, :br_decimal, :br_checkbox]))
      decimal_field = new_br_item.fields.detect { |f| f.label.eql?("br_decimal") }
      checkbox_field = new_br_item.fields.detect { |f| f.label.eql?("br_checkbox") }
      br_create_options = { :module_type => 2, :item_id => new_br_item.id, :rule_data => ({ :form_type => 3, :user_type => 3, :action_data => ({ :action => ([{ :name => ([decimal_field.name, checkbox_field.name]), :property => "disable" }]) }), :condition_data => ({ :all => nil }) }) }
      rule = create_business_rule(br_create_options)
      sr_display_id = create_service_request(:item_id => new_br_item.id)
      params = { :item_id => new_br_item.id, :custom_fields => ({ :br_number => 123, :br_decimal => 256.78, :br_checkbox => true }) }
      post(:create, construct_params({ :ticket_id => sr_display_id }, params))
      assert_response(400)
      expect(response.body.match(/Business Rules Violated/).present?).to(eq(true))
      new_br_item.destroy
      rule.destroy
    end
    it("mandate custom field using business rule create") do
      stub_private_api
      @category = create_service_category
      new_br_item = create_service_item_with_custom_fields(@category.id, :label_value => ([:br_number, :br_decimal, :br_checkbox]))
      number_field = new_br_item.fields.detect { |f| f.label.eql?("br_number") }
      br_create_options = { :module_type => 2, :item_id => new_br_item.id, :rule_data => ({ :form_type => 3, :user_type => 3, :action_data => ({ :action => ([{ :name => ([number_field.name]), :property => "mandate" }]) }), :condition_data => ({ :all => nil }) }) }
      rule = create_business_rule(br_create_options)
      sr_display_id = create_service_request(:item_id => new_br_item.id)
      params = { :item_id => new_br_item.id, :custom_fields => ({ :br_decimal => 256.78 }) }
      post(:create, construct_params({ :ticket_id => sr_display_id }, params))
      assert_response(400)
      expect(response.body.match(/Business Rules Violated/).present?).to(eq(true))
      new_br_item.destroy
      rule.destroy
    end
    it("unmandate custom field using business rule create") do
      stub_private_api
      @category = create_service_category
      new_br_item = create_service_item_with_custom_fields(@category.id, :required => true, :label_value => ([:br_number, :br_decimal, :br_checkbox]))
      decimal_field = new_br_item.fields.detect { |f| f.label.eql?("br_decimal") }
      checkbox_field = new_br_item.fields.detect { |f| f.label.eql?("br_checkbox") }
      br_create_options = { :module_type => 2, :item_id => new_br_item.id, :rule_data => ({ :form_type => 3, :user_type => 3, :action_data => ({ :action => ([{ :name => ([decimal_field.name, checkbox_field.name]), :property => "unmandate" }]) }), :condition_data => ({ :all => nil }) }) }
      rule = create_business_rule(br_create_options)
      sr_display_id = create_service_request(:item_id => new_br_item.id)
      params = { :item_id => new_br_item.id, :custom_fields => ({ :br_number => 123 }) }
      post(:create, construct_params({ :ticket_id => sr_display_id }, params))
      assert_response(200)
      expect(JSON.parse(response.body).key?("requested_item")).to(eq(true))
      new_br_item.destroy
      rule.destroy
    end
    it('throw error when parent id is incorrect') do
      stub_private_api
      get(:show, controller_params(ticket_id: Account.current.tickets.maximum('display_id') + 100, id: @req_item.id, view: 'more_info'))
      assert_response(404)
      stub_public_api
    end
    it('list catalog item should fail with un-permitted field value') do
      stub_private_api
      get(:index, controller_params(ticket_id: @ticket_id, order_by: 'error'))
      expect(JSON.parse(response.body)['errors'][0]['code']).to be_eql('invalid_value')
      assert_response(400)
      stub_public_api
    end
    it('Should throw access denied when user does not have permission to create SR') do
      stub_private_api
      allow_any_instance_of(Support::Catalog::Items::Access).to receive(:item_not_visible?).and_return(true)
      params = { item_id: @item.id, quantity: 3 }
      post(:create, construct_params({ ticket_id: @ticket_id }, params))
      assert_response(403)
      stub_public_api
    end
    it('Should throw error when adding a requested item to a ticket in approval requested or approved status') do
      stub_private_api
      allow_any_instance_of(Helpdesk::Ticket).to receive(:approval_requested_or_approved?).and_return(true)
      params = { item_id: @item.id, quantity: 3 }
      post(:create, construct_params({ ticket_id: @ticket_id }, params))
      expect(JSON.parse(response.body)['code']).to be_eql('access_denied')
      assert_response(403)
      stub_public_api
    end
    it('access denied when approval requested is enable') do
      stub_private_api
      allow_any_instance_of(Helpdesk::Ticket).to receive(:approval_requested_or_approved?).and_return(true)
      params = { item_id: @item.id, quantity: 3 }
      post(:create, construct_params({ ticket_id: @ticket_id }, params))
      assert_response(403)
      stub_public_api
    end
    it('access denied when updating spam SR') do
      sr_display_id = create_service_request(item_id: @item.id)
      sr = get_ticket(sr_display_id)
      sr.spam = true
      sr.save
      requested_item = sr.requested_catalog_items.last
      put(:update, construct_params({ ticket_id: sr_display_id, id: requested_item.id }, custom_fields: ({ number: '12345' })))
      expect(JSON.parse(response.body)['code']).to be_eql('access_denied')
      assert_response(403)
      stub_public_api
    end
    it('access denied when updating resolved SR') do
      stub_private_api
      sr_display_id = create_service_request(item_id: @item.id)
      sr = get_ticket(sr_display_id)
      sr.status = 4
      sr.save
      requested_item = sr.requested_catalog_items.last
      put(:update, construct_params({ ticket_id: sr_display_id, id: requested_item.id }, custom_fields: ({ number: '12345' })))
      expect(JSON.parse(response.body)['code']).to be_eql('access_denied')
      assert_response(403)
      stub_public_api
    end
    it('access denied when updating stage of spam SR') do
      stub_private_api
      sr = get_ticket(@ticket_id)
      sr.spam = true
      sr.save
      requested_item = sr.requested_catalog_items.first
      params = { stage: Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered] }
      patch(:update_stage, construct_params({ ticket_id: @ticket_id, id: requested_item.id }, params))
      assert_response(403)
      stub_public_api
    end

    it('access denied when agent donot have edit_ticket_properties privilege - update_stage API') do
      role = create_role(privilege_list: %w[manage_tickets])
      ws = create_workspace({ name: 'Test IT Workspace' })
      ws.make_current
      role_info = {
        workspace_info: [
          { workspace_id: ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, role_info)

      stub_private_api
      sr_display_id = create_service_request(item_id: @item.id)
      sr = get_ticket(sr_display_id)
      sr.workspace_id = ws.display_id
      sr.save
      requested_item = sr.requested_catalog_items.last
      allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(agent))
      patch(:update_stage, construct_params({ ticket_id: (sr_display_id), id: requested_item.id, stage: 2 }))
      expect(JSON.parse(response.body)['code']).to be_eql('access_denied')
      assert_response(403)
      stub_public_api
    end

    it('access denied when agent donot have edit_ticket_properties privilege - update API') do
      role = create_role(privilege_list: %w[manage_tickets])
      ws = create_workspace({ name: 'Test IT Workspace' })
      ws.make_current
      role_info = {
        workspace_info: [
          { workspace_id: ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, role_info)

      stub_private_api
      @item.quantity_visibility = true unless @item.quantity_visibility
      @item.save!
      sr_display_id = create_service_request(item_id: @item.id)
      sr = get_ticket(sr_display_id)
      sr.workspace_id = ws.display_id
      sr.save
      requested_item = sr.requested_catalog_items.last
      allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(agent))
      put(:update, construct_params({ ticket_id: (sr_display_id), id: requested_item.id, quantity: 2 }))
      expect(JSON.parse(response.body)['code']).to be_eql('access_denied')
      assert_response(403)
      stub_public_api
    end

    it('accessible when agent have edit_ticket_properties privilege - update_stage API') do
      role = create_role(privilege_list: %w[manage_tickets edit_ticket_properties])
      ws = create_workspace({ name: 'Test IT Workspace' })
      ws.make_current
      role_info = {
        workspace_info: [
          { workspace_id: ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, role_info)

      stub_private_api
      sr_display_id = create_service_request(item_id: @item.id)
      sr = get_ticket(sr_display_id)
      sr.workspace_id = ws.display_id
      sr.save
      requested_item = sr.requested_catalog_items.last
      allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(agent))
      patch(:update_stage, construct_params({ ticket_id: (sr_display_id), id: requested_item.id, stage: 2 }))
      expect(JSON.parse(response.body).dig('requested_item', 'stage', 'name')).to be_eql('Delivered')
      assert_response(200)
      stub_public_api
    end

    it('accessible when agent have edit_ticket_properties privilege - update API') do
      role = create_role(privilege_list: %w[manage_tickets edit_ticket_properties])
      ws = create_workspace({ name: 'Test IT Workspace' })
      ws.make_current
      role_info = {
        workspace_info: [
          { workspace_id: ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, role_info)

      stub_private_api
      @item.quantity_visibility = true unless @item.quantity_visibility
      @item.save!
      sr_display_id = create_service_request(item_id: @item.id)
      sr = get_ticket(sr_display_id)
      sr.workspace_id = ws.display_id
      sr.save
      requested_item = sr.requested_catalog_items.last
      allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(agent))
      put(:update, construct_params({ ticket_id: (sr_display_id), id: requested_item.id, quantity: 2 }))
      assert_response(200)
      stub_public_api
    end

    it('Should render SR even when fields are not hidden through Business rules') do
      stub_private_api
      allow_any_instance_of(BusinessRules::ExecControllerMethods).to receive(:run_show_hide_rules?).and_return(nil)
      get(:show, controller_params(ticket_id: @ticket_id, id: @req_item.id, view: 'more_info'))
      assert_response(200)
      expect(JSON.parse(response.body)['requested_item']['id']).to be_eql(@req_item.id)
      stub_public_api
    end

    context 'Requested Item MultiLingual' do

      before(:each) do
        stub_private_api
        @workspace = Workspace.primary_workspace.make_current
        @user = User.first.make_current
        @user.language = 'fr'
        @user.save
        @category = create_service_category(nil, workspace_id: @workspace.display_id )
        @service_item = create_service_item_with_all_dynamic_section_fields(@category.id, { workspace_id: @workspace.display_id, required: false })
        @language_entity = create_language_mapping( { workspace_id: @workspace.display_id,
                                                      lang_code: 'fr',
                                                      module_type: 'service_catalog',
                                                      updated_by: @user.id
                                                    })
        setup_catalog_translations(@language_entity, @service_item, @workspace)
      end

      it 'should index ember source with  locale' do
        allow_any_instance_of(Ticket::RequestedItemsController).to(receive(:ember_source?).and_return(true))
        sr = create_service_request_ticket_with_custom_fields
        requested_item = sr.requested_catalog_items.last
        item = requested_item.item
        create_catalog_item_translation_with_template(@language_entity, item)
        get(:index, controller_params(ticket_id: sr.display_id))
        assert_response(200)
        expect(:fr).to(eq(I18n.locale))
        expect(JSON.parse(response.body)['requested_items'].first['item']['name']).to be_eql(item.translated_name)
      end

      it 'should create an requested item with custom_fields and it should translate' do
        c_fields_hash = frame_cf_params(@service_item)
        params = { item_id: @service_item.id, custom_fields: c_fields_hash }
        post(:create, construct_params({ ticket_id: @ticket_id }, params))
        assert_response(200)
        expect(JSON.parse(response.body)['requested_item']['item']['name']).to be_eql(@service_item.translated_name)
      end

      it 'should update an requested item with custom_fields and it should translate' do
        item = create_service_item_with_non_mandate_multiselect_dropdown_field(@category.id, { required: false })
        create_catalog_item_translation_with_template(@language_entity, item)
        sr_display_id = create_service_request(item_id: item.id)
        sr = get_ticket(sr_display_id)
        requested_item = sr.requested_catalog_items.last
        multi_select_field = item.fields.select { |f| f.multi_select_field? }.first
        multi_select_field_value = multi_select_field.choices.first.value
        requested_item.build_multi_select_value(multi_dropdown_data: ( { multi_select_field.column_name => ([multi_select_field_value]) } ))
        requested_item.save
        params = { custom_fields: ({ multi_select_field.api_name => [] }) }
        post(:update, construct_params({ ticket_id: sr_display_id, id: requested_item.id }, params))
        assert_response(200)
        expect(JSON.parse(response.body)['requested_item']['item']['name']).to be_eql(item.translated_name)
      end

      it 'should show an requested item with custom_fields and it should translate' do
        allow_any_instance_of(BusinessRules::ExecControllerMethods).to receive(:run_show_hide_rules?).and_return(nil)
        sr = create_service_request_ticket_with_custom_fields
        requested_item = sr.requested_catalog_items.last
        item = requested_item.item
        create_catalog_item_translation_with_template(@language_entity, item)
        request.headers['Accept-Language'] = 'fr'
        get(:show, controller_params(ticket_id: sr.display_id, id: requested_item.id, view: 'more_info'))
        assert_response(200)
        expect(JSON.parse(response.body)['requested_item']['item']['short_description']).to be_eql(item.translated_short_description)
        expect(JSON.parse(response.body)['requested_item']['item']['description']).to be_eql(item.translated_description)
      end

      it 'should show an updated requested item with custom_fields and it should translate' do
        allow_any_instance_of(BusinessRules::ExecControllerMethods).to receive(:run_show_hide_rules?).and_return(nil)
        item = create_service_item_with_non_mandate_multiselect_dropdown_field(@category.id, { required: false })
        create_catalog_item_translation_with_template(@language_entity, item)
        sr_display_id = create_service_request(item_id: item.id)
        sr = get_ticket(sr_display_id)
        requested_item = sr.requested_catalog_items.last
        multi_select_field = item.fields.select { |f| f.multi_select_field? }.first
        requested_item.build_multi_select_value(multi_dropdown_data: ( { multi_select_field.column_name => ([]) } ))
        requested_item.save
        request.headers['Accept-Language'] = 'fr'
        get(:show, controller_params(ticket_id: sr_display_id, id: requested_item.id, view: 'more_info'))
        assert_response(200)
        expect(JSON.parse(response.body)['requested_item']['item']['short_description']).to be_eql(item.translated_short_description)
        expect(JSON.parse(response.body)['requested_item']['item']['description']).to be_eql(item.translated_description)
      end

      it 'should show an requested item with custom_fields and it should not translate if its mobile' do
        allow_any_instance_of(BusinessRules::ExecControllerMethods).to receive(:run_show_hide_rules?).and_return(nil)
        allow_any_instance_of(Ticket::RequestedItemsController).to receive(:is_native_mobile?).and_return(true)
        sr = create_service_request_ticket_with_custom_fields
        requested_item = sr.requested_catalog_items.last
        item = requested_item.item
        create_catalog_item_translation_with_template(@language_entity, item)
        get(:show, controller_params(ticket_id: sr.display_id, id: requested_item.id, view: 'more_info'))
        assert_response(200)
        expect(JSON.parse(response.body)['requested_item']['item']['short_description']).to be_eql(item.short_description)
        expect(JSON.parse(response.body)['requested_item']['item']['description']).to be_eql(item.description)
      end

      it 'Public API: should create an requested item with custom_fields but it should NOT translate' do
        stub_public_api
        c_fields_hash = frame_cf_params(@service_item)
        params = { item_id: @service_item.id, custom_fields: c_fields_hash }
        post(:create, construct_params({ ticket_id: @ticket_id }, params))
        assert_response(200)
        expect(JSON.parse(response.body)['requested_item']['item']['name']).to be_eql(@service_item.name)
      end
    end

    context 'Requested Item with Attachments' do
      context '#custom_attachment_fields' do
        it 'returns detailed attributes for field attachments' do
          stub_private_api
          # Build item with attachment field and a requested item
          item_with_attach_cf = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
          field = item_with_attach_cf.flat_fields.find(&:attachment_field?)
          sr = create_new_service_request(workspace_id: Workspace.primary_workspace.display_id)
          requested_item = create_catalog_requested_item(sr.id, item_with_attach_cf.id, 1)
          # Create one field attachment
          att = build_fixture_attachment('/image33kb.jpg', :attachments)
          att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)

          get(:custom_attachment_fields, controller_params(ticket_id: sr.display_id, id: requested_item.id))
          expect(response.status).to eq(200)
          body = JSON.parse(response.body)
          expect(body['custom_attachment_fields']).to be_an(Array)
          expect(body['custom_attachment_fields'].length).to eq(1)
          first = body['custom_attachment_fields'].first
          # Keys from Helpdesk::AttachmentBlueprint view :custom_attachment_field_with_url
          expect(first.keys).to include('id', 'name', 'size', 'content_type', 'attachable_type', 'parent_id', 'has_access', 'canonical_path')
          # attachment_url is returned only when accessible?; for requested_item attachments it should be present
          expect(first.keys).to include('attachment_url')
        end

        it 'returns 404 when ticket not found' do
          stub_private_api
          item_with_attach_cf = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
          sr = create_new_service_request(workspace_id: Workspace.primary_workspace.display_id)
          requested_item = create_catalog_requested_item(sr.id, item_with_attach_cf.id, 1)
          get(:custom_attachment_fields, controller_params(ticket_id: (sr.display_id + 999_999), id: requested_item.id))
          expect(response.status).to eq(404)
        end

        it 'returns 404 when requested item not under ticket' do
          stub_private_api
          item_with_attach_cf = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
          sr1 = create_new_service_request(workspace_id: Workspace.primary_workspace.display_id)
          sr2 = create_new_service_request(workspace_id: Workspace.primary_workspace.display_id)
          requested_item = create_catalog_requested_item(sr2.id, item_with_attach_cf.id, 1)
          get(:custom_attachment_fields, controller_params(ticket_id: sr1.display_id, id: requested_item.id))
          expect(response.status).to eq(404)
        end

        it 'returns attachments across multiple attachment fields including section field' do
          stub_private_api
          section_item = create_service_item(@category.id)
          section_dropdown = get_field({ type: :custom_dropdown, generate_id: :true })
          section_dropdown[:field_options][:isSection] = true
          section_dropdown[:field_options][:section_info] = []
          section_dropdown[:fields] = []
          # Two attachment fields - one root, one inside section
          at_root = get_field({ type: :custom_attachment, generate_id: :true })
          at_in_section = get_field({ type: :custom_attachment, generate_id: :true })
          section_dropdown[:fields] << at_in_section
          choice = section_dropdown[:choices].first
          choice[:dependent_ids] = { field: [at_in_section[:id]] }
          section_dropdown[:field_options][:section_info] << {
            sectionFields: [at_in_section[:id]],
            sectionChoices: [choice[:value]]
          }
          section_dropdown[:field_options][:section_info] = section_dropdown[:field_options][:section_info].to_json
          section_item.fields = [at_root, section_dropdown]
          section_item.save!
          section_item.reload
          root_field = section_item.flat_fields.find(&:attachment_field?)
          section_field = section_item.flat_fields.find(&:has_section?)
          inner_att_field = section_field.sec_fields.find(&:attachment_field?)

          sr = create_new_service_request(workspace_id: Workspace.primary_workspace.display_id)
          requested_item = create_catalog_requested_item(sr.id, section_item.id, 1)
          # Create two field attachments under different fields
          att1 = build_fixture_attachment('/image33kb.jpg', :attachments)
          att1.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: root_field.column_name)
          att2 = build_fixture_attachment('/image33kb.jpg', :attachments)
          att2.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: inner_att_field.column_name)

          get(:custom_attachment_fields, controller_params(ticket_id: sr.display_id, id: requested_item.id))
          expect(response.status).to eq(200)
          body = JSON.parse(response.body)
          expect(body['custom_attachment_fields'].length).to eq(2)
          parent_ids = body['custom_attachment_fields'].map { |h| h['parent_id'] }
          expect(parent_ids).to include(requested_item.id)
        end

        it 'ignores non-field attachments and returns only field attachments' do
          stub_private_api
          item_with_attach_cf = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3)
          field = item_with_attach_cf.flat_fields.find(&:attachment_field?)
          sr = create_new_service_request(workspace_id: Workspace.primary_workspace.display_id)
          requested_item = create_catalog_requested_item(sr.id, item_with_attach_cf.id, 1)

          # One normal attachment (no parent_type)
          normal_att = build_fixture_attachment('/image33kb.jpg', :attachments)
          normal_att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: nil)
          # One field attachment
          field_att = build_fixture_attachment('/image33kb.jpg', :attachments)
          field_att.update!(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name)

          get(:custom_attachment_fields, controller_params(ticket_id: sr.display_id, id: requested_item.id))
          expect(response.status).to eq(200)
          body = JSON.parse(response.body)
          ids = body['custom_attachment_fields'].map { |h| h['id'] }
          expect(ids).to include(field_att.id)
          expect(ids).not_to include(normal_att.id)
        end
      end

      it 'creating an requested item with attachment' do
        allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
        allow_any_instance_of(Ticket::RequestedItemsController).to receive(:attachment_ids?).and_return(true)
        attachment = build_attachment
        @category = create_service_category
        new_service_item = create_service_item(@category.id)
        new_service_item.attachment_visibility = true
        new_service_item.quantity_visibility = true
        new_service_item.save!
        params = { item_id: new_service_item.id, quantity: 3, attachments: [attachment.id], cloud_attachments: [{ name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive' }] }
        post(:create, construct_params({ ticket_id: @ticket_id }, params))
        assert_response(200)
      end

      it 'updating a requested item with attachments' do
        allow(Current).to receive(:private_api?).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
        allow_any_instance_of(Ticket::RequestedItemsController).to receive(:attachment_ids?).and_return(true)
        attachment = build_attachment
        @category = create_service_category
        new_service_item = create_service_item(@category.id)
        new_service_item.attachment_visibility = true
        new_service_item.save!
        add_service_request(@ticket_id, item_id: new_service_item.id)
        sr = get_ticket(@ticket_id)
        requested_item = sr.requested_catalog_items.last
        put(:update, construct_params({ ticket_id: @ticket_id, id: requested_item.id }, { attachments: [attachment.id], cloud_attachments: [{ name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive' }] }))
        assert_response(200)
      end

      it 'updating a requested item with attachments - public api' do
        allow(Current).to receive(:private_api?).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
        local_file = fixture_file_upload('attachment.txt', 'plain/text', :binary)
        @request.env['CONTENT_TYPE'] = 'multipart/form-data'
        @category = create_service_category
        new_service_item = create_service_item(@category.id)
        new_service_item.attachment_visibility = true
        new_service_item.save!
        add_service_request(@ticket_id, item_id: new_service_item.id)
        sr = get_ticket(@ticket_id)
        requested_item = sr.requested_catalog_items.last
        put(:update, construct_params({ ticket_id: @ticket_id, id: requested_item.id }, { attachments: [local_file]}))
        assert_response(200)
      end

      context 'process_request_params with custom attachment field uploads' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
          Account.current.features.formula_attachment_fields.create unless Account.current.features_included?(:formula_attachment_fields)
        end

        after do
          Account.current.features.formula_attachment_fields.destroy if Account.current.features_included?(:formula_attachment_fields)
        end

        it 'converts uploaded files to attachment IDs for public API update' do
          # Setup: Create item with attachment field
          @category = create_service_category
          item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3, allowed_file_types: %w(.txt).to_json)
          field = item.flat_fields.find(&:attachment_field?)
          sr_display_id = create_service_request(item_id: item.id)
          sr = get_ticket(sr_display_id)
          requested_item = sr.requested_catalog_items.last

          # Stub public API scenario
          allow(Current).to receive(:private_api?).and_return(false)

          # Setup file upload
          local_file = fixture_file_upload('attachment.txt', 'text/plain', :binary)
          @request.env['CONTENT_TYPE'] = 'multipart/form-data'

          # Ensure process_request_params reads attachments metadata from the validator
          # (covers `custom_field_attachments = @requested_item_validator&.custom_field_attachments || {}` in controller)
          expect_any_instance_of(RequestedItemValidation).to receive(:custom_field_attachments).at_least(:once).and_call_original

          # Expect save_uploaded_files_as_standalone to be called and return IDs
          expect_any_instance_of(Ticket::RequestedItemsController).to receive(:build_custom_field_attachments).and_call_original

          put(:update, construct_params({ ticket_id: sr_display_id, id: requested_item.id },
                                        { custom_fields: { field.api_name => [local_file] } }))

          expect(response).to have_http_status(:ok)
        end

        it 'does not call save_uploaded_files_as_standalone for private API with attachment IDs' do
          # Setup: Create item with attachment field - include .gif since build_attachment creates image.gif
          @category = create_service_category
          item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 3, allowed_file_types: %w(.txt .gif).to_json)
          field = item.flat_fields.find(&:attachment_field?)
          sr_display_id = create_service_request(item_id: item.id)
          sr = get_ticket(sr_display_id)
          requested_item = sr.requested_catalog_items.last

          # Stub private API scenario
          stub_private_api
          allow(Current).to receive(:private_api?).and_return(true)

          # Create a standalone attachment to use as ID (build_attachment creates image.gif)
          attachment = build_attachment

          # For private API, save_uploaded_files_as_standalone should NOT be called
          # because is_uploaded_file will be false
          expect_any_instance_of(Ticket::RequestedItemsController).not_to receive(:build_custom_field_attachments)

          put(:update, construct_params({ ticket_id: sr_display_id, id: requested_item.id },
                                        { custom_fields: { field.api_name => [attachment.id] } }))

          expect(response).to have_http_status(:ok)
        end

        it 'uses custom_field_attachments from validator when present (controller line 511)' do
          @category = create_service_category
          item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2, allowed_file_types: %w(.txt).to_json)
          field = item.flat_fields.find(&:attachment_field?)
          sr_display_id = create_service_request(item_id: item.id)
          sr = get_ticket(sr_display_id)
          requested_item = sr.requested_catalog_items.last

          allow(Current).to receive(:private_api?).and_return(false)
          local_file = fixture_file_upload('attachment.txt', 'text/plain', :binary)
          @request.env['CONTENT_TYPE'] = 'multipart/form-data'

          # Verify custom_field_attachments is read from validator (covers line 511)
          expect_any_instance_of(RequestedItemValidation).to receive(:custom_field_attachments).and_call_original

          # Bypass blueprint render to avoid Catalog::ItemBlueprint itam lambdas (arity mismatch with FieldExtension)
          allow(Ticket::RequestedItemBlueprint).to receive(:render_as_hash).and_return('requested_item' => { 'id' => requested_item.id })

          put(:update, construct_params({ ticket_id: sr_display_id, id: requested_item.id },
                                        { custom_fields: { field.api_name => [local_file] } }))

          expect(response).to have_http_status(:ok)
        end

        it 'uses empty hash when @requested_item_validator is nil (controller line 511 fallback)' do
          @category = create_service_category
          item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 2, allowed_file_types: %w(.txt).to_json)
          sr_display_id = create_service_request(item_id: item.id)
          sr = get_ticket(sr_display_id)
          requested_item = sr.requested_catalog_items.last

          allow(Current).to receive(:private_api?).and_return(true)

          # Stub validate_params to set @requested_item_validator = nil to exercise || {} fallback.
          # Use empty custom_fields so process_request_params loop is skipped (avoids @field_param_name dependency).
          allow_any_instance_of(Ticket::RequestedItemsController).to receive(:validate_params) do |controller|
            controller.instance_variable_set(:@requested_item_validator, nil)
            controller.instance_variable_set(:@is_valid, true)
            controller.instance_variable_set(:@field_param_name, {})
          end

          # Bypass blueprint render to avoid Catalog::ItemBlueprint itam lambdas (arity mismatch with FieldExtension)
          allow(Ticket::RequestedItemBlueprint).to receive(:render_as_hash).and_return('requested_item' => { 'id' => requested_item.id })

          put(:update, construct_params({ ticket_id: sr_display_id, id: requested_item.id },
                                        { custom_fields: {} }))

          expect(response).to have_http_status(:ok)
        end

        it 'updates requested item with custom attachment field via file upload' do
          # Setup: Create item with attachment field
          @category = create_service_category
          item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 5, allowed_file_types: %w(.txt .jpg).to_json)
          field = item.flat_fields.find(&:attachment_field?)
          sr_display_id = create_service_request(item_id: item.id)
          sr = get_ticket(sr_display_id)
          requested_item = sr.requested_catalog_items.last

          # Stub public API scenario
          allow(Current).to receive(:private_api?).and_return(false)

          # Setup file upload
          local_file = fixture_file_upload('attachment.txt', 'text/plain', :binary)
          @request.env['CONTENT_TYPE'] = 'multipart/form-data'

          put(:update, construct_params({ ticket_id: sr_display_id, id: requested_item.id },
                                        { custom_fields: { field.api_name => [local_file] } }))

          expect(response).to have_http_status(:ok)
          # Verify attachment was saved
          requested_item.reload
          saved_attachments = requested_item.field_attachments.where(parent_type: field.column_name)
          expect(saved_attachments.count).to eq(1)
          expect(saved_attachments.first.content_file_name).to eq('attachment.txt')
        end

        it 'handles multiple file uploads for custom attachment field on update' do
          # Setup: Create item with attachment field
          @category = create_service_category
          item = create_service_item_with_attachment_field(@category.id, max_attachment_limit: 5, allowed_file_types: %w(.txt).to_json)
          field = item.flat_fields.find(&:attachment_field?)
          sr_display_id = create_service_request(item_id: item.id)
          sr = get_ticket(sr_display_id)
          requested_item = sr.requested_catalog_items.last

          # Stub public API scenario
          allow(Current).to receive(:private_api?).and_return(false)

          # Setup multiple file uploads
          local_file1 = fixture_file_upload('attachment.txt', 'text/plain', :binary)
          local_file2 = fixture_file_upload('attachment.txt', 'text/plain', :binary)
          @request.env['CONTENT_TYPE'] = 'multipart/form-data'

          put(:update, construct_params({ ticket_id: sr_display_id, id: requested_item.id },
                                        { custom_fields: { field.api_name => [local_file1, local_file2] } }))

          expect(response).to have_http_status(:ok)
          # Verify attachments were saved
          requested_item.reload
          saved_attachments = requested_item.field_attachments.where(parent_type: field.column_name)
          expect(saved_attachments.count).to eq(2)
        end
      end
    end
    def build_signer(order: 0)
      {
        name: Faker::Name.name,
        id: Faker::Number.number(digits: 5).to_i,
        x: Faker::Number.number(digits: 5).to_i,
        y: Faker::Number.number(digits: 5).to_i,
        height: Faker::Number.number(digits: 4).to_i,
        width: Faker::Number.number(digits: 4).to_i,
        order: order,
        page: Faker::Number.number(digits: 5).to_i
      }
    end

    describe '#get_requested_item_value' do

      before(:each) do
        category = create_service_category
        new_service_item = create_service_item(category.id, {})
        field = get_field({type: :nested_field, level0_field_name: :cat1, level1_field_name: :cat2, level2_field_name: :cat3})
        field['choices'][0]['value'] = 'M &amp; H'
        new_service_item.fields = [field]
        new_service_item.save!
        @sr_display_id = create_service_request(item_id: new_service_item.id)
        sr = get_ticket(@sr_display_id)
        @requested_item = sr.requested_catalog_items.last
        field = new_service_item.fields.first
        requested_item_value = @requested_item.requested_item_value
        requested_item_value.send("#{field.column_name}=", field.choices.first.value)
        requested_item_value.save!
      end

      it 'should return without ampersend if public api' do
        get :index, params: controller_params(ticket_id: @sr_display_id)[:params]
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['requested_items'][0]['custom_fields']['cat1']).to be_eql('M & H')
      end

      it 'should return with ampersend if private api' do
        stub_private_api
        get(:show, controller_params(ticket_id: (@sr_display_id), id: @requested_item.id, view: 'more_info'))
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['requested_item']['custom_fields']['cat1']).to be_eql('M &amp; H')
      end

      it 'should check default sorting order for public api' do
        add_service_request(@ticket_id)
        item1 = @ticket.requested_catalog_items.first
        item2 = @ticket.requested_catalog_items.last
        item2.build_requested_item_value
        item2.created_at = item1.created_at + 5.seconds
        item2.save && item2.reload
        items = @ticket.requested_catalog_items
        allow_any_instance_of(Ticket::RequestedItemsController).to receive_message_chain(:scoper, :unscope, :preload).and_return(items)
        allow(items).to receive(:order).with({created_at: :desc}).and_call_original
        get(:index, controller_params(ticket_id: @ticket_id))
        expect(response.status).to eq(200)
        result = JSON.parse(response.body)['requested_items']
        expect(result.size).to eq(2)
        expect(result.first['created_at']).to eq(item2.created_at.utc.iso8601)
        expect(items).to have_received(:order).with({created_at: :desc})
      end
    end

    context 'loaner requested item cases when the itam_powered_from_device42 flag is enabled' do
      before(:each) do
        stub_private_api
        Account.current.enable_itam_powered_from_device42!
        Account.current.features.hardware_asset_management.create
        User.first.make_current
        @device_id = rand(20..30)
        config_items_response = { devices: [{name: 'test-device', device_id: @device_id, usage_type: Catalog::ItemConstants::ITEM_TYPE_BY_KEY[2].to_s }], resources: [], assets: [], businessapps: [] }
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: config_items_response.to_json))
        @category = create_service_category
        @new_service_item = create_service_item(@category.id, { item_type: 2, ci_type_id: 1, product_id: 1, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] } )
        @params = { item_id: @new_service_item.id, location_id: Account.current.cmdb_locations.last.id, from_date: (Time.zone.now.beginning_of_hour + 1.day).iso8601, to_date: (Time.zone.now.beginning_of_hour + 2.days).iso8601, avail_asset: @device_id }
        @ticket = get_ticket
        @ticket.device42_cmdb_requests.create(item_id: 2, item_type: rand(1..10))
      end

      after(:all) do
        Account.current.clear_itam_powered_from_device42!
        Account.current.features.hardware_asset_management.destroy
      end

      it('should create a loaner requested item for a device') do
        post(:create, construct_params({ ticket_id: @ticket.display_id }, @params))
        assert_response(200)
        expect(@ticket.cmdb_requests.reload.size.zero?).to(eq(true))
        device42_cmdb_requests = @ticket.requested_catalog_items.reload.first.device42_cmdb_requests
        expect(device42_cmdb_requests.size).to eq(1)
        expect(device42_cmdb_requests.first.item_id).to eq(@device_id)
      end

      it 'should load all requested items in index page' do
        plan_name = @account.plan_name.to_s.camelcase.to_sym
        Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
        allow_any_instance_of(Ticket::RequestedItemsController).to(receive(:ember_source?).and_return(true))
        sr_display_id, _requested_item_id = create_loaned_sr(@new_service_item.id, '2021-02-11T05:30:00Z', '2021-02-15T05:30:00Z')
        get :index, params: controller_params(ticket_id: sr_display_id)[:params]
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['requested_items'].size).to be_eql(1)
        expect(JSON.parse(response.body)['meta']).to eq({e_signature_limit_reached: false}.as_json)
      end

      it('Public API: should create a loaner requested item for a device') do
        stub_public_api
        post(:create, construct_params({ ticket_id: @ticket.display_id }, @params))
        assert_response(200)
        expect(@ticket.cmdb_requests.reload.size.zero?).to(eq(true))
        device42_cmdb_requests = @ticket.requested_catalog_items.reload.first.device42_cmdb_requests
        expect(device42_cmdb_requests.size).to eq(1)
        expect(device42_cmdb_requests.first.item_id).to eq(@device_id)
      end
    end

    context 'Public API for add new service Item to SR' do

      before(:each) do
        stub_public_api
      end

      it('Creating an requested item invalid item id') do
        params = { item_id: 'xyz', quantity: 2 }
        post(:create, construct_params({ ticket_id: (@ticket_id) }, params))
        assert_response(400)
      end

      it('Adding requested item with an invalid req lookup field') do
        @category = create_service_category
        new_service_item = create_service_item_with_requester_lookup_fields(@category.id)
        new_service_item.quantity_visibility = true
        new_service_item.save!
        c_fields_hash = invalid_cf_values(new_service_item)
        params = { item_id: new_service_item.id, quantity: 2, custom_fields: c_fields_hash }
        post(:create, construct_params({ ticket_id: (@ticket_id) }, params))
        assert_response(400)
      end

      it('Create requested item') do
        @category = create_service_category
        new_service_item = create_service_item(@category.id)
        new_service_item.quantity_visibility = true
        new_service_item.save!
        params = { item_id: new_service_item.id, quantity: 3 }
        post(:create, construct_params({ ticket_id: (@ticket_id) }, params))
        assert_response(200)
      end

      it('Allow adding requested item with approval business rules') do
        begin
          allow_any_instance_of(Account).to(receive(:br_system_action_enabled?).and_return(true))
          br_create_options = { module_type: 1, rule_data: ({ form_type: 3, user_type: 1, action_data: ({ action: ([{ name: ([BusinessRules::Constants::ADD_SERVICE_ITEM]), property: 'show' }]) }), condition_data: ({ all: nil }) }) }
          rule = create_business_rule(br_create_options)
          ticket = Helpdesk::Ticket.find_by(display_id: (@ticket_id))
          test_agent = add_test_agent
          create_service_request_approval(approvable: ticket, member_id: test_agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
          category = create_service_category
          new_service_item = create_service_item(category.id)
          new_service_item.quantity_visibility = true
          new_service_item.save!
          params = { item_id: new_service_item.id, quantity: 3 }
          post(:create, construct_params({ ticket_id: (@ticket_id) }, params))
          assert_response(200)
        ensure
          rule.destroy
        end
      end

      it('Restrict adding requested item with approval business rules') do
        begin
          allow_any_instance_of(Account).to(receive(:br_system_action_enabled?).and_return(true))
          br_create_options = { module_type: 1, flags: 13, rule_data: ({ form_type: 3, user_type: 1, rule_type: 3, action_data: ({ action: ([{ name: ([BusinessRules::Constants::ADD_SERVICE_ITEM]), property: 'disable' }]) }), condition_data: ({ all: nil }) }) }
          rule = create_business_rule(br_create_options)
          category = create_service_category
          new_service_item = create_service_item(category.id)
          new_service_item.quantity_visibility = true
          new_service_item.save!
          params = { item_id: new_service_item.id, quantity: 3 }
          post(:create, construct_params({ ticket_id: (@ticket_id) }, params))
          assert_response(400)
        ensure
          rule.destroy
        end
      end

      it('Creating loaner requested item with non loaner requested item present') do
        @category = create_service_category
        new_service_item = create_service_item(@category.id, item_type: 2)
        location_id = Account.current.cmdb_locations.last.id
        params = { item_id: new_service_item.id, location_id: location_id, from_date: (Time.zone.now.beginning_of_hour + 1.day).iso8601, to_date: (Time.zone.now.beginning_of_hour + 2.days).iso8601 }
        post(:create, construct_params({ ticket_id: (@ticket_id) }, params))
        assert_response(400)
      end

      it('Creating loaner requested item with loaner requested item present') do
        @category = create_service_category
        new_service_item = create_service_item(@category.id, item_type: 2)
        location_id = Account.current.cmdb_locations.last.id
        ticket_id = create_service_request(item_id: create_service_item(@category.id, item_type: 2).id)
        params = { item_id: new_service_item.id, location_id: location_id, from_date: (Time.zone.now.beginning_of_hour + 1.day).iso8601, to_date: (Time.zone.now.beginning_of_hour + 2.days).iso8601 }
        post(:create, construct_params({ ticket_id: ticket_id }, params))
        assert_response(403)
      end

      it('Creating loaner requested item without requested item present') do
        @category = create_service_category
        config_item = create_config_item(ci_type_id: @account.ci_types.hardware.id, usage_type: Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key('loaner'))
        new_service_item = create_service_item(@category.id, item_type: 2, ci_type_id: @account.ci_types.hardware.id, product_id: config_item.product_id)
        location_id = Account.current.cmdb_locations.last.id
        params = { item_id: new_service_item.id, location_id: location_id, from_date: (Time.zone.now.beginning_of_hour + 1.day).iso8601, to_date: (Time.zone.now.beginning_of_hour + 2.days).iso8601, avail_asset: config_item.id }
        ticket = get_ticket
        ticket.update(cmdb_requests_attributes: { 'item_ids' => [@account.config_items.first.id] })
        post(:create, construct_params({ ticket_id: ticket.display_id }, params))
        assert_response(200)
        expect(ticket.cmdb_requests.reload.size.zero?).to(eq(true))
        expect(1).to(eq(ticket.requested_catalog_items.reload.first.cmdb_requests.size))
      end

      it('Creating loaner requested item without requested item present, but with invalid dates') do
        @category = create_service_category
        new_service_item = create_service_item(@category.id, item_type: 2)
        location_id = Account.current.cmdb_locations.last.id
        params = { item_id: new_service_item.id, location_id: location_id, from_date: (Time.zone.now.beginning_of_hour + 2.days).iso8601, to_date: (Time.zone.now.beginning_of_hour + 1.day).iso8601 }
        ticket = get_ticket
        post(:create, construct_params({ ticket_id: ticket.display_id }, params))
        assert_response(400)
      end

      it('Creating loaner requested item without requested item present with invalid asset') do
        @category = create_service_category
        new_service_item = create_service_item(@category.id, item_type: 2)
        location_id = Account.current.cmdb_locations.last.id
        params = { item_id: new_service_item.id, location_id: location_id, from_date: (Time.zone.now.beginning_of_hour + 1.day).iso8601, to_date: (Time.zone.now.beginning_of_hour + 2.days).iso8601, avail_asset: (Account.current.config_items.last.id + 10000) }
        ticket = get_ticket
        post(:create, construct_params({ ticket_id: ticket.display_id }, params))
        assert_response(400)
      end

      it('Creating loaner requested item without requested item present with invalid location id') do
        @category = create_service_category
        new_service_item = create_service_item(@category.id, item_type: 2)
        location_id = (Account.current.cmdb_locations.last.id + 1000)
        params = { item_id: new_service_item.id, location_id: location_id, from_date: (Time.zone.now.beginning_of_hour + 1.day).iso8601, to_date: (Time.zone.now.beginning_of_hour + 2.days).iso8601 }
        ticket = get_ticket
        post(:create, construct_params({ ticket_id: ticket.display_id }, params))
        assert_response(400)
      end

      it 'Adding bundle item to an existing SR should give error' do
        @category = create_service_category
        new_service_item = create_service_item(@category.id)
        new_ticket_id = create_service_request(item_id: new_service_item.id)
        bundle_item = create_bundle_item(@category.id)
        params = { item_id: bundle_item.id }
        post(:create, construct_params({ticket_id: new_ticket_id}, params))
        assert_response(400)
        expect(response.body.include?('invalid_value')).to(eq(true))
      end

      it('Creating a requested item with requester label custom field') do
        @category = create_service_category
        new_service_item = create_service_item_with_custom_fields(@category.id, label_value: ([:requester, :agent, :asset]))
        new_service_item.quantity_visibility = true
        new_service_item.save!
        params = { item_id: new_service_item.id, quantity: 3, custom_fields: ({ requester: 123, agent: 456.78, asset: true }) }
        post(:create, construct_params({ ticket_id: (@ticket_id) }, params))
        assert_response(200)
      end

      it('Creating requested item racing wf') do
        @category = create_service_category
        new_service_item = create_service_item(@category.id)
        new_service_item.quantity_visibility = true
        new_service_item.save!
        ticket = Account.current.tickets.find_by(display_id: (@ticket_id))
        ticket.reports_hash[:total_qty_requested] = 3
        ticket.save(validate: false)
        params = { item_id: new_service_item.id, quantity: 3 }
        post(:create, construct_params({ ticket_id: (@ticket_id) }, params))
        expect(params[:quantity]).to(eq(ticket.reports_hash[:total_qty_requested]))
        assert_response(200)
      end

      it('Disable custom field using business rule create') do
        @category = create_service_category
        new_br_item = create_service_item_with_custom_fields(@category.id, required: true, label_value: ([:br_number, :br_decimal, :br_checkbox]))
        decimal_field = new_br_item.fields.detect { |f| f.label.eql?('br_decimal') }
        checkbox_field = new_br_item.fields.detect { |f| f.label.eql?('br_checkbox') }
        br_create_options = { module_type: 2, item_id: new_br_item.id, rule_data: ({ form_type: 3, user_type: 3, action_data: ({ action: ([{ name: ([decimal_field.name, checkbox_field.name]), property: 'disable' }]) }), condition_data: ({ all: nil }) }) }
        rule = create_business_rule(br_create_options)
        sr_display_id = create_service_request(item_id: new_br_item.id)
        params = { item_id: new_br_item.id, custom_fields: ({ br_number: 123, br_decimal: 256.78, br_checkbox: true }) }
        post(:create, construct_params({ ticket_id: sr_display_id }, params))
        assert_response(400)
        expect(response.body.include?('Business Rules Violated')).to(eq(true))
        new_br_item.destroy
        rule.destroy
      end

      it('Mandate custom field using business rule create') do
        @category = create_service_category
        new_br_item = create_service_item_with_custom_fields(@category.id, label_value: ([:br_number, :br_decimal, :br_checkbox]))
        number_field = new_br_item.fields.detect { |f| f.label.eql?('br_number') }
        br_create_options = { module_type: 2, item_id: new_br_item.id, rule_data: ({ form_type: 3, user_type: 3, action_data: ({ action: ([{ name: ([number_field.name]), property: 'mandate' }]) }), condition_data: ({ all: nil }) }) }
        rule = create_business_rule(br_create_options)
        sr_display_id = create_service_request(item_id: new_br_item.id)
        params = { item_id: new_br_item.id, custom_fields: ({ br_decimal: 256.78 }) }
        post(:create, construct_params({ ticket_id: sr_display_id }, params))
        assert_response(400)
        expect(response.body.include?('Business Rules Violated')).to(eq(true))
        new_br_item.destroy
        rule.destroy
      end

      # it('Unmandate custom field using business rule create') do
      #   @category = create_service_category
      #   new_br_item = create_service_item_with_custom_fields(@category.id, required: true, label_value: ([:br_number, :br_decimal, :br_checkbox]))
      #   decimal_field = new_br_item.fields.detect { |f| f.label.eql?('br_decimal') }
      #   checkbox_field = new_br_item.fields.detect { |f| f.label.eql?('br_checkbox') }
      #   br_create_options = { module_type: 2, item_id: new_br_item.id, rule_data: { form_type: 3, user_type: 3, action_data: { action: [{ name: [decimal_field.name, checkbox_field.name], property: 'unmandate' }] }, condition_data: { all: nil } } }
      #   rule = create_business_rule(br_create_options)
      #   sr_display_id = create_service_request(item_id: new_br_item.id)
      #   params = { item_id: new_br_item.id, custom_fields: { br_number: 123 } }
      #   post(:create, construct_params({ ticket_id: sr_display_id }, params))
      #   assert_response(200)
      #   expect(JSON.parse(response.body).key?('requested_item')).to(eq(true))
      #   new_br_item.destroy
      #   rule.destroy
      # end

      it('Should throw access denied when user does not have permission to create SR') do
        allow_any_instance_of(Support::Catalog::Items::Access).to receive(:item_not_visible?).and_return(true)
        params = { item_id: @item.id, quantity: 3 }
        post(:create, construct_params({ ticket_id: @ticket_id }, params))
        assert_response(403)
      end

      it('Should throw error when adding a requested item to a ticket in approval requested or approved status') do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:approval_requested_or_approved?).and_return(true)
        params = { item_id: @item.id, quantity: 3 }
        post(:create, construct_params({ ticket_id: @ticket_id }, params))
        expect(JSON.parse(response.body)['code']).to be_eql('access_denied')
        assert_response(403)
      end

      it('Access denied when approval requested is true') do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:approval_requested_or_approved?).and_return(true)
        params = { item_id: @item.id, quantity: 3 }
        post(:create, construct_params({ ticket_id: @ticket_id }, params))
        assert_response(403)
      end

      it('Create requested item with attachment') do
        allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
        allow_any_instance_of(Ticket::RequestedItemsController).to receive(:attachment_ids?).and_return(true)
        attachment = build_attachment
        @category = create_service_category
        new_service_item = create_service_item(@category.id)
        new_service_item.attachment_visibility = true
        new_service_item.quantity_visibility = true
        new_service_item.save!
        params = { item_id: new_service_item.id, quantity: 3, attachments: [attachment.id], cloud_attachments: [{ name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive' }] }
        post(:create, construct_params({ ticket_id: @ticket_id }, params))
        assert_response(200)
      end

      # it('should get ESIGN_LIMIT_REACHED status') do
      #   stub_public_api
      #   plan_name = @account.plan_name.to_s.camelcase.to_sym
      #   Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name], 0)
      #   Metering::Helper.metering_method(:e_signature, :update_trans_count, :e_signature_used_transaction_count, 0, 0)
      #   Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name].times do
      #     Metering::Helper.metering_method(:e_signature, :e_signature_increment_count)
      #   end
      #   doc_template_configs = {
      #     signature_info: [build_signer(order: 0)]
      #   }
      #   configs = {
      #     auto_gen_document: true,
      #     subject: 'Request for {{requested_for}} : {{item.name}}',
      #     doc_field_mapping: {
      #       '{{current.date}}' => '{{ticket.custom_date}}',
      #       '{{bank_address}}' => 'Bank Name'
      #     },
      #     signature_list: [
      #       { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
      #     ]
      #   }
      #   @category = create_service_category
      #   new_service_item = create_service_item_with_custom_fields(@category.id, label_value: ([:requester, :agent, :asset]), item_type: Catalog::ItemConstants::ITEM_TYPE[:document], configs: configs)
      #   new_service_item.quantity_visibility = true
      #   new_service_item.save!
      #   params = { item_id: new_service_item.id, quantity: 3, custom_fields: ({ requester: 123, agent: 456.78, asset: true }) }
      #   post(:create, construct_params({ ticket_id: (@ticket_id) }, params))
      #   assert_response(200)
      # end
    end

    describe 'unit: check_privilege guard behavior' do
      before do
        stub_private_api
      end

      it 'returns true and calls load_parent_object when index? and sharer_access? are true' do
        allow(controller).to receive(:index?).and_return(true)
        allow(controller).to receive(:show?).and_return(false)
        allow(controller).to receive(:action).and_return(:index)
        allow(controller).to receive(:sharer_access?).and_return(true)
        expect(controller).to receive(:load_parent_object).and_return(true)
        expect(controller.send(:check_privilege)).to be(true)
      end

      it 'returns true and calls load_parent_object when show? and sharer_access? are true' do
        allow(controller).to receive(:index?).and_return(false)
        allow(controller).to receive(:show?).and_return(true)
        allow(controller).to receive(:action).and_return(:show)
        allow(controller).to receive(:sharer_access?).and_return(true)
        expect(controller).to receive(:load_parent_object).and_return(true)
        expect(controller.send(:check_privilege)).to be(true)
      end

      it 'returns true and calls load_parent_object when action is :custom_attachment_fields and sharer_access? is true' do
        allow(controller).to receive(:index?).and_return(false)
        allow(controller).to receive(:show?).and_return(false)
        allow(controller).to receive(:action).and_return(:custom_attachment_fields)
        allow(controller).to receive(:sharer_access?).and_return(true)
        expect(controller).to receive(:load_parent_object).and_return(true)
        expect(controller.send(:check_privilege)).to be(true)
      end
    end

    describe '#validate_sr_with_br_exclusion' do
      let(:errors_double) { double('errors', any?: false) }
      let(:validator_double) do
        double(
          'requested_item_validator',
          item_field_name_error: item_field_name_error,
          errors: errors_double,
          error_options: {}
        )
      end
      let(:item_id) { '1' }
      let(:custom_validation_error) { { error_key: :cf_quantity, error_value: :custom_validation, field_name: 'Quantity' } }
      let(:missing_field_error) { { error_key: :cf_name, error_value: :missing_field, field_name: 'Name' } }
      let(:field_exclusions) { { item_id => %w[Quantity Name] } }

      before do
        controller.instance_variable_set(:@is_valid, false)
        controller.instance_variable_set(:@requested_item_validator, validator_double)
        allow(controller).to receive(:service_request_field_unmandate_list).and_return(field_exclusions)
        allow(controller).to receive(:br_exclusion_list).and_return(field_exclusions)
        allow(controller).to receive(:render_errors)
      end

      context 'when custom_validation_error_overridden_by_business_rules? is true' do
        let(:item_field_name_error) { { item_id => [custom_validation_error] } }

        it 'calls errors.delete(error_key, :custom_validation) to remove only custom_validation errors for that key' do
          allow(controller).to receive(:custom_validation_error_overridden_by_business_rules?).with(anything, custom_validation_error, item_id).and_return(true)
          allow(errors_double).to receive(:delete)

          controller.send(:validate_sr_with_br_exclusion)

          expect(errors_double).to have_received(:delete).with(:cf_quantity, :custom_validation)
        end
      end

      context 'when missing_field/blank error is overridden by business rules' do
        let(:item_field_name_error) { { item_id => [missing_field_error] } }

        it 'calls errors.delete(error_key) to remove missing_field errors for that key' do
          allow(controller).to receive(:custom_validation_error_overridden_by_business_rules?).with(anything, missing_field_error, item_id).and_return(false)
          allow(errors_double).to receive(:delete)

          controller.send(:validate_sr_with_br_exclusion)

          expect(errors_double).to have_received(:delete).with(:cf_name)
        end
      end
    end

    private

    def create_new_service_request(options = {})
      service_request = FactoryBot.build(:ticket)
      service_request.ticket_type = 'Service Request'
      service_request.requester_id = options[:requester_id] || User.first.id
      service_request.display_id = nil
      service_request.status = options[:status] if options[:status]
      service_request.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      service_request.save!
      service_request
    end
  end
end
