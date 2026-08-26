# frozen_string_literal: true
require Rails.root.join('components/ticket/spec/spec_helper.rb')

module Ticket
  module Channel
    module Freshdesk
      RSpec.describe ConversationsController, type: :controller, v2_controller: true do
        routes { Ticket::Engine.routes }
        include(::FdIntegrationHelper)
        include ControllerTestHelper
        before do
          setup
          stub_private_api
          @ticket = Helpdesk::Ticket.last
          @ticket_req = Faker::Internet.email
          @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
          @controller.request.headers['run-as-user'] = @ticket_req
          @controller.request.headers['Accept-Language'] = 'en'
        end
        def request_params
          { version: '_', format: :json }
        end
        def wrap_cname(params)
          { conversation: params }
        end
        it('show ticket conversations') do
          allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
          get(:ticket_conversations, controller_params(id: @ticket.display_id))
          assert_response(200)
        end
        it('should not show the ticket conversations if the JWT token is not present') do
          @controller.request.env['HTTP_AUTHORIZATION'] = ''
          get(:ticket_conversations, controller_params(id: @ticket.display_id))
          assert_response(401)
        end
        it('should not show the ticket conversations if JWT token has different domain') do
          @controller.request.env['HTTP_AUTHORIZATION'] = auth_token("#{SecureRandom.hex(4)}.freshservice.com")
          get(:ticket_conversations, controller_params(id: @ticket.display_id))
          assert_response(401)
        end
        it 'should throw 404 on getting ticket conversations when ticket is not found' do
          get :ticket_conversations, controller_params(id: '')
          assert_response(404)
        end
        it('show ticket conversations private') do
          allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
          get(:ticket_conversations, controller_params(id: @ticket.display_id, private: true))
          assert_response(200)
        end
        it('show ticket conversations if current_action is false') do
          allow_any_instance_of(Ticket::Channel::Freshdesk::ConversationsController).to(receive(:current_action?).and_return(false))
          get(:ticket_conversations, controller_params(id: @ticket.display_id, private: true))
          assert_response(200)
        end
        it('ticket conversations with ConversationFilterValidation is false') do
          allow_any_instance_of(::Freshdesk::ConversationFilterValidation).to(receive(:valid?).and_return(false))
          get(:ticket_conversations, controller_params(id: @ticket.display_id, private: true))
          assert_response(500)
        end
        it('show ticket conversations without render options') do
          allow_any_instance_of(Ticket::Channel::Freshdesk::ConversationsController).to(receive(:set_render_options).and_return({}))
          get(:ticket_conversations, controller_params(id: @ticket.display_id))
          assert_response(200)
          assert_includes(response.body, 'conversations')
        end
        it 'show ticket conversations with render options' do
          allow_any_instance_of(Ticket::Channel::Freshdesk::ConversationsController).to(receive(:create?).and_return(true))
          get(:ticket_conversations, controller_params(id: @ticket.display_id))
          assert_response(201)
          assert_includes(response.body, 'ticket_conversation')
        end
        it 'create note with attachments' do
          body = Faker::Lorem.paragraph
          file_name = 'image.gif'
          test_file = ActionDispatch::Http::UploadedFile.new(filename: +file_name, tempfile: File.new("#{Rails.root}/spec/fixtures/files/#{file_name}"))
          params_hash = { body: body, attachments: [test_file] }
          @request.env['CONTENT_TYPE'] = 'multipart/form-data'
          post :create, construct_params({ id: @ticket.display_id, only: [:create] }, params_hash)
          assert_response 201
          result = JSON.parse(response.body)
          added_note = Helpdesk::Note.find(result['ticket_conversation']['id'])
          expect(added_note.attachments.size).to be(1)
        end
        it 'create note with attachments to validate privilege' do
          allow_any_instance_of(User).to receive(:reply_ticket?).and_return(false)
          body = Faker::Lorem.paragraph
          file_name = 'image.gif'
          test_file = ActionDispatch::Http::UploadedFile.new(filename: +file_name, tempfile: File.new("#{Rails.root}/spec/fixtures/files/#{file_name}"))
          params_hash = { body: body, attachments: [test_file] }
          @request.env['CONTENT_TYPE'] = 'multipart/form-data'
          post :create, construct_params({ id: @ticket.display_id, private: false, only: [:create] }, params_hash)
          assert_response 403
        end
        it 'load archive supported actions' do
          controller = Ticket::Channel::Freshdesk::ConversationsController.new
          expect(controller.send(:load_archive_supported_actions)).to eq([:ticket_conversations])
        end
        it 'permit_params' do
          allow_any_instance_of(Ticket::Channel::Freshdesk::ConversationsController).to receive(:action_name).and_return('create')
          controller = Ticket::Channel::Freshdesk::ConversationsController.new
          allow_any_instance_of(Ticket::Channel::Freshdesk::ConversationsController).to receive(:params).and_return(ActionController::Parameters.new('conversation' => {}))
          3.times do
            expect(controller).to receive(:params).and_return(ActionController::Parameters.new(conversation: {}))
          end
          controller.send(:permit_params)
        end
        it 'sanitize_params with attachments' do
          allow_any_instance_of(Ticket::Channel::Freshdesk::ConversationsController).to receive(:action_name).and_return('create')
          controller = Ticket::Channel::Freshdesk::ConversationsController.new
          allow_any_instance_of(Ticket::Channel::Freshdesk::ConversationsController).to receive(:params).and_return(ActionController::Parameters.new('conversation' => { 'attachments' => %w(test1 test2) }))
          controller.send(:sanitize_params)
        end
        it 'sanitize_params without attachments' do
          allow_any_instance_of(Ticket::Channel::Freshdesk::ConversationsController).to receive(:action_name).and_return('create')
          controller = Ticket::Channel::Freshdesk::ConversationsController.new
          allow_any_instance_of(Ticket::Channel::Freshdesk::ConversationsController).to receive(:params).and_return(ActionController::Parameters.new('conversation' => { 'attachments' => [] }))
          controller.send(:sanitize_params)
        end
        it 'build_attachments without attachments' do
          allow_any_instance_of(Ticket::Channel::Freshdesk::ConversationsController).to receive(:action_name).and_return('create')
          controller = Ticket::Channel::Freshdesk::ConversationsController.new
          allow_any_instance_of(Ticket::Channel::Freshdesk::ConversationsController).to receive(:params).and_return(ActionController::Parameters.new('conversation' => {}))
          controller.send(:build_attachments)
        end
        context 'freshdesk_ticket_conversations' do
          before_all do
            @fd_ticket_display_id = 37707917
            @ticket_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
          end
          before(:each) do |example|
            login_as(@ticket_agent)
            if example.metadata[:need_fd_detup]
              application_id = Integrations::Application.find_by(name: 'freshdesk')&.id
              fd_config = { inputs: { fd_domain: 'https://sandeep.freshdesk.com', fd_conversation_visibility: 'REPLIES_AND_PUBLIC_NOTES' } }.with_indifferent_access
              fd_application = FactoryBot.build(:installed_application, application_id: application_id, account_id: @account.id, configs: fd_config)
              fd_application.save
              @fd_application = account.freshdesk_account

              resource = FactoryBot.build(:integrated_resource, installed_application_id: @fd_application.id, account_id: Account.current.id, remote_integratable_id: @fd_ticket_display_id, local_integratable_id: @ticket.id, local_integratable_type: 'Helpdesk::Ticket')
              resource.save
            end
          end
          after(:each) do |example|
            @account.freshdesk_account.destroy if example.metadata[:need_fd_detup]
          end
          def request_params
            { version: '_', format: :json }
          end
          def wrap_cname(params)
            { conversation: params }
          end
          it('get ticket conversations', need_fd_detup: true) do
            req_client = FdIntegrationHelper::Response.new(:body, :status)
            req_client.status = 200
            req_client.body = test_request_response
            allow_any_instance_of(Ticket::Channel::Freshdesk::ConversationsController).to receive(:set_conversation_visibility).and_return('REPLIES_AND_PUBLIC_NOTES')
            allow_any_instance_of(FreshRequest::Client).to(receive(:get).and_return(FreshRequest::Response.new(req_client)))
            allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
            get(:freshdesk_ticket_conversations, controller_params({ id: @fd_ticket_display_id, page: 1, per_page: 3 }, true))
            request_response = JSON.parse(response.body)
            match_json(request_response)
            assert_response 200
            assert request_response.include?('freshdesk_ticket_conversations')
          end
          it('get ticket conversations without conv visibility', need_fd_detup: true) do
            req_client = FdIntegrationHelper::Response.new(:body, :status)
            req_client.status = 200
            req_client.body = test_request_response
            allow_any_instance_of(Ticket::Channel::Freshdesk::ConversationsController).to receive(:set_conversation_visibility).and_return('NONE')
            allow_any_instance_of(FreshRequest::Client).to(receive(:get).and_return(FreshRequest::Response.new(req_client)))
            get(:freshdesk_ticket_conversations, controller_params({ id: @fd_ticket_display_id, page: 1, per_page: 3 }, true))
            request_response = JSON.parse(response.body)
            match_json(request_response)
            assert_response 200
            assert request_response.include?('freshdesk_ticket_conversations')
          end
          it('get ticket conversations error', need_fd_detup: true) do
            req_client = FdIntegrationHelper::Response.new(:body, :status)
            req_client.status = 400
            req_client.body = { message: 'ERROR' }
            allow_any_instance_of(FreshRequest::Client).to(receive(:get).and_return(FreshRequest::Response.new(req_client)))
            controller.instance_variable_set(:@ticket, @ticket)
            allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
            get(:freshdesk_ticket_conversations, controller_params({ id: @fd_ticket_display_id, page: 1, per_page: 3 }, true))

            match_json([bad_request_error_pattern('message', :error_in_fetching_fd_ticket_conversation, code: 'invalid_value')])
          end
          it('get fd ticket info raise exception with fd_account is nil') do
            allow_any_instance_of(Ticket::Channel::Freshdesk::ConversationsController).to receive(:set_conversation_visibility).and_return('NONE')
            allow_any_instance_of(Account).to receive(:freshdesk_account).and_return(nil)
            controller.instance_variable_set(:@ticket, @ticket)
            allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
            get(:freshdesk_ticket_conversations, controller_params({ id: @fd_ticket_display_id, page: 1, per_page: 3 }, true))

            assert_response(400)
            expected_response = JSON.parse('{"description":"Validation failed","errors":[{"field":"message","message":"error_in_fetching_fd_ticket_conversation","code":"operation_not_allowed"}]}')
            request_response = JSON.parse(response.body)
            assert request_response.eql?(expected_response)
          end
          it('get fd ticket info raise exception with config is nil') do
            allow_any_instance_of(Ticket::Channel::Freshdesk::ConversationsController).to receive(:set_conversation_visibility).and_return('NONE')
            allow_any_instance_of(Account).to receive(:freshdesk_account)
            allow_any_instance_of(Account).to receive_message_chain(:configs).and_return(nil)
            controller.instance_variable_set(:@ticket, @ticket)
            allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
            get(:freshdesk_ticket_conversations, controller_params({ id: @fd_ticket_display_id, page: 1, per_page: 3 }, true))

            assert_response(400)
            expected_response = JSON.parse('{"description":"Validation failed","errors":[{"field":"message","message":"error_in_fetching_fd_ticket_conversation","code":"operation_not_allowed"}]}')
            request_response = JSON.parse(response.body)
            assert request_response.eql?(expected_response)
          end
          it('should not get the ticket conversations from freshdesk if the user is not having access without JWT', need_fd_detup: true) do
            @controller.request.env['HTTP_AUTHORIZATION'] = ''
            allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
            get(:freshdesk_ticket_conversations, controller_params({ id: @fd_ticket_display_id, page: 1, per_page: 3 }, true))
            assert_response(403)
          end
          it('should not get the ticket conversations from freshdesk if the user is not having access', need_fd_detup: true) do
            allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
            get(:freshdesk_ticket_conversations, controller_params({ id: @fd_ticket_display_id, page: 1, per_page: 3 }, true))
            assert_response(403)
          end
          it('should throw 404 when the freshdesk ticket id is not present in the integrated resources', need_fd_detup: true) do
            fd_ticket_which_does_not_exist = 123456
            get(:freshdesk_ticket_conversations, controller_params({ id: fd_ticket_which_does_not_exist, page: 1, per_page: 3 }, true))
            assert_response(404)
          end
          it('should throw 404 when the freshdesk ticket id is in the integrated resources but local ticket is not found', need_fd_detup: true) do
            new_fd_ticket_display_id = 89789789
            resource = FactoryBot.build(:integrated_resource, installed_application_id: @fd_application.id, account_id: Account.current.id, remote_integratable_id: new_fd_ticket_display_id, local_integratable_id: 1234567, local_integratable_type: 'Helpdesk::Ticket')
            resource.save
            get(:freshdesk_ticket_conversations, controller_params({ id: new_fd_ticket_display_id, page: 1, per_page: 3 }, true))
            assert_response(404)
          end
        end

        describe '#force_jwt_auth?' do
          context 'when channel_api_jwt_enforced? is true' do
            before do
              allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(true)
            end

            it 'delegates to super (base class behavior)' do
              expect(@controller.safe_send(:force_jwt_auth?)).to eq(false)
            end
          end

          context 'when channel_api_jwt_enforced? is false (legacy flow)' do
            before do
              allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(false)
            end

            it 'forces JWT auth for non-excepted actions' do
              allow(@controller).to receive(:action_name).and_return('non_excepted_action')
              expect(@controller.safe_send(:force_jwt_auth?)).to be true
            end

            it 'does not force JWT auth for excepted actions' do
              excepted_action = ::Freshdesk::Constants::USER_SESSION_ACTIONS.first
              allow(@controller).to receive(:action_name).and_return(excepted_action)
              expect(@controller.safe_send(:force_jwt_auth?)).to be false
            end
          end
        end
      end
    end
  end
end
