# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Ticket::TicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include JsonPattern
  include TicketHelper
  include TestCaseMethods
  include GroupHelper
  include WorkspaceHelper
  include ClientHelper
  include WorkspacesHelper
  include EmailConfigsHelper
  include WorkloadHelper
  include AccountHelper
  # include Ticket::WorkspaceHelper
  include Redis::RedisKeys

  before { setup }

  context 'when account is in MSP mode', account_mode: :msp do
    let(:client) { create_client(state: Workspace::WORKSPACE_STATE[:active], primary: true) }
    let(:another_client) { create_client(state: Workspace::WORKSPACE_STATE[:active], primary: false) }
    let(:requester) { add_new_user(@account) }
    let(:requester_domain) { requester.email.split('@').last }
    let(:params) do
      ticket_params_hash.tap do |hash|
        hash[:workspace_id] = client.display_id
        hash[:responder_id] = nil
        hash[:type] = 'Incident'
        hash[:group_id] = nil
      end
    end

    context 'when client is active' do
      it 'creates a ticket in respective client' do
        post :create, construct_params({}, params)
        expect(response).to have_http_status(:created)
        expect(parsed_response['ticket']['workspace_id']).to be(client.display_id)
      end
    end

    context 'when client is inactive' do
      let(:client) { create_client(state: Workspace::WORKSPACE_STATE[:inactive]) }
      it 'does not create ticket and returns error message' do
        params[:workspace_id] = client.display_id
        post :create, construct_params({}, params)
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response.dig('errors', 0, 'message')).to be_eql('The given client (workspace_id) is inactive')
      end
    end

    context 'when client is global,' do
      before do
        params[:workspace_id] = Workspace.global_workspace.display_id
        # client should have domain
        create_permissible_domain(ws_id: client.display_id, domains: [requester_domain])
        # user should belong client
        client.workspace_users.create(user_id: requester.id)
        allow_any_instance_of(Workspace).to receive(:primary?).and_return(false)
      end

      context 'with requester_id field' do
        before do
          params.delete(:email)
          params[:requester_id] = requester.id
        end
        context 'when requester_id of existing user is given' do
          context 'when requester email domain matches the client domain' do
            it 'creates ticket in client to which the requester belongs to' do
              post :create, construct_params({}, params)
              expect(response).to have_http_status(:created)
              expect(parsed_response.dig('ticket', 'requester_id')).to be_eql(requester.id)
            end
          end

          context 'when client not have email domains configured and requester email domain does not match the client domain' do
            before { client.helpdesk_permissible_domains.destroy_all }
            it 'creates the ticket successfully' do
              post :create, construct_params({}, params)
              expect(response).to have_http_status(:created)
              expect(parsed_response.dig('ticket', 'requester_id')).to be_eql(requester.id)
            end
          end
        end

        context 'when invalid requester_id is given' do
          it 'does not create ticket and throws error' do
            params[:requester_id] = Faker::Number.number
            post :create, construct_params({}, params)
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response.dig('errors', 0, 'message')).to be_eql('The given requester is not associated with the client')
          end
        end
      end

      context 'with email field' do
        before do
          params.delete(:requester_id)
          params[:email] = requester.email
        end
        context 'when email of existing user is given' do
          it 'creates ticket' do
            post :create, construct_params({}, params)
            expect(response).to have_http_status(:created)
            expect(parsed_response.dig('ticket', 'requester_id')).to be_eql(requester.id)
          end
        end

        context 'when existing requester email of another_client client is given' do
          before do
            requester.workspace_users.destroy_all
            another_client.workspace_users.create(user_id: requester.id)
          end
          it 'does not create ticket and throws error' do
            params[:email] = requester.email
            post :create, construct_params({}, params)
            expect(response).to have_http_status(:created)
            expect(parsed_response.dig('ticket', 'requester_id')).to be_eql(requester.id)
          end
        end

        context 'when new user email is given with primary client(workspace_id)' do
          let(:new_email) { 'new_requester@yopmail.com' }
          it 'does not create ticket and throws error' do
            params[:email] = new_email
            post :create, construct_params({}, params)
            expect(response).to have_http_status(:created)
            tkt = Account.current.tickets.find_by(display_id: parsed_response.dig('ticket', 'id'))
            expect(tkt.requester.email).to be_eql(new_email)
          end
        end

        context 'when new user email is given with non primary client(workspace_id)' do
          let(:new_email) { 'new_requester@yopmail.com' }
          before do
            allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain?).and_return(false)
          end
          context 'when the client does not have email domains associated with it' do
            it 'does not create ticket and throws error' do
              params[:email] = new_email
              post :create, construct_params({}, params)
              expect(response).to have_http_status(:created)
            end
          end

          context 'when the client has email domains associated with it' do
            before { create_permissible_domain(ws_id: client.display_id, domains: ['yopmail.com']) }
            it 'create contact and ticket in the respective client' do
              params[:email] = new_email
              post :create, construct_params({}, params)
              expect(response).to have_http_status(:created)
              ticket_id = parsed_response.dig('ticket', 'id')
              expect(Account.current.user_emails.find_by(email: new_email)).to be_present
              expect(Account.current.tickets.find_by(display_id: ticket_id)).to be_present
            end
          end

          context 'when email domain matches with an existing client' do
            let(:new_email) { 'new_requester@yopmail.com' }
            before { create_permissible_domain(ws_id: client.display_id, domains: ['yopmail.com']) }
            it 'creates ticket in that respective client' do
              params[:email] = new_email
              post :create, construct_params({}, params)
              expect(response).to have_http_status(:created)
              ticket_id = parsed_response.dig('ticket', 'id')
              expect(Account.current.user_emails.find_by(email: new_email)).to be_present
              expect(Account.current.tickets.find_by(display_id: ticket_id)).to be_present
            end
          end

          context 'when email domain does not match any existing permissble domains' do
            context 'when all clients have permissible domains' do
              before do
                allow_any_instance_of(Workspace).to receive(:primary?).and_return(true)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:all_workspaces_have_permissible_domains?).and_return(true)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain?).and_return(false)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:more_than_one_workspace_without_permissible_domain?).and_return(false)
              end

              it 'create contact and ticket in the primary client' do
                params[:email] = new_email
                post :create, construct_params({}, params)
                expect(response).to have_http_status(:created)

                # expected workspace
                expect(parsed_response.dig('ticket', 'workspace_id')).to be_eql(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

                # expected user
                user = Account.current.users.find_by(email: new_email)
                expect(user).to be_present
                expect(user.belongs_to_workspace?(Workspace.primary_workspace)).to be_truthy
              end
            end

            context 'when exactly one workspace is without permissible_domain' do
              before do
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:all_workspaces_have_permissible_domains?).and_return(false)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain?).and_return(true)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:more_than_one_workspace_without_permissible_domain?).and_return(false)
              end

              it 'create contact and ticket in client without permissible domain' do
                params[:email] = new_email
                post :create, construct_params({}, params)
                expect(response).to have_http_status(:created)

                # expected workspace
                ws_without_domain = Helpdesk::Email::Msp::DomainUtil.new.exactly_one_workspace_without_permissible_domain
                expect(parsed_response.dig('ticket', 'workspace_id')).to be_eql(ws_without_domain.display_id)

                # expected user
                user = Account.current.users.find_by(email: new_email)
                expect(user).to be_present
                expect(user.belongs_to_workspace?(ws_without_domain)).to be_truthy
              end
            end

            context 'when there is more than one workspace without permissible domain' do
              before do
                allow_any_instance_of(Workspace).to receive(:primary?).and_return(true)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:all_workspaces_have_permissible_domains?).and_return(false)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain?).and_return(false)
                allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:more_than_one_workspace_without_permissible_domain?).and_return(true)
              end

              it 'create contact and ticket in the primary client' do
                params[:email] = new_email
                post :create, construct_params({}, params)
                expect(response).to have_http_status(:created)

                # expected workspace
                expect(parsed_response.dig('ticket', 'workspace_id')).to be_eql(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

                # expected user
                user = Account.current.users.find_by(email: new_email)
                expect(user).to be_present
                expect(user.belongs_to_workspace?(Workspace.primary_workspace)).to be_truthy
              end
            end
          end
        end
      end
    end

    # in MSP, group is global
    describe 'group cases' do
      context 'when valid group_id is given' do
        let(:group) { create_group(@account, { name: Faker::Name.name }) }
        it 'creates a ticket with respective group_id' do
          params[:group_id] = group.id
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:created)
          expect(parsed_response.dig('ticket', 'group_id')).to be_eql(group.id)
        end
      end

      context 'when invalid group_id is given' do
        let(:group) { create_group(@account, { name: Faker::Name.name }) }
        it 'does not create ticket and throws error message' do
          params[:group_id] = Faker::Number.number
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response.dig('errors', 0, 'message')).to be_eql('Invalid group_id')
        end
      end
    end

    # in MSP, department is local
    describe 'department cases' do
      context 'when valid department_id is given' do
        before { client.make_current }
        let(:department) {  FactoryBot.create(:ws_department) }
        it 'creates a ticket with respective department_id' do
          params[:department_id] = department.id
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:created)
          expect(parsed_response.dig('ticket', 'department_id')).to be_eql(department.id)
        end
      end

      context 'when another clients department_id is given' do
        let(:department) {  FactoryBot.create(:ws_department, workspace_id: another_client.display_id) }
        it 'does not create ticket and throws error' do
          params[:department_id] = department.id
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response.dig('errors', 0, 'message')).to be_eql('The given Department is not associated with the client')
        end
      end
    end

    # in MSP, email_config_id is global and local
    describe 'email_config_id cases' do
      context 'when valid local email_config_id is given' do
        let(:email_config) { create_email_config({ workspace_id: client.display_id }) }
        it 'creates a ticket with respective email_config_id' do
          params[:email_config_id] = email_config.id
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:created)
          expect(parsed_response.dig('ticket', 'email_config_id')).to be_eql(email_config.id)
        end
      end

      context 'when valid global email_config_id is given' do
        let(:global_email_config) { create_email_config({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }
        it 'creates a ticket with respective email_config_id' do
          params[:email_config_id] = global_email_config.id
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:created)
          expect(parsed_response.dig('ticket', 'email_config_id')).to be_eql(global_email_config.id)
        end
      end

      context 'when another clients email_config_id is given' do
        let(:email_config) { create_email_config({ workspace_id: another_client.display_id }) }
        it 'creates a ticket with respective department_id' do
          params[:email_config_id] = email_config.id
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response.dig('errors', 0, 'message')).to be_eql('The given email_config is not associated with the client')
        end
      end
    end

    # in MSP, requester_id can be agent or requester. If requester, then it should belong to client
    describe 'requester_id cases' do
      context 'when requester_id of same client is given' do
        before { client.workspace_users.create(user_id: requester.id) }
        it 'creates ticket with respective requester_id' do
          params[:requester_id] = requester.id
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:created)
          expect(parsed_response.dig('ticket', 'requester_id')).to be_eql(requester.id)
        end
      end

      context 'when requester_id of another_client client is given' do
        before { another_client.workspace_users.create(user_id: requester.id) }
        it 'creates ticket with respective requester_id' do
          params[:requester_id] = requester.id
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response.dig('errors', 0, 'message')).to be_eql('The given contact is not associated with the client')
        end
      end

      context 'when invalid requester_id is given' do
        it 'creates ticket with respective requester_id' do
          params[:requester_id] = 'invalid'
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response.dig('errors', 0, 'message')).to be_eql('The value provided is of type String.It should be of type Positive Integer')
        end
      end
    end

    # in MSP, email related cases
    describe 'email cases' do
      before { allow_any_instance_of(Workspace).to receive(:primary?).and_return(false) }
      let(:requester) { add_new_user(@account, {workspace_id: client.display_id}) }
      context 'when existing requester email of same client is given' do
        it 'creates ticket with respective requester_id' do
          params[:email] = requester.email
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:created)
          expect(parsed_response.dig('ticket', 'requester_id')).to be_eql(requester.id)
        end
      end

      context 'when existing requester email of another_client client is given' do
        it 'does not create ticket and throws error' do
          params[:workspace_id] = another_client.display_id
          params[:email] = requester.email
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response.dig('errors', 0, 'message')).to be_eql('This contact is already mapped to another client. Check the email address and try again')
        end
      end

      context 'when existing requester of another_client client is given with primary client' do
        it 'does not create ticket and throws error' do
          params[:workspace_id] = ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
          params[:email] = requester.email
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response.dig('errors', 0, 'message')).to be_eql('This contact is already mapped to another client. Check the email address and try again')
        end
      end

      context 'when new user email is given with primary client(workspace_id)' do
        let(:new_email) { 'new_requester@yopmail.com' }
        it 'should create a ticket' do
          params[:email] = new_email
          post :create, construct_params({}, params)
          expect(response).to have_http_status(:created)
          tkt = Account.current.tickets.find_by(display_id: parsed_response.dig('ticket', 'id'))
          expect(tkt.requester.email).to be_eql(new_email)
          expect(tkt.requester.belongs_to_workspace?(client)).to be_truthy
        end
      end

      context 'when new user email is given with non primary client(workspace_id)' do
        let(:new_email) { 'new_requester@yopmail.com' }

        context 'when the client does not have email domains associated with it' do
          context 'when requester domain is in different client domain list' do
            before { create_permissible_domain(ws_id: another_client.display_id, domains: ['yopmail.com']) }
            it 'does not create ticket and throws error' do
              params[:email] = new_email
              post :create, construct_params({}, params)
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response.dig('errors', 0, 'message')).to be_eql('This email domain is already mapped to another client. Check the email address and try again')
            end
          end

          context 'when requester domain is not part of any client domain list' do
            it 'creates ticket and contact' do
              params[:email] = new_email
              post :create, construct_params({}, params)
              expect(response).to have_http_status(:created)
              ticket_id = parsed_response.dig('ticket', 'id')
              expect(Account.current.user_emails.find_by(email: new_email)).to be_present
              expect(Account.current.tickets.find_by(display_id: ticket_id)).to be_present
            end
          end
        end

        context 'when the client has email domains associated with it' do
          before do
            allow_any_instance_of(Workspace).to receive(:email_domains).and_return(['yopmail.com'])
          end
          context 'when requester email domain matches client domain list' do
            it 'create contact and ticket in the respective client' do
              params[:email] = 'new_user@yopmail.com'
              post :create, construct_params({}, params)
              expect(response).to have_http_status(:created)
              ticket_id = parsed_response.dig('ticket', 'id')
              expect(Account.current.tickets.find_by(display_id: ticket_id)).to be_present
            end
          end

          context 'when requester email domain does not match client domain list' do
            context 'when domain is not mapped to any client' do
              it 'creates ticket successfully (unmapped domains are allowed)' do
                params[:email] = 'new_user@unmapped-domain.com'
                post :create, construct_params({}, params)
                expect(response).to have_http_status(:created)
                ticket_id = parsed_response.dig('ticket', 'id')
                expect(Account.current.tickets.find_by(display_id: ticket_id)).to be_present
                expect(Account.current.user_emails.find_by(email: 'new_user@unmapped-domain.com')).to be_present
              end
            end

            context 'when domain is mapped to another client' do
              before do
                create_permissible_domain(ws_id: another_client.display_id, domains: ['other-client-domain.com'])
              end
              it 'does not create ticket and throws error' do
                params[:email] = 'new_user@other-client-domain.com'
                post :create, construct_params({}, params)
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response.dig('errors', 0, 'message')).to be_eql('This email domain is already mapped to another client. Check the email address and try again')
              end
            end
          end
        end
      end
    end

    describe 'child_ticket_create' do
      let(:client) { Workspace.primary_workspace }
      let(:requester) { add_new_user(@account, {workspace_id: client.display_id}) }
      context 'when workspace_id of child ticket is different from parent ticket' do
        let(:parent_ticket) { create_ticket(workspace_id: client.display_id) }
        it 'does not create child ticket and it throws error' do
          params = ticket_params_hash
          params[:requester_id] = requester.id
          params[:workspace_id] = another_client.display_id
          post :create, construct_params({ actual_action: 'create_child_ticket', id: parent_ticket.display_id }, params)
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response.dig('errors', 0, 'message')).to be_eql('Child ticket must belong to the same client (workspace_id) as the parent')
        end
      end

      context 'when workspace_id of child ticket is same as parent ticket' do
        let(:parent_ticket) { create_ticket(workspace_id: client.display_id) }
        it 'creates child ticket and it throws error' do
          params = ticket_params_hash
          params[:requester_id] = requester.id
          params[:workspace_id] = client.display_id
          post :create, construct_params({ actual_action: 'create_child_ticket', id: parent_ticket.display_id }, params)
          expect(response).to have_http_status(:created)
        end
      end
    end

    describe 'Ticket Create' do
      context 'when create a ticket with attachments and content type is multipart/form-data from public api' do
        let(:attachment_file_name) { 'attachment.txt' }
        it 'creates a ticket and return success' do
          @request.env['CONTENT_TYPE'] = 'multipart/form-data'
          params = { subject: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, type: 'Incident', source: 1, priority: 1, email: Faker::Internet.email,
                     workspace_id: client.display_id.to_s, attachments: ([fixture_file_upload("/#{attachment_file_name}", 'text/plain', :binary)]) }
          expect do
            post(:create, construct_params(params))
          end.to change(Helpdesk::Attachment, :count).by(1)
          expect(response).to have_http_status(:created)
          expect(parsed_response.dig('ticket', 'workspace_id')).to be(client.display_id)
          expect(Helpdesk::Attachment.find_by(attachable_type: 'Helpdesk::Ticket', attachable_id: Helpdesk::Ticket.last&.id)&.content_file_name).to eq(attachment_file_name)
        end
      end
    end
  end

  private

  def wrap_cname(params)
    { ticket: params }
  end

  def ticket_params_hash(options: {})
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    tags = [Faker::Name.name, Faker::Name.name]
    @create_group ||= create_group_with_agents(@account, agent_list: [@agent.id])
    params_hash = { email: email, description: description, subject: subject,
                      priority: 2, status: 2, type: options[:type] || 'Incident', responder_id: @agent.id, source: 1, tags: tags,
                      due_by: 14.days.since.iso8601, fr_due_by: 1.day.since.iso8601, group_id: @create_group.id, custom_fields: {} }
    params_hash
  end

  def create_permissible_domain(ws_id:, domains:)
    ws = Account.current.workspaces.find_by(display_id: ws_id)
    ws.helpdesk_permissible_domains.destroy_all
    ws.clear_helpdesk_permissible_domains_from_cache
    domains.each do |domain|
      domain_record = Account.current.helpdesk_permissible_domains.new
      domain_record.workspace_id = ws_id
      domain_record.domain = domain
      domain_record.save!
    end
  end
end
