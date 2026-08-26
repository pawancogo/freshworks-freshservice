# frozen_string_literal: true

require_relative '../../../../spec_helper'
require Rails.root.join('spec/support/roles_helper.rb')
require Rails.root.join('spec/support/users_helper.rb')
require Rails.root.join('components/cmdb/spec/helpers/cmdb/redis_clear_helper')

RSpec.describe Communication::Ticket::CommunicationsController, type: :controller do
  routes { Communication::Engine.routes }
  before { setup }

  def setup
    super
  end

  before(:each) do
    Sidekiq::Testing.inline! do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      @account.features.major_incident.create
    end

    # Stub S3 requests to prevent WebMock errors
    stub_request(:put, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
    stub_request(:post, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
    stub_request(:get, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})

    # Stub antivirus service requests
    stub_request(:post, %r{mailservice-internal\.email-stag\.com/api/v1/antivirus/scan}).to_return(status: 200, body: '{"has_virus": false}', headers: {})
  end

  include RolesHelper
  include UsersHelper
  include CommunicationHelper
  include CommunicationChannelHelper
  include Communication::RtsEventSender
  include ::Ticket::TicketsTestHelper

  setup :activate_authlogic

  let(:blueprinter) { Communication::CommunicationMessageBlueprint }
  let(:sender) { account.users.first }
  let(:object) do
    Current::MajorIncident.mim_event!
    create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
  end
  let(:params) { communication_params(object, sender).except(:sender_id, :sender_email) }
  let(:public_params) { communication_public_params(object, sender).except(:sender_id, :sender_email) }
  let(:communication) { create_communication(account, object_id: object.display_id) }
  let(:channel) { create_communication_channel(account, communication) }

  before do
    @primary_workspace = Workspace.primary_workspace.make_current
    test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets delete_meeting])
    ws_info = {
      workspace_info: [
        { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: [@group.id], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    log_in(agent)
    @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(agent.single_access_token, 'X')
    allow_any_instance_of(Account).to(receive(:zoom_integration?).and_return(true))
  end

  describe '#create' do
    before { allow_any_instance_of(Communication::Channels::Email::EmailCommunicationService).to receive(:private_api?).and_return(true) }
    before { allow_any_instance_of(Communication::Channels::Email::EmailCommunicationService).to receive(:public_api?).and_return(false) }

    it 'creates a new communication and returns a parsed_response response with status code 201' do
      allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
      allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
      allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
      expect do
        controller_params = params.merge(module_id: params[:object_id], module_type: params[:object_type])
        post :create, params: controller_params, format: :json
      end.to change(Communication::CommunicationMessage, :count).by(1)
      expect(response).to have_http_status(:created)
      expect(parsed_response['communications']).to have_key('sender_email')
      expect(parsed_response['communications']).to have_key('workspace_id')
      expect(parsed_response['communications']['subject']).to eq(params[:subject])
    end

    it 'creates a new communication and returns a parsed_response response with status code 201' do
      allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
      allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
      allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
      expect do
        controller_params = params.merge(module_id: params[:object_id], module_type: params[:object_type], message: nil)
        post :create, params: controller_params, format: :json
      end.to change(Communication::CommunicationMessage, :count).by(1)
      expect(response).to have_http_status(:created)
      expect(parsed_response['communications']).to have_key('sender_email')
      expect(parsed_response['communications']).to have_key('workspace_id')
      expect(parsed_response['communications']['subject']).to eq(params[:subject])
    end

    it 'creates a new communication and returns a parsed_response response with status code 201' do
      allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
      allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
      allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
      expect do
        controller_params = params.merge(module_id: params[:object_id], module_type: params[:object_type])
        post :create, params: controller_params, format: :json
      end.to change(Communication::CommunicationMessage, :count).by(1)
      expect(response).to have_http_status(:created)
      expect(parsed_response['communications']).to have_key('sender_email')
      expect(parsed_response['communications']).to have_key('workspace_id')
      expect(parsed_response['communications']['subject']).to eq(params[:subject])
    end

    it 'creates a new communication and returns a parsed_response response with status code 201' do
      user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
      ContactField.find_by(name: 'description').update(user_field_group_id: user_field_group1.id)
      allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
      allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
      allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
      controller_params = params.merge(module_id: params[:object_id], module_type: params[:object_type], message: '{{ticket.requester.name}}{{ticket.requester.description}}')
      post :create, params: controller_params, format: :json
      expect(flash[:error]).to be_nil
    end

    context 'module object validation' do
      let(:deleted_ticket) do
        Current::MajorIncident.mim_event!
        create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, status: 2, deleted: true)
      end
      let(:deleted_ticket_params) { communication_params(deleted_ticket, sender).except(:sender_id, :sender_email) }

      it 'returns bad request when ticket_type is deleted' do
        controller_params = params.merge(module_id: deleted_ticket_params[:object_id], module_type: deleted_ticket_params[:object_type])
        post :create, params: controller_params, format: :json
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [ { 'field' => 'ticket', 'message' => "You can't perform this action on a deleted ticket", 'code' => 'invalid_value'}]})
      end

      let(:incident) do
        Current::MajorIncident.mim_event!
        create_ticket(ticket_type: TicketConstants::INCIDENT)
      end
      let(:incident_params) { communication_params(incident, sender).except(:sender_id, :sender_email) }

      it 'returns bad request when ticket_type is incident for email' do
        controller_params = params.merge(module_id: incident_params[:object_id], module_type: incident_params[:object_type])
        post :create, params: controller_params, format: :json
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [ { 'field' => 'ticket', 'message' => 'Ticket is not of major incident type', 'code' => 'invalid_value'}]})
      end

      it 'returns bad request when module type is not tickets' do
        controller = Communication::Ticket::CommunicationsController.new
        controller.params = ActionController::Parameters.new(module_type: Faker::Lorem.word)
        expect(controller).to receive(:render_errors).with({ module_type: 'Not a valid module type' })
        controller.send(:validate_module_object)
      end

      it 'renders error for invalid channel_type' do
        controller = Communication::Ticket::CommunicationsController.new
        controller.params = ActionController::Parameters.new(module_type: Communication::Constants::TICKETS_MODULE_TYPE)
        controller.instance_variable_set(:@module_object, double(deleted?: false))
        controller.instance_variable_set(:@channel_type, Faker::Lorem.word)
        result = controller.send(:validate_module_object)
        expect(result).to be_nil
      end
    end

    context 'when public_api? is true' do
      before { allow(controller).to receive(:private_api?).and_return(false) }
      before { allow(controller).to receive(:public_api?).and_return(true) }
      before { allow_any_instance_of(Communication::Channels::Email::EmailCommunicationService).to receive(:private_api?).and_return(false) }
      before { allow_any_instance_of(Communication::Channels::Email::EmailCommunicationService).to receive(:public_api?).and_return(true) }

      let(:mock_zoom_response) do
        instance_double('ZoomHandlerResponse',
                        success?: true,
                        item: { message: 'Zoom meeting created' },
                        status: :created
        )
      end
      let(:sr_ticket) do
        Current::MajorIncident.mim_event!
        create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST)
      end
      let(:sr_ticket_params) { communication_params(sr_ticket, sender).except(:sender_id, :sender_email) }

      it 'returns bad request with channels key in the payload' do
        controller_params = params.merge(module_id: params[:object_id], module_type: params[:object_type], type: 'email')
        post :create, params: controller_params, format: :json
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [ { 'field' => 'channels', 'message' => 'invalid payload', 'code' => 'invalid_value'}]})
      end

      it 'returns bad request when ticket_type is service request for zoom' do
        controller_params = {}.merge(module_id: sr_ticket_params[:object_id], module_type: sr_ticket_params[:object_type], type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE)
        post :create, params: controller_params, format: :json
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [ { 'field' => 'ticket', 'message' => 'Ticket is not of incident or major incident type', 'code' => 'invalid_value'}]})
      end

      it 'returns success with correct payload for zoom channel type' do
        allow(Communication::Channels::Zoom::CreateMeetingService).to receive(:new).and_return(double(call: mock_zoom_response))
        controller_params = {}.merge(module_id: public_params[:object_id], module_type: public_params[:object_type], type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE)
        post :create, params: controller_params, format: :json
        expect(response).to have_http_status(:created)
      end

      it 'renders error for invalid channel_type' do
        controller = Communication::Ticket::CommunicationsController.new
        result = controller.send(:transform_payload)
        expect(result).to eq(nil)
      end

      it 'renders error when :type is missing (nil) in params[cname] for zoom channel' do
        controller = Communication::Ticket::CommunicationsController.new
        controller.instance_variable_set(:@channel_type, Communication::ZoomConstants::ZOOM_CHANNEL_TYPE)
        allow(controller).to receive(:cname).and_return(:communication)
        allow(controller).to receive(:params).and_return({ communication: {} })
        expect(controller).to receive(:render_errors).with({ channels: 'invalid payload' })
        controller.send(:transform_payload)
      end

      it 'renders error when :type is missing (nil) in empty params[cname] for zoom channel' do
        controller = Communication::Ticket::CommunicationsController.new
        controller.instance_variable_set(:@channel_type, Communication::ZoomConstants::ZOOM_CHANNEL_TYPE)
        allow(controller).to receive(:cname).and_return(:communication)
        allow(controller).to receive(:params).and_return({})
        expect(controller).to receive(:render_errors).with({ channels: 'invalid payload' })
        controller.send(:transform_payload)
      end

      it 'returns nil when params[cname] is nil in determine_channel_type' do
        allow(controller).to receive(:params).and_return({})
        allow(controller).to receive(:cname).and_return(:communication)
        allow(controller).to receive(:action_name).and_return('create')
        expect(controller.send(:determine_channel_type)).to be_nil
      end

      it 'creates a new communication and returns a parsed_response response with status code 201' do
        allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
        allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
        allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
        controller_params = public_params.merge(module_id: public_params[:object_id], module_type: public_params[:object_type], type: 'email')
        post :create, params: controller_params, format: :json
        expect(response).to have_http_status(:created)
        expect(parsed_response['communication']).not_to have_key('sender_email')
        expect(parsed_response['communication']).not_to have_key('workspace_id')
        expect(parsed_response['communication']['meta_info']['subject']).to eq(public_params[:subject])
      end

      it 'creates a new communication with empty notifiers and returns a parsed_response response with status code 201' do
        allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
        allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
        allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
        public_params[:notifiers] = []
        controller_params = public_params.merge(module_id: public_params[:object_id], module_type: public_params[:object_type], type: 'email')
        post :create, params: controller_params, format: :json
        expect(response).to have_http_status(:created)
        expect(parsed_response['communication']).not_to have_key('sender_email')
        expect(parsed_response['communication']).not_to have_key('workspace_id')
        expect(parsed_response['communication']['notifiers']).to eq([])
      end

      context 'with JSON notifiers in multipart form-data' do
        before do
          @request.env['CONTENT_TYPE'] = 'multipart/form-data'
          allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
          allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
          allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
          # Add WebMock stub for antivirus service
          WebMock.stub_request(:post, %r{.*api/antivirus/scan.*}).to_return(status: 200, body: '{"status": "clean"}')
        end

        it 'parses valid JSON notifiers string' do
          valid_notifiers_json = '[{"type":5,"address":"user@example.com"},{"type":3,"id":3}]'
          controller_params = public_params.merge(
            module_id: public_params[:object_id],
            module_type: public_params[:object_type],
            type: 'email',
            notifiers: valid_notifiers_json
          )

          expect do
            post :create, params: controller_params, format: :json
          end.to change(Communication::CommunicationMessage, :count).by(1)

          expect(response).to have_http_status(:created)
        end

        it 'parses single notifier JSON string' do
          single_notifier_json = '{"type":5,"address":"user@example.com"}'
          controller_params = public_params.merge(
            module_id: public_params[:object_id],
            module_type: public_params[:object_type],
            type: 'email',
            notifiers: single_notifier_json
          )

          expect do
            post :create, params: controller_params, format: :json
          end.to change(Communication::CommunicationMessage, :count).by(1)

          expect(response).to have_http_status(:created)
        end

        it 'combines multipart attachments with JSON notifiers' do
          attachment_file = fixture_file_upload('attachment.txt', 'text/plain', :binary)
          valid_notifiers_json = '[{"type":5,"address":"user@example.com"}]'
          controller_params = public_params.merge(
            module_id: public_params[:object_id],
            module_type: public_params[:object_type],
            type: 'email',
            attachments: [attachment_file],
            notifiers: valid_notifiers_json
          )

          expect do
            post :create, params: controller_params, format: :json
          end.to change(Communication::CommunicationMessage, :count).by(1)

          expect(response).to have_http_status(:created)
        end
      end

      context 'when not multipart form-data' do
        it 'does not parse JSON notifiers for regular JSON requests' do
          allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
          allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
          allow(CloudAdapter::Storage).to receive(:store).and_return(nil)

          controller_params = public_params.merge(
            module_id: public_params[:object_id],
            module_type: public_params[:object_type],
            type: 'email',
            notifiers: '[{"type":5,"address":"user@example.com"}]'
          )

          expect do
            post :create, params: controller_params, format: :json
          end.to change(Communication::CommunicationMessage, :count).by(1)

          expect(response).to have_http_status(:created)
        end

        it 'rejects JSON requests with attachments' do
          controller_params = public_params.merge(
            module_id: public_params[:object_id],
            module_type: public_params[:object_type],
            type: 'email',
            attachments: [{ name: 'test.txt', content: 'test content' }]
          )

          post :create, params: controller_params, format: :json
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response).to eq({
            'description' => 'Validation failed',
            'errors' => [
              {
                'field' => 'attachments',
                'message' => 'Attachments are only supported with multipart/form-data content type',
                'code' => 'invalid_value'
              }
            ]
          })
        end

        it 'rejects JSON requests with single attachment object' do
          controller_params = public_params.merge(
            module_id: public_params[:object_id],
            module_type: public_params[:object_type],
            type: 'email',
            attachments: { name: 'test.txt', content: 'test content' }
          )

          post :create, params: controller_params, format: :json
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors'][0]['message']).to eq(
            'Attachments are only supported with multipart/form-data content type'
          )
        end

        it 'allows JSON requests with empty attachments array' do
          allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
          allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
          allow(CloudAdapter::Storage).to receive(:store).and_return(nil)

          controller_params = public_params.merge(
            module_id: public_params[:object_id],
            module_type: public_params[:object_type],
            type: 'email',
            attachments: []
          )

          expect do
            post :create, params: controller_params, format: :json
          end.to change(Communication::CommunicationMessage, :count).by(1)

          expect(response).to have_http_status(:created)
        end

        it 'allows JSON requests with nil attachments' do
          allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
          allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
          allow(CloudAdapter::Storage).to receive(:store).and_return(nil)

          controller_params = public_params.merge(
            module_id: public_params[:object_id],
            module_type: public_params[:object_type],
            type: 'email',
            attachments: nil
          )

          expect do
            post :create, params: controller_params, format: :json
          end.to change(Communication::CommunicationMessage, :count).by(1)

          expect(response).to have_http_status(:created)
        end

        it 'allows JSON requests with both notifiers and no attachments' do
          allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
          allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
          allow(CloudAdapter::Storage).to receive(:store).and_return(nil)

          controller_params = public_params.merge(
            module_id: public_params[:object_id],
            module_type: public_params[:object_type],
            type: 'email',
            notifiers: '[{"type":5,"address":"user@example.com"}]'
          )

          expect do
            post :create, params: controller_params, format: :json
          end.to change(Communication::CommunicationMessage, :count).by(1)

          expect(response).to have_http_status(:created)
        end
      end

      context 'comprehensive attachment validation scenarios' do
        context 'with multipart form-data (positive scenarios)' do
          before do
            @request.env['CONTENT_TYPE'] = 'multipart/form-data'
            allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
            allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
            allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
            WebMock.stub_request(:post, %r{.*api/antivirus/scan.*}).to_return(status: 200, body: '{"status": "clean"}')
          end

          it 'processes multipart requests with single attachment successfully' do
            attachment_file = fixture_file_upload('attachment.txt', 'text/plain', :binary)
            controller_params = public_params.except(:notifiers).merge(
              module_id: public_params[:object_id],
              module_type: public_params[:object_type],
              type: 'email',
              attachments: attachment_file
            )

            expect do
              post :create, params: controller_params, format: :json
            end.to change(Communication::CommunicationMessage, :count).by(1)

            expect(response).to have_http_status(:created)
          end

          it 'processes multipart requests with multiple attachments successfully' do
            attachment1 = fixture_file_upload('attachment.txt', 'text/plain', :binary)
            attachment2 = fixture_file_upload('image33kb.jpg', 'image/jpg')
            controller_params = public_params.except(:notifiers).merge(
              module_id: public_params[:object_id],
              module_type: public_params[:object_type],
              type: 'email',
              attachments: [attachment1, attachment2]
            )

            expect do
              post :create, params: controller_params, format: :json
            end.to change(Communication::CommunicationMessage, :count).by(1)

            expect(response).to have_http_status(:created)
          end

          it 'processes multipart requests with attachments and JSON notifiers successfully' do
            attachment_file = fixture_file_upload('attachment.txt', 'text/plain', :binary)
            valid_notifiers_json = '[{"type":5,"address":"user@example.com"}]'
            controller_params = public_params.merge(
              module_id: public_params[:object_id],
              module_type: public_params[:object_type],
              type: 'email',
              attachments: attachment_file,
              notifiers: valid_notifiers_json
            )

            expect do
              post :create, params: controller_params, format: :json
            end.to change(Communication::CommunicationMessage, :count).by(1)

            expect(response).to have_http_status(:created)
          end

          it 'processes multipart requests with no attachments successfully' do
            controller_params = public_params.merge(
              module_id: public_params[:object_id],
              module_type: public_params[:object_type],
              type: 'email'
            )

            expect do
              post :create, params: controller_params, format: :json
            end.to change(Communication::CommunicationMessage, :count).by(1)

            expect(response).to have_http_status(:created)
          end
        end

        context 'with invalid content types (negative scenarios)' do
          it 'rejects XML requests with attachments' do
            @request.env['CONTENT_TYPE'] = 'application/xml'
            controller_params = public_params.merge(
              module_id: public_params[:object_id],
              module_type: public_params[:object_type],
              type: 'email',
              attachments: [{ name: 'test.txt', content: 'test content' }]
            )

            post :create, params: controller_params, format: :json
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors'][0]['field']).to eq('attachments')
            expect(parsed_response['errors'][0]['message']).to eq(
              'Attachments are only supported with multipart/form-data content type'
            )
          end

          it 'handles form-data requests with invalid attachments gracefully' do
            controller_params = public_params.merge(
              module_id: public_params[:object_id],
              module_type: public_params[:object_type],
              type: 'email',
              attachments: 'invalid_attachment_string'
            )

            post :create, params: controller_params, format: :json
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors'][0]['message']).to eq(
              'Attachments are only supported with multipart/form-data content type'
            )
          end
        end

        context 'edge cases and boundary conditions' do
          it 'handles requests with empty params gracefully' do
            allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
            allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
            allow(CloudAdapter::Storage).to receive(:store).and_return(nil)

            controller_params = {
              module_id: public_params[:object_id],
              module_type: public_params[:object_type],
              type: 'email'
            }

            expect do
              post :create, params: controller_params, format: :json
            end.to change(Communication::CommunicationMessage, :count).by(1)

            expect(response).to have_http_status(:created)
          end

          it 'processes requests with deeply nested attachment structures correctly' do
            @request.env['CONTENT_TYPE'] = 'multipart/form-data'
            allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
            allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
            allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
            WebMock.stub_request(:post, %r{.*api/antivirus/scan.*}).to_return(status: 200, body: '{"status": "clean"}')

            attachment_file = fixture_file_upload('attachment.txt', 'text/plain', :binary)
            controller_params = public_params.except(:notifiers).merge(
              module_id: public_params[:object_id],
              module_type: public_params[:object_type],
              type: 'email',
              attachments: [attachment_file]
            )

            expect do
              post :create, params: controller_params, format: :json
            end.to change(Communication::CommunicationMessage, :count).by(1)

            expect(response).to have_http_status(:created)
          end
        end
      end
    end

    context 'when agent doesnt have privilege' do
      before do
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets])
        agent_without_privilege = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: @primary_workspace.display_id, roles: ([{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]) }]))
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(agent_without_privilege.single_access_token, 'X')
      end

      it 'return access denied' do
        allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
        allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)
        allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
        controller_params = params.merge(module_id: params[:object_id], module_type: params[:object_type])
        post :create, params: controller_params, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe '#show' do
    before { allow(controller).to receive(:private_api?).and_return(true) }
    before { allow(controller).to receive(:public_api?).and_return(false) }
    before { allow(CloudAdapter::Storage).to receive(:read).and_return('{"msg":"This is a test message"}') }
    let(:show_params) { {module_id: object.display_id, module_type: 'tickets', channel_type: Communication::Constants::EMAIL_CHANNEL_TYPE } }
    context 'when communication is found' do
      it 'returns a parsed_response response with the communication data and status code 200' do
        get :show, params: show_params.merge({ id: communication.id }), format: :json
        expect(response).to have_http_status(:ok)
        expect(parsed_response['communications']['id']).to eq(communication.id)
        expect(parsed_response['communications']).to have_key('sender_email')
        expect(parsed_response['communications']).to have_key('workspace_id')
      end
    end

    context 'when communication is not found' do
      it 'returns a parsed_response response with error messages and status code 404' do
        get :show, params: show_params.merge({ id: 'invalid-id' }), format: :json
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when channel_type is not present' do
      it 'fails the validation' do
        get :show, params: show_params.merge(id: communication.id, channel_type: 'random-channel'), format: :json
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [ { 'field' => 'message', 'message' => 'invalid channel_type in request', 'code' => 'invalid_value'}]})
      end
    end

    context 'when agent doesnt have privilege' do
      before do
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets])
        agent_without_privilege = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: @primary_workspace.display_id, roles: ([{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]) }]))
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(agent_without_privilege.single_access_token, 'X')
      end

      it 'return access denied' do
        get :show, params: show_params.merge({ id: communication.id }), format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when public_api? is true' do
      before { allow(controller).to receive(:private_api?).and_return(false) }
      before { allow(controller).to receive(:public_api?).and_return(true) }
      before { allow_any_instance_of(Communication::Channels::Email::EmailCommunicationService).to receive(:private_api?).and_return(false) }
      before { allow_any_instance_of(Communication::Channels::Email::EmailCommunicationService).to receive(:public_api?).and_return(true) }
      let(:show_params) { {module_id: object.display_id, module_type: 'tickets' } }

      it 'returns nil when action_name is show but @item is nil' do
        allow(controller).to receive(:action_name).and_return('show')
        controller.instance_variable_set(:@item, nil)
        expect(controller.send(:determine_channel_type)).to be_nil
      end

      it 'returns nil when action_name is show and @item.communication_channels is nil' do
        allow(controller).to receive(:action_name).and_return('show')
        controller.instance_variable_set(:@item, double(communication_channels: nil))
        expect(controller.send(:determine_channel_type)).to be_nil
      end

      it 'returns channel_type when action_name is show and communication_channels exists' do
        allow(controller).to receive(:action_name).and_return('show')
        channel = double(channel_type: 'email')
        controller.instance_variable_set(:@item, double(communication_channels: [channel]))
        expect(controller.send(:determine_channel_type)).to eq('email')
      end

      context 'when communication is not found' do
        it 'returns a parsed_response response with error messages and status code 404' do
          get :show, params: show_params.merge({ id: 'invalid-id' }), format: :json
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when communication is found' do
        before { channel }

        it 'returns a parsed_response response with the communication data and status code 200' do
          get :show, params: show_params.merge({ id: communication.id }), format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['communication']['id']).to eq(communication.id)
          expect(parsed_response['communication']).not_to have_key('sender_email')
          expect(parsed_response['communication']).not_to have_key('workspace_id')
          expect(parsed_response['communication']['meta_info']).to include('message', 'attachments', 'subject')
        end
      end
    end
  end

  describe 'DELETE #destroy' do
    let(:meeting_id) { Faker::Number.number(digits: 11) }
    let(:zoom_communication) { FactoryBot.create(:communication, account: @account, object_id: object.display_id) }
    let(:delete_params) { {module_id: object.display_id, module_type: 'tickets' } }
    let(:user) { Account.current.users.first }

    context 'when channel type is not zoom' do
      it 'returns an invalid channel type error' do
        delete :destroy, params: delete_params.merge({ id: zoom_communication.id, channel_type: Communication::Constants::EMAIL_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    context 'when meeting does not exist' do
      before do
        @communication_channel = FactoryBot.create(:communication_channel, communication_id: zoom_communication.id, remote_integratable_id: meeting_id, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE, meta_info: { Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_STARTED_STATUS })
      end
      it 'returns a meeting not found error' do
        delete :destroy, params: delete_params.merge({ id: -1, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE }), format: :json # Non-existent ID
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when meeting is live' do
      before do
        @communication_channel = FactoryBot.create(:communication_channel, communication_id: zoom_communication.id, remote_integratable_id: meeting_id, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE, meta_info: { Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_STARTED_STATUS })
      end
      it 'returns a live meeting cannot be deleted error' do
        delete :destroy, params: delete_params.merge({ id: zoom_communication.id, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    context 'when deletion is successful' do
      before do
        allow(User).to receive(:current).and_return(user)
        allow(controller).to receive(:send_event_to_rts)
        @communication_channel = FactoryBot.create(:communication_channel, communication_id: zoom_communication.id, remote_integratable_id: meeting_id, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE)
        allow(controller).to receive(:send_event_to_rts)
      end
      it 'marks the channel as deleted and returns no content' do
        expect(controller).to receive(:send_event_to_rts) do |_, key, body|
          expect(key).to match(/^#{Communication::ZoomConstants::ZOOM_RTS_EVENT_TRACE_ID_PREFIX}#{zoom_communication.object_id}_/)

          # New format - body is a hash with event structure
          expect(body[:event]).to eq(Communication::ZoomConstants::ZOOM_RTS_EVENT_DELETE_TYPE)
          expect(body[:channel_type]).to eq(Communication::ZoomConstants::ZOOM_CHANNEL_TYPE)
          expect(body[:module_type]).to eq(Communication::ZoomConstants::TICKET_MODULE_TYPE)
          expect(body[:module_id]).to eq(zoom_communication.object_id.to_s)
          expect(body[:resource_type]).to eq(Communication::ZoomConstants::MEETING_RESOURCE_TYPE)
          expect(body[:resource_id]).to eq(meeting_id.to_s)
          expect(body[:metadata][:status]).to eq(Communication::ZoomConstants::ZOOM_MEETING_DELETED_STATUS)
          expect(body[:metadata][:actor_id]).to eq(user.id)
        end
        delete :destroy, params: delete_params.merge({ id: zoom_communication.id, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:no_content)
      end

      it 'calls build_meeting_deleted_rts_message during deletion process' do
        expect(controller).to receive(:build_meeting_deleted_rts_message).with(zoom_communication.object_id).and_call_original
        expect(controller).to receive(:send_event_to_rts).once # Only one call for new channel

        delete :destroy, params: delete_params.merge({ id: zoom_communication.id, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:no_content)
      end

      it 'sends RTS event to the new channel only' do
        expected_channel = "#{Communication::ZoomConstants::COMM_RTS_CHANNEL_NAME}#{zoom_communication.object_id}"
        expected_context_type = Communication::ZoomConstants::ZOOM_RTS_EVENT_CONTEXT_TYPE

        expect(controller).to receive(:send_event_to_rts).with(
          expected_channel,
          anything, # trace_id contains random hex
          anything, # message from build_meeting_deleted_rts_message
          expected_context_type
        ).and_return(true)

        delete :destroy, params: delete_params.merge({ id: zoom_communication.id, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:no_content)
      end
    end

    context 'when meeting is already deleted' do
      before do
        allow(User).to receive(:current).and_return(user)
        @communication_channel = FactoryBot.create(:communication_channel, communication_id: zoom_communication.id, remote_integratable_id: meeting_id, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE, is_deleted: true)
      end

      it 'returns no content immediately without processing deletion logic' do
        expect(controller).not_to receive(:send_event_to_rts)
        delete :destroy, params: delete_params.merge({ id: zoom_communication.id, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:no_content)
      end
    end

    context 'when deletion fails' do
      before do
        @communication_channel = FactoryBot.create(:communication_channel, communication_id: zoom_communication.id, remote_integratable_id: meeting_id, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE)
      end
      it 'logs an error and returns internal server error' do
        allow_any_instance_of(Communication::CommunicationChannel).to receive(:update).and_return(false)
        delete :destroy, params: delete_params.merge({ id: zoom_communication.id, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:internal_server_error)
      end
    end

    context 'when communication_channel is nil' do
      before do
        allow(User).to receive(:current).and_return(user)
        @communication_channel = FactoryBot.create(:communication_channel, communication_id: zoom_communication.id, remote_integratable_id: meeting_id, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE, meta_info: nil)
        allow_any_instance_of(Communication::CommunicationChannel).to receive(:meta_info).and_return(nil)
      end
      it 'handles nil communication_channel gracefully' do
        expect(controller).to receive(:send_event_to_rts).once # Only one call for new channel

        delete :destroy, params: delete_params.merge({ id: zoom_communication.id, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:no_content)
      end
    end
  end

  describe '#meeting_live?' do
    context 'when communication_channel is nil' do
      before do
        controller.instance_variable_set(:@communication_channel, nil)
      end

      it 'returns false' do
        expect(controller.send(:meeting_live?)).to be false
      end
    end

    context 'when meta_info is nil' do
      let(:communication_channel) { double('CommunicationChannel', meta_info: nil) }

      before do
        controller.instance_variable_set(:@communication_channel, communication_channel)
      end

      it 'returns false' do
        expect(controller.send(:meeting_live?)).to be false
      end
    end

    context 'when meta_info is present but status is not live' do
      let(:meta_info) { { Communication::ZoomConstants::META_INFO_STATUS_KEY => 'not_live' } }
      let(:communication_channel) { double('CommunicationChannel', meta_info: meta_info) }

      before do
        controller.instance_variable_set(:@communication_channel, communication_channel)
      end

      it 'returns false' do
        expect(controller.send(:meeting_live?)).to be false
      end
    end

    context 'when meta_info status is live' do
      let(:meta_info) { { Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_STARTED_STATUS } }
      let(:communication_channel) { double('CommunicationChannel', meta_info: meta_info) }

      before do
        controller.instance_variable_set(:@communication_channel, communication_channel)
      end

      it 'returns true' do
        expect(controller.send(:meeting_live?)).to be true
      end
    end
  end

  describe '#index' do
    let(:index_params) { {module_id: object.display_id, module_type: 'tickets'} }

    context 'when channel type is email' do
      it 'returns a list of communications sorted by created_at' do
        FactoryBot.create_list(:communication_with_channel, 3, account: account, object_id: object.display_id)
        get :index, params: index_params.merge({ channel_type: Communication::Constants::EMAIL_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:ok)
        meta_hash = { 'total_items' => 3, 'total_pages' => 1, 'current_page' => 1 }
        expect(parsed_response['meta']).to eq(meta_hash)
      end
    end

    context 'when public_api? is true and channel type is email' do
      before { allow(controller).to receive(:private_api?).and_return(false) }
      before { allow(controller).to receive(:public_api?).and_return(true) }

      it 'returns a list of communications with public view keys' do
        FactoryBot.create_list(:communication_with_channel, 3, account: account, object_id: object.display_id)
        get :index, params: index_params.merge({ type: Communication::Constants::EMAIL_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:ok)
        meta_hash = { 'total_items' => 3, 'total_pages' => 1, 'current_page' => 1 }
        expect(parsed_response['meta']).to eq(meta_hash)
        expect(parsed_response['communications'].all? { |c| c.key?('sender_email') }).to be false
        expect(parsed_response['communications'].all? { |c| c.key?('workspace_id') }).to be false
      end

      it 'returns error when type is not passed' do
        FactoryBot.create_list(:communication_with_channel, 3, account: account, object_id: object.display_id)
        get :index, params: index_params.merge({ channel_type: Faker::Lorem::word }), format: :json
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [ { 'field' => 'message', 'message' => 'invalid type in request', 'code' => 'invalid_value'}]})
      end
    end

    context 'when public_api? is true and channel type is zoom' do
      before { allow(controller).to receive(:private_api?).and_return(false) }
      before { allow(controller).to receive(:public_api?).and_return(true) }

      it 'returns a list of communications with public view keys' do
        zoom_meeting = FactoryBot.create(:communication, account: account, object_id: object.display_id, created_at: 4.hours.ago)
        FactoryBot.create(
          :communication_channel,
          communication: zoom_meeting,
          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
          meta_info: { Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_ENDED_STATUS }
        )
        get :index, params: index_params.merge({ type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:ok)
        expect(parsed_response['communications'].all? { |c| c.key?('sender_email') }).to be false
        expect(parsed_response['communications'].all? { |c| c.key?('workspace_id') }).to be false
        expect(parsed_response['communications'].all? { |c| c.key?('subject') }).to be false
      end
    end

    context 'when agent doesnt have privilege' do
      before do
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets])
        agent_without_privilege = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: @primary_workspace.display_id, roles: ([{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]) }]))
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(agent_without_privilege.single_access_token, 'X')
      end

      it 'return access denied' do
        FactoryBot.create_list(:communication, 3, account: account, object_id: object.id)
        get :index, params: index_params.merge({ channel_type: Communication::Constants::EMAIL_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when channel_type is not present' do
      it 'fails the validation' do
        get :index, params: index_params.merge(channel_type: 'random-channel'), format: :json
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [ { 'field' => 'message', 'message' => 'invalid channel_type in request', 'code' => 'invalid_value'}]})
      end
    end

    it 'returns a empty response if no communications are present' do
      get :index, params: index_params.merge({ channel_type: Communication::Constants::EMAIL_CHANNEL_TYPE }), format: :json
      expect(response).to have_http_status(:ok)
      meta_hash = { 'total_items' => 0, 'total_pages' => 1, 'current_page' => 1 }
      expect(parsed_response['meta']).to eq(meta_hash)
    end

    it 'paginate the response' do
      FactoryBot.create_list(:communication_with_channel, 3, account: account, object_id: object.display_id)
      get :index, params: index_params.merge({ channel_type: Communication::Constants::EMAIL_CHANNEL_TYPE }), format: :json
      expect(response).to have_http_status(:ok)
      meta_hash = { 'total_items' => 3, 'total_pages' => 1, 'current_page' => 1 }
      expect(parsed_response['meta']).to eq(meta_hash)
    end

    context 'when channel type is zoom and feature is enabled' do

      before { allow(controller).to receive(:public_api?).and_return(false) }

      it 'orders live meetings first, then non-ended meetings, then meetings with transcript, then ended meetings' do
        # Ended Zoom meeting (should be last - order 3)
        zoom_ended = FactoryBot.create(:communication, account: account, object_id: object.display_id, created_at: 5.hours.ago)
        FactoryBot.create(
          :communication_channel,
          communication: zoom_ended,
          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
          meta_info: { Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_ENDED_STATUS }
        )

        # Meeting with transcript (should be third priority - order 2)
        zoom_with_transcript = FactoryBot.create(:communication, account: account, object_id: object.display_id, created_at: 4.hours.ago)
        FactoryBot.create(
          :communication_channel,
          communication: zoom_with_transcript,
          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
          meta_info: {
            Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_CREATED_STATUS,
            Communication::ZoomConstants::TRANSCRIPT_COUNT_KEY_NAME => 2
          }
        )

        # Two non-ended (pending/scheduled) Zoom meetings without transcripts (should be second priority - order 1)
        zoom_non_ended_newer = FactoryBot.create(:communication, account: account, object_id: object.display_id, created_at: 2.hours.ago)
        FactoryBot.create(
          :communication_channel,
          communication: zoom_non_ended_newer,
          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
          meta_info: { Communication::ZoomConstants::META_INFO_STATUS_KEY => 'pending' }
        )

        zoom_non_ended_older = FactoryBot.create(:communication, account: account, object_id: object.display_id, created_at: 3.hours.ago)
        FactoryBot.create(
          :communication_channel,
          communication: zoom_non_ended_older,
          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
          meta_info: { Communication::ZoomConstants::META_INFO_STATUS_KEY => 'pending' }
        )

        # Live Zoom meeting (should be first - order 0)
        zoom_live = FactoryBot.create(:communication, account: account, object_id: object.display_id, created_at: 1.hour.ago)
        FactoryBot.create(
          :communication_channel,
          communication: zoom_live,
          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
          meta_info: { Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_STARTED_STATUS }
        )

        get :index, params: index_params.merge({ channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:ok)
        response_items = parsed_response['communications']
        expect(parsed_response['communications'].all? { |c| c.key?('sender_email') }).to be true
        expect(parsed_response['communications'].all? { |c| c.key?('workspace_id') }).to be true
        expect(response_items.map { |r| r['id'] }).to eq([
                                                           zoom_live.id,             # live first (order 0)
                                                           zoom_non_ended_newer.id,  # newer non-ended (order 1)
                                                           zoom_non_ended_older.id,  # older non-ended (order 1)
                                                           zoom_with_transcript.id,  # with transcript (order 2)
                                                           zoom_ended.id             # ended last (order 3)
                                                         ])
      end

      it 'orders meetings with transcripts correctly' do
        # Meeting with more transcripts (should be in transcript group - order 2)
        zoom_more_transcripts = FactoryBot.create(:communication, account: account, object_id: object.display_id, created_at: 3.hours.ago)
        FactoryBot.create(
          :communication_channel,
          communication: zoom_more_transcripts,
          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
          meta_info: {
            Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_CREATED_STATUS,
            Communication::ZoomConstants::TRANSCRIPT_COUNT_KEY_NAME => 5
          }
        )

        # Meeting with fewer transcripts (should be in transcript group - order 2)
        zoom_fewer_transcripts = FactoryBot.create(:communication, account: account, object_id: object.display_id, created_at: 1.hour.ago)
        FactoryBot.create(
          :communication_channel,
          communication: zoom_fewer_transcripts,
          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
          meta_info: {
            Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_CREATED_STATUS,
            Communication::ZoomConstants::TRANSCRIPT_COUNT_KEY_NAME => 1
          }
        )

        # Non-ended meeting without transcript (should be in non-ended group - order 1)
        zoom_non_ended = FactoryBot.create(:communication, account: account, object_id: object.display_id, created_at: 2.hours.ago)
        FactoryBot.create(
          :communication_channel,
          communication: zoom_non_ended,
          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
          meta_info: { Communication::ZoomConstants::META_INFO_STATUS_KEY => 'pending' }
        )

        get :index, params: index_params.merge({ channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:ok)

        response_items = parsed_response['communications']
        # Order should be: non-ended first, then transcript meetings, ordered by created_at desc within each group
        expect(response_items.map { |r| r['id'] }).to eq([
                                                           zoom_non_ended.id,         # non-ended (order 1)
                                                           zoom_fewer_transcripts.id, # newer transcript meeting (order 2)
                                                           zoom_more_transcripts.id    # older transcript meeting (order 2)
                                                         ])
      end

      it 'handles meetings with null transcript_count correctly' do
        # Meeting with explicit null transcript count (should be in non-ended group - order 1)
        zoom_null_transcript = FactoryBot.create(:communication, account: account, object_id: object.display_id, created_at: 2.hours.ago)
        FactoryBot.create(
          :communication_channel,
          communication: zoom_null_transcript,
          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
          meta_info: {
            Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_CREATED_STATUS,
            Communication::ZoomConstants::TRANSCRIPT_COUNT_KEY_NAME => nil
          }
        )

        # Meeting without transcript_count key (should be in non-ended group - order 1)
        zoom_no_transcript_key = FactoryBot.create(:communication, account: account, object_id: object.display_id, created_at: 1.hour.ago)
        FactoryBot.create(
          :communication_channel,
          communication: zoom_no_transcript_key,
          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
          meta_info: { Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_CREATED_STATUS }
        )

        # Meeting with transcript (should be in transcript group - order 2)
        zoom_with_transcript = FactoryBot.create(:communication, account: account, object_id: object.display_id, created_at: 3.hours.ago)
        FactoryBot.create(
          :communication_channel,
          communication: zoom_with_transcript,
          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
          meta_info: {
            Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_CREATED_STATUS,
            Communication::ZoomConstants::TRANSCRIPT_COUNT_KEY_NAME => 1
          }
        )

        get :index, params: index_params.merge({ channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:ok)

        response_items = parsed_response['communications']
        # Order should be: non-ended meetings first, then transcript meetings, ordered by created_at desc within each group
        expect(response_items.map { |r| r['id'] }).to eq([
                                                           zoom_no_transcript_key.id,  # newer non-ended (order 1)
                                                           zoom_null_transcript.id,    # older non-ended (order 1)
                                                           zoom_with_transcript.id     # transcript meeting (order 2)
                                                         ])
      end

      it 'filters out deleted zoom communication channels' do
        communication = FactoryBot.create(:communication, account: account, object_id: object.display_id)
        FactoryBot.create(:communication_channel, communication: communication, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE, is_deleted: true)

        get :index, params: index_params.merge({ channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE }), format: :json
        expect(response).to have_http_status(:ok)
        expect(parsed_response).to have_key('communications')
        expect(parsed_response['communications']).to be_an(Array)
        expect(parsed_response['communications']).to be_empty
      end

      it 'attachment transcript get success scenario' do
        @communication_attachments = FactoryBot.create(:communication,
                                                       account_id: Account.current.id,
                                                       object_id: object.display_id,
                                                       object_type: 1,
                                                       sender_email: Faker::Internet.email,
                                                       sender_id: Faker::Number.number(digits: 5).to_i,
                                                       workspace_id: Faker::Number.number(digits: 2).to_i ,
                                                       created_at: Time.current,
                                                       updated_at: Time.current
        )
        @communication_attachments.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain') , description: Faker::Lorem.characters(number: 10), account_id: @account.id)
        @communication_attachments.save

        @communication_channel_attachments = FactoryBot.create(:communication_channel,
                                                               communication_id: @communication_attachments.id,
                                                               channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
                                                               meta_info: {
                                                                 Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_CREATED_STATUS,
                                                                 Communication::ZoomConstants::TRANSCRIPT_COUNT_KEY_NAME => 2 },
                                                               created_at: Time.current,
                                                               updated_at: Time.current
        )
        @communication_artifacts = FactoryBot.create(:communication_artifacts,
                                                     communication_id: @communication_attachments.id,
                                                     account_id: Account.current.id,
                                                     workspace_id: Faker::Number.number(digits: 2).to_i,
                                                     recording_start_time: Faker::Time.backward(days: 100, period: :evening),
                                                     recording_end_time: Faker::Time.backward(days: 2, period: :evening),
                                                     artifact_id: Faker::Lorem.characters(number: 6),
                                                     created_at: Time.current,
                                                     updated_at: Time.current)

        @shared_attachments = FactoryBot.create(:shared_attachment,
                                                shared_attachable_type: 'Communication::CommunicationArtifact',
                                                shared_attachable_id: @communication_artifacts.id,
                                                account_id: Account.current.id,
                                                attachment_id: @communication_attachments.attachments.first.id,
                                                created_at: Time.current,
                                                updated_at: Time.current)
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(@communication_artifacts)
        allow(Helpdesk::SharedAttachment).to receive(:find_by).and_return(@shared_attachments)
        get :attachment_transcripts, params: index_params.merge({ channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE ,
                                                                  communication_id: @communication_attachments.id}), format: :json
        expect(response).to have_http_status(:ok)
      end

      it 'attachment transcript without model attachment link' do
        @communication_attachments = FactoryBot.create(:communication,
                                                       account_id: Account.current.id,
                                                       object_id: @account.tickets.first.display_id,
                                                       object_type: 1,
                                                       sender_email: Faker::Internet.email,
                                                       sender_id: Faker::Number.number(digits: 5).to_i,
                                                       workspace_id: Faker::Number.number(digits: 2).to_i ,
                                                       created_at: Time.current,
                                                       updated_at: Time.current
        )
        @communication_attachments.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain') , description: Faker::Lorem.characters(number: 10), account_id: @account.id)
        @communication_attachments.save

        @communication_channel_attachments = FactoryBot.create(:communication_channel,
                                                               communication_id: @communication_attachments.id,
                                                               channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
                                                               meta_info: {
                                                                 Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_CREATED_STATUS,
                                                                 Communication::ZoomConstants::TRANSCRIPT_COUNT_KEY_NAME => 2 },
                                                               created_at: Time.current,
                                                               updated_at: Time.current
        )
        @communication_artifacts = FactoryBot.create(:communication_artifacts,
                                                     communication_id: @communication_attachments.id,
                                                     account_id: Account.current.id,
                                                     workspace_id: Faker::Number.number(digits: 2).to_i,
                                                     recording_start_time: Faker::Time.backward(days: 100, period: :evening),
                                                     recording_end_time: Faker::Time.backward(days: 2, period: :evening),
                                                     artifact_id: Faker::Lorem.characters(number: 6),
                                                     created_at: Time.current,
                                                     updated_at: Time.current)

        @shared_attachments = FactoryBot.create(:shared_attachment,
                                                shared_attachable_type: 'Communication::CommunicationArtifact',
                                                shared_attachable_id: @communication_artifacts.id,
                                                account_id: Account.current.id,
                                                created_at: Time.current,
                                                updated_at: Time.current)
        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(@communication_artifacts)
        allow(Helpdesk::SharedAttachment).to receive(:find_by).and_return(@shared_attachments)
        get :attachment_transcripts, params: index_params.merge({ channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE ,
                                                                  communication_id: @communication_attachments.id}), format: :json
        expect(response).to have_http_status(:bad_request)
      end

      it 'attachment transcript without model attachment link' do
        @communication_attachments = FactoryBot.create(:communication,
                                                       account_id: Account.current.id,
                                                       object_id: @account.tickets.first.display_id,
                                                       object_type: 1,
                                                       sender_email: Faker::Internet.email,
                                                       sender_id: Faker::Number.number(digits: 5).to_i,
                                                       workspace_id: Faker::Number.number(digits: 2).to_i ,
                                                       created_at: Time.current,
                                                       updated_at: Time.current
        )
        @communication_attachments.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain') , description: Faker::Lorem.characters(number: 10), account_id: @account.id)
        @communication_attachments.save

        @communication_channel_attachments = FactoryBot.create(:communication_channel,
                                                               communication_id: @communication_attachments.id,
                                                               channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
                                                               meta_info: {
                                                                 Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_CREATED_STATUS,
                                                                 Communication::ZoomConstants::TRANSCRIPT_COUNT_KEY_NAME => 2 },
                                                               created_at: Time.current,
                                                               updated_at: Time.current
        )
        @communication_artifacts = FactoryBot.create(:communication_artifacts,
                                                     communication_id: @communication_attachments.id,
                                                     account_id: Account.current.id,
                                                     workspace_id: Faker::Number.number(digits: 2).to_i,
                                                     recording_start_time: Faker::Time.backward(days: 100, period: :evening),
                                                     recording_end_time: Faker::Time.backward(days: 2, period: :evening),
                                                     artifact_id: Faker::Lorem.characters(number: 6),
                                                     created_at: Time.current,
                                                     updated_at: Time.current)

        allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(@communication_artifacts)
        allow(Helpdesk::SharedAttachment).to receive(:find_by).and_return(nil)
        get :attachment_transcripts, params: index_params.merge({ channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE ,
                                                                  communication_id: @communication_attachments.id}), format: :json
        expect(response).to have_http_status(:bad_request)
      end

    end
  end

  describe '#meeting_deleted?' do
    let(:communication_channel) { double('CommunicationChannel', is_deleted: is_deleted) }

    before do
      controller.instance_variable_set(:@communication_channel, communication_channel)
    end

    context 'when communication_channel is deleted' do
      let(:is_deleted) { true }

      it 'returns true' do
        expect(controller.send(:meeting_deleted?)).to be true
      end
    end

    context 'when communication_channel is not deleted' do
      let(:is_deleted) { false }

      it 'returns false' do
        expect(controller.send(:meeting_deleted?)).to be false
      end
    end

    context 'when communication_channel is nil' do
      let(:communication_channel) { nil }

      before do
        controller.instance_variable_set(:@communication_channel, nil)
      end

      it 'returns false' do
        expect(controller.send(:meeting_deleted?)).to be false
      end
    end
  end

  describe '#build_meeting_deleted_rts_message' do
    let(:meeting_id) { Faker::Number.number(digits: 11) }
    let(:zoom_communication) { FactoryBot.create(:communication, account: @account, object_id: object.display_id) }
    let(:user) { Account.current.users.first }

    before do
      allow(User).to receive(:current).and_return(user)
      @communication_channel = FactoryBot.create(:communication_channel, communication_id: zoom_communication.id, remote_integratable_id: meeting_id, channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE)
      controller.instance_variable_set(:@communication_channel, @communication_channel)
    end

    it 'builds valid RTS event data structure for new channel' do
      ticket_id = zoom_communication.object_id
      message = controller.send(:build_meeting_deleted_rts_message, ticket_id)

      expect(message).to be_a(Hash)
      expect(message).to include(:event, :channel_type, :module_type, :module_id, :resource_type, :resource_id, :metadata)
    end

    it 'includes correct event type and channel information' do
      ticket_id = zoom_communication.object_id
      message = controller.send(:build_meeting_deleted_rts_message, ticket_id)

      expect(message[:event]).to eq(Communication::ZoomConstants::ZOOM_RTS_EVENT_DELETE_TYPE)
      expect(message[:channel_type]).to eq(Communication::ZoomConstants::ZOOM_CHANNEL_TYPE)
      expect(message[:module_type]).to eq(Communication::ZoomConstants::TICKET_MODULE_TYPE)
      expect(message[:module_id]).to eq(ticket_id.to_s)
      expect(message[:resource_type]).to eq(Communication::ZoomConstants::MEETING_RESOURCE_TYPE)
    end

    it 'includes correct resource_id from communication channel' do
      ticket_id = zoom_communication.object_id
      message = controller.send(:build_meeting_deleted_rts_message, ticket_id)

      expect(message[:resource_id]).to eq(meeting_id.to_s)
    end

    it 'includes correct metadata with deleted status and actor_id' do
      ticket_id = zoom_communication.object_id
      message = controller.send(:build_meeting_deleted_rts_message, ticket_id)

      expect(message[:metadata]).to be_a(Hash)
      expect(message[:metadata][:status]).to eq(Communication::ZoomConstants::ZOOM_MEETING_DELETED_STATUS)
      expect(message[:metadata][:actor_id]).to eq(User.current.id)
    end

    it 'converts ticket_id to string in module_id' do
      ticket_id = zoom_communication.object_id
      message = controller.send(:build_meeting_deleted_rts_message, ticket_id)

      expect(message[:module_id]).to be_a(String)
      expect(message[:module_id]).to eq(ticket_id.to_s)
    end

    it 'converts meeting_id to string in resource_id' do
      ticket_id = zoom_communication.object_id
      message = controller.send(:build_meeting_deleted_rts_message, ticket_id)

      expect(message[:resource_id]).to be_a(String)
      expect(message[:resource_id]).to eq(meeting_id.to_s)
    end

    it 'uses correct constant values from ZoomConstants' do
      ticket_id = zoom_communication.object_id
      message = controller.send(:build_meeting_deleted_rts_message, ticket_id)

      expect(message[:event]).to eq('deleted')
      expect(message[:channel_type]).to eq('zoom')
      expect(message[:module_type]).to eq('ticket')
      expect(message[:resource_type]).to eq('meeting')
      expect(message[:metadata][:status]).to eq('deleted')
    end
  end

  describe 'email-specific preprocessing methods' do
    let(:controller_instance) { Communication::Ticket::CommunicationsController.new }

    before do
      allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :multipart_form)))
      allow(controller_instance).to receive(:params).and_return({ communication: {} })
      allow(controller_instance).to receive(:cname).and_return(:communication)
    end

    describe '#parse_json_notifiers' do
      context 'with valid JSON string' do
        it 'parses array JSON and converts to array' do
          params = { communication: { notifiers: '[{"type":5,"address":"user@example.com"},{"type":3,"id":3}]' } }
          allow(controller_instance).to receive(:params).and_return(params)

          result = controller_instance.send(:parse_json_notifiers)

          expect(params[:communication][:notifiers]).to eq([
                                                             { 'type' => 5, 'address' => 'user@example.com' },
                                                             { 'type' => 3, 'id' => 3 }
                                                           ])
          expect(result).to be true
        end

        it 'parses single object JSON and converts to hash' do
          params = { communication: { notifiers: '{"type":5,"address":"user@example.com"}' } }
          allow(controller_instance).to receive(:params).and_return(params)

          result = controller_instance.send(:parse_json_notifiers)

          expect(params[:communication][:notifiers]).to eq({ 'type' => 5, 'address' => 'user@example.com' })
          expect(result).to be true
        end

        it 'handles notifier with only type field' do
          params = { communication: { notifiers: '[{"type":5}]' } }
          allow(controller_instance).to receive(:params).and_return(params)

          result = controller_instance.send(:parse_json_notifiers)

          expect(params[:communication][:notifiers]).to eq([{ 'type' => 5 }])
          expect(result).to be true
        end

        it 'handles notifier with additional fields' do
          params = { communication: { notifiers: '[{"type":5,"address":"user@example.com","priority":"high"}]' } }
          allow(controller_instance).to receive(:params).and_return(params)

          result = controller_instance.send(:parse_json_notifiers)

          expect(params[:communication][:notifiers]).to eq([
                                                             { 'type' => 5, 'address' => 'user@example.com', 'priority' => 'high' }
                                                           ])
          expect(result).to be true
        end
      end

      context 'with invalid JSON string' do
        it 'handles malformed JSON and returns false' do
          params = { communication: { notifiers: '{"type":5,"address":"user@example.com",}' } } # Extra comma
          allow(controller_instance).to receive(:params).and_return(params)
          allow(controller_instance).to receive(:render_errors)
          allow(Rails.logger).to receive(:error)

          result = controller_instance.send(:parse_json_notifiers)

          expect(result).to be false
          expect(controller_instance).to have_received(:render_errors).with({ notifiers: 'Invalid JSON format' })
        end

        it 'handles invalid JSON with special characters and returns false' do
          params = { communication: { notifiers: '{"type":5,"address":"user@example.com",\n}' } } # Invalid JSON
          allow(controller_instance).to receive(:params).and_return(params)
          allow(controller_instance).to receive(:render_errors)
          allow(Rails.logger).to receive(:error)

          result = controller_instance.send(:parse_json_notifiers)

          expect(result).to be false
          expect(controller_instance).to have_received(:render_errors).with({ notifiers: 'Invalid JSON format' })
        end

        it 'logs error when JSON parsing fails' do
          params = { communication: { notifiers: 'invalid json' } }
          allow(controller_instance).to receive(:params).and_return(params)
          allow(controller_instance).to receive(:render_errors)
          allow(Rails.logger).to receive(:error)

          controller_instance.send(:parse_json_notifiers)

          expect(Rails.logger).to have_received(:error).with(/JSON parsing error in parse_json_notifiers/)
        end
      end

      context 'with edge cases' do
        it 'handles JSON with nested objects' do
          params = { communication: { notifiers: '[{"type":5,"address":"user@example.com","metadata":{"key":"value"}}]' } }
          allow(controller_instance).to receive(:params).and_return(params)

          result = controller_instance.send(:parse_json_notifiers)

          expect(params[:communication][:notifiers]).to eq([
                                                             { 'type' => 5, 'address' => 'user@example.com', 'metadata' => { 'key' => 'value' } }
                                                           ])
          expect(result).to be true
        end

        it 'handles JSON with arrays' do
          params = { communication: { notifiers: '[{"type":5,"address":"user@example.com","tags":["tag1","tag2"]}]' } }
          allow(controller_instance).to receive(:params).and_return(params)

          result = controller_instance.send(:parse_json_notifiers)

          expect(params[:communication][:notifiers]).to eq([
                                                             { 'type' => 5, 'address' => 'user@example.com', 'tags' => %w[tag1 tag2] }
                                                           ])
          expect(result).to be true
        end

        it 'handles JSON with numeric values' do
          params = { communication: { notifiers: '[{"type":5,"address":"user@example.com","priority":1}]' } }
          allow(controller_instance).to receive(:params).and_return(params)

          result = controller_instance.send(:parse_json_notifiers)

          expect(params[:communication][:notifiers]).to eq([
                                                             { 'type' => 5, 'address' => 'user@example.com', 'priority' => 1 }
                                                           ])
          expect(result).to be true
        end
      end
    end

    describe '#should_parse_json_notifiers?' do
      context 'when all conditions are met' do
        before do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :multipart_form)))
          allow(controller_instance).to receive(:params).and_return({ communication: { notifiers: 'valid json' } })
          allow(controller_instance).to receive(:cname).and_return(:communication)
        end

        it 'returns true' do
          result = controller_instance.send(:should_parse_json_notifiers?)
          expect(result).to be true
        end
      end

      context 'when not multipart form-data' do
        before do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :json)))
        end

        it 'returns false' do
          result = controller_instance.send(:should_parse_json_notifiers?)
          expect(result).to be false
        end
      end

      context 'when conditions are not met' do
        it 'returns false when notifiers is not present' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :multipart_form)))
          allow(controller_instance).to receive(:params).and_return({ communication: {} })
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:should_parse_json_notifiers?)
          expect(result).to be_falsy
        end

        it 'returns false when params[cname] is nil' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :multipart_form)))
          allow(controller_instance).to receive(:params).and_return({})
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:should_parse_json_notifiers?)
          expect(result).to be_falsy
        end

        it 'returns false when not multipart form-data' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :json)))
          allow(controller_instance).to receive(:params).and_return({ communication: { notifiers: 'valid json' } })
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:should_parse_json_notifiers?)
          expect(result).to be_falsy
        end
      end

      context 'when notifiers is present and valid' do
        before do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :multipart_form)))
          allow(controller_instance).to receive(:params).and_return({ communication: { notifiers: '{"type":5}' } })
          allow(controller_instance).to receive(:cname).and_return(:communication)
        end

        it 'returns true' do
          result = controller_instance.send(:should_parse_json_notifiers?)
          expect(result).to be true
        end
      end
    end

    describe '#build_attachments' do
      context 'with single attachment' do
        it 'wraps single attachment in array with resource key' do
          attachment_file = double('attachment_file')
          params = { communication: { attachments: attachment_file } }
          allow(controller_instance).to receive(:params).and_return(params)

          controller_instance.send(:build_attachments)

          expect(params[:communication][:attachments]).to eq([{ resource: attachment_file }])
        end
      end

      context 'with multiple attachments' do
        it 'wraps each attachment with resource key' do
          attachment1 = double('attachment1')
          attachment2 = double('attachment2')
          params = { communication: { attachments: [attachment1, attachment2] } }
          allow(controller_instance).to receive(:params).and_return(params)

          controller_instance.send(:build_attachments)

          expect(params[:communication][:attachments]).to eq([
                                                               { resource: attachment1 },
                                                               { resource: attachment2 }
                                                             ])
        end
      end
    end

    describe '#validate_email_payload_requirements' do
      context 'when attachments are sent with JSON content type' do
        before do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :json)))
          allow(controller_instance).to receive(:params).and_return({ communication: { attachments: [double] } })
          allow(controller_instance).to receive(:cname).and_return(:communication)
          allow(controller_instance).to receive(:render_errors)
        end

        it 'renders error and returns false' do
          expect(controller_instance).to receive(:render_errors).with({
            attachments: 'Attachments are only supported with multipart/form-data content type'
          })

          result = controller_instance.send(:validate_email_payload_requirements)
          expect(result).to be false
        end
      end

      context 'when attachments are sent with XML content type' do
        before do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :xml)))
          allow(controller_instance).to receive(:params).and_return({ communication: { attachments: [double] } })
          allow(controller_instance).to receive(:cname).and_return(:communication)
          allow(controller_instance).to receive(:render_errors)
        end

        it 'renders error and returns false' do
          expect(controller_instance).to receive(:render_errors).with({
            attachments: 'Attachments are only supported with multipart/form-data content type'
          })

          result = controller_instance.send(:validate_email_payload_requirements)
          expect(result).to be false
        end
      end

      context 'when attachments are sent with multipart form-data' do
        before do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :multipart_form)))
          allow(controller_instance).to receive(:params).and_return({ communication: { attachments: [double] } })
          allow(controller_instance).to receive(:cname).and_return(:communication)
        end

        it 'returns true' do
          result = controller_instance.send(:validate_email_payload_requirements)
          expect(result).to be true
        end
      end

      context 'when no attachments are present' do
        before do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :json)))
          allow(controller_instance).to receive(:params).and_return({ communication: {} })
          allow(controller_instance).to receive(:cname).and_return(:communication)
        end

        it 'returns true' do
          result = controller_instance.send(:validate_email_payload_requirements)
          expect(result).to be true
        end
      end

      context 'edge cases' do
        it 'returns true when attachments is empty array with JSON' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :json)))
          allow(controller_instance).to receive(:params).and_return({ communication: { attachments: [] } })
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:validate_email_payload_requirements)
          expect(result).to be true
        end

        it 'returns true when attachments is nil with JSON' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :json)))
          allow(controller_instance).to receive(:params).and_return({ communication: { attachments: nil } })
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:validate_email_payload_requirements)
          expect(result).to be true
        end

        it 'returns true when params[cname] is nil' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :json)))
          allow(controller_instance).to receive(:params).and_return({})
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:validate_email_payload_requirements)
          expect(result).to be true
        end

        it 'handles single attachment with non-multipart content type' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :json)))
          allow(controller_instance).to receive(:params).and_return({ communication: { attachments: double } })
          allow(controller_instance).to receive(:cname).and_return(:communication)
          allow(controller_instance).to receive(:render_errors)

          expect(controller_instance).to receive(:render_errors).with({
            attachments: 'Attachments are only supported with multipart/form-data content type'
          })

          result = controller_instance.send(:validate_email_payload_requirements)
          expect(result).to be false
        end
      end
    end

    describe '#should_build_attachments?' do
      context 'positive scenarios' do
        it 'returns true when all conditions are met' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :multipart_form)))
          allow(controller_instance).to receive(:params).and_return({ communication: { attachments: [double] } })
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:should_build_attachments?)
          expect(result).to be true
        end

        it 'returns true with single attachment object' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :multipart_form)))
          allow(controller_instance).to receive(:params).and_return({ communication: { attachments: double } })
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:should_build_attachments?)
          expect(result).to be true
        end

        it 'returns true with multiple attachments' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :multipart_form)))
          allow(controller_instance).to receive(:params).and_return({ communication: { attachments: [double, double, double] } })
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:should_build_attachments?)
          expect(result).to be true
        end
      end

      context 'negative scenarios' do
        it 'returns false when attachments are not present' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :multipart_form)))
          allow(controller_instance).to receive(:params).and_return({ communication: {} })
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:should_build_attachments?)
          expect(result).to be_falsy
        end

        it 'returns false when not multipart form-data' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :json)))
          allow(controller_instance).to receive(:params).and_return({ communication: { attachments: [double] } })
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:should_build_attachments?)
          expect(result).to be_falsy
        end

        it 'returns false when params[cname] is nil' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :multipart_form)))
          allow(controller_instance).to receive(:params).and_return({})
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:should_build_attachments?)
          expect(result).to be_falsy
        end

        it 'returns false with XML content type' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :xml)))
          allow(controller_instance).to receive(:params).and_return({ communication: { attachments: [double] } })
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:should_build_attachments?)
          expect(result).to be_falsy
        end

        it 'returns false when attachments is empty array' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :multipart_form)))
          allow(controller_instance).to receive(:params).and_return({ communication: { attachments: [] } })
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:should_build_attachments?)
          expect(result).to be_falsy
        end

        it 'returns false when attachments is nil' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :multipart_form)))
          allow(controller_instance).to receive(:params).and_return({ communication: { attachments: nil } })
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:should_build_attachments?)
          expect(result).to be_falsy
        end
      end

      context 'edge cases' do
        it 'handles missing communication key gracefully' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :multipart_form)))
          allow(controller_instance).to receive(:params).and_return({ other_key: { attachments: [double] } })
          allow(controller_instance).to receive(:cname).and_return(:communication)

          result = controller_instance.send(:should_build_attachments?)
          expect(result).to be_falsy
        end

        it 'handles case when cname returns different key' do
          allow(controller_instance).to receive(:request).and_return(double(content_mime_type: double(ref: :multipart_form)))
          allow(controller_instance).to receive(:params).and_return({ message: { attachments: [double] } })
          allow(controller_instance).to receive(:cname).and_return(:message)

          result = controller_instance.send(:should_build_attachments?)
          expect(result).to be true
        end
      end
    end
  end

  describe 'valid_content_type?' do
    context 'when public API' do
      before do
        allow(controller).to receive(:public_api?).and_return(true)
      end

      it 'allows multipart form-data for public API' do
        allow(controller.request).to receive(:content_mime_type).and_return(double(ref: :multipart_form))
        expect(controller.send(:valid_content_type?)).to be true
      end

      it 'allows JSON for public API' do
        allow(controller.request).to receive(:content_mime_type).and_return(double(ref: :json))
        expect(controller.send(:valid_content_type?)).to be true
      end

      it 'rejects other content types for public API' do
        allow(controller.request).to receive(:content_mime_type).and_return(double(ref: :xml))
        expect(controller.send(:valid_content_type?)).to be false
      end
    end

    context 'when private API' do
      before do
        allow(controller).to receive(:public_api?).and_return(false)
      end

      it 'allows JSON for private API' do
        allow(controller.request).to receive(:content_mime_type).and_return(double(ref: :json))
        expect(controller.send(:valid_content_type?)).to be true
      end

      it 'rejects multipart form-data for private API' do
        allow(controller.request).to receive(:content_mime_type).and_return(double(ref: :multipart_form))
        expect(controller.send(:valid_content_type?)).to be false
      end
    end
  end

  describe '#transform_email_payload' do
    let(:controller_instance) { Communication::Ticket::CommunicationsController.new }

    before do
      allow(controller_instance).to receive(:validate_email_payload_requirements).and_return(true)
      allow(controller_instance).to receive(:should_build_attachments?).and_return(false)
      allow(controller_instance).to receive(:build_attachments)
      allow(controller_instance).to receive(:params).and_return({ communication: {} })
      allow(controller_instance).to receive(:cname).and_return(:communication)
      allow(controller_instance).to receive(:render_errors)
    end

    context 'when JSON parsing fails in multipart form-data' do
      it 'returns early when parse_json_notifiers returns false (covering line 69)' do
        # Setup conditions for should_parse_json_notifiers? to return true
        allow(controller_instance).to receive(:should_parse_json_notifiers?).and_return(true)

        # Setup parse_json_notifiers to return false (indicating JSON parsing failure)
        allow(controller_instance).to receive(:parse_json_notifiers).and_return(false)

        # Call the method and expect early return due to line 69
        result = controller_instance.send(:transform_email_payload)

        # Verify the method returned early (result should be nil/false)
        expect(result).to be_falsy

        # Verify parse_json_notifiers was called
        expect(controller_instance).to have_received(:parse_json_notifiers).once

        # Verify build_attachments was NOT called due to early return
        expect(controller_instance).not_to have_received(:build_attachments)
      end
    end

    context 'when JSON parsing succeeds in multipart form-data' do
      it 'continues processing when parse_json_notifiers returns true' do
        # Setup conditions for should_parse_json_notifiers? to return true
        allow(controller_instance).to receive(:should_parse_json_notifiers?).and_return(true)

        # Setup parse_json_notifiers to return true (indicating successful JSON parsing)
        allow(controller_instance).to receive(:parse_json_notifiers).and_return(true)

        # Call the method
        controller_instance.send(:transform_email_payload)

        # Verify parse_json_notifiers was called
        expect(controller_instance).to have_received(:parse_json_notifiers).once
      end
    end

    context 'when not multipart form-data' do
      it 'skips JSON parsing when should_parse_json_notifiers returns false' do
        # Setup conditions for should_parse_json_notifiers? to return false
        allow(controller_instance).to receive(:should_parse_json_notifiers?).and_return(false)

        # Stub parse_json_notifiers so we can verify it wasn't called
        allow(controller_instance).to receive(:parse_json_notifiers)

        # Call the method
        controller_instance.send(:transform_email_payload)

        # Verify parse_json_notifiers was NOT called
        expect(controller_instance).not_to have_received(:parse_json_notifiers)
      end
    end
  end
end
