require_relative '../../spec_helper'

RSpec.describe Ticket::SharersController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }

  include ::Ticket::TicketsTestHelper
  include WorkspacesHelper
  include WorkspaceHelper

  let(:ticket) { create_ticket }
  let(:user) { add_test_agent(@account) }
  let(:requester) { add_new_user(@account) }

  before(:each) do
    setup
    stub_private_api
    set_authorization_nil
  end

  def wrap_cname(params)
    { sharer: params }
  end

  describe 'index' do
    it 'get all the sharers of a ticket' do
      ticket.sharer_subscriptions.create(user_id: user.id)
      params = { ticket_id: ticket.display_id }
      get :index, controller_params(params)
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['sharers'].length).to eq(1)
    end

    it 'get all the sharers of a ticket making current api user as ticket sharer to have shared access enabled' do
      ticket.sharer_subscriptions.create(user_id: @agent.id)
      params = { ticket_id: ticket.display_id}
      get :index, controller_params(params)
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['sharers'].length).to be_eql(1)
    end

    it 'should not get sharers when invalid ticket id' do
      ticket.sharer_subscriptions.create(user_id: user.id)
      params = { ticket_id: Time.now.to_i}
      get :index, controller_params(params)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'create' do
    it 'should add new sharer to ticket' do
      post :create, construct_params({ ticket_id: ticket.display_id }, { sharer_ids: "#{user.id}" })
      expect(response).to have_http_status(:ok)
    end

    it 'should add new sharer to ticket with no notify' do
      ticket.sharer_subscriptions.create(user_id: user.id)
      post :create, construct_params({ ticket_id: ticket.display_id}, { sharer_ids: "#{user.id}" })
      expect(response).to have_http_status(:ok)
    end

    it 'should add new sharer to ticket multiple sharer_ids' do
      ticket.sharer_subscriptions.create(user_id: user.id)
      ticket.sharer_subscriptions.create(user_id: requester.id)
      allow(TicketConstants).to receive(:max_email_count).and_return(1)
      post :create, construct_params({ ticket_id: ticket.display_id}, { sharer_ids: "#{user.id}" })
      expect(response.status).to eq(400)
    end

    it 'should add new sharer to ticket share' do
      account_additional_settings = @account.account_additional_settings
      old_val = account_additional_settings
      account_additional_settings.additional_settings[:ticket_sharing_restricted_group_or_workspace] = true
      @account.account_additional_settings.save!
      @account.clear_account_additional_settings_from_cache
      post :create, construct_params({ ticket_id: ticket.display_id}, { sharer_ids: "#{user.id}" })
      expect(response).to have_http_status(:ok)
    ensure
      @account.account_additional_settings = old_val
      @account.account_additional_settings.save!
    end

    it 'should add new sharer to ticket restricted sharing disabled' do
      account_additional_settings = @account.account_additional_settings
      old_val = account_additional_settings
      account_additional_settings.additional_settings[:ticket_sharing_restricted_group_or_workspace] = false
      @account.account_additional_settings.save!
      @account.clear_account_additional_settings_from_cache
      post :create, construct_params({ ticket_id: ticket.display_id}, { sharer_ids: "#{user.id}" })
      expect(response).to have_http_status(:ok)
    ensure
      @account.account_additional_settings = old_val
      @account.account_additional_settings.save!
    end

    it 'should add new sharer to ticket restricted_entity_access disabled' do
      account_additional_settings = @account.account_additional_settings
      old_val = account_additional_settings
      account_additional_settings.additional_settings[:ticket_sharing_restricted_group_or_workspace] = false
      @account.account_additional_settings.save!
      @account.clear_account_additional_settings_from_cache
      allow(controller).to receive(:restricted_entity_access).and_return(false)
      post :create, construct_params({ ticket_id: ticket.display_id}, { sharer_ids: "#{user.id}"})
      expect(response).to have_http_status(:ok)
    ensure
      @account.account_additional_settings = old_val
      @account.account_additional_settings.save!
    end

    it 'should not create when no sharer info' do
      allow(controller).to receive(:add_sharer_info).and_return(false)
      post :create, construct_params({ ticket_id: ticket.display_id}, { sharer_ids: "#{user.id}"})
      expect(response).to have_http_status(:internal_server_error)
    end

    it 'create when sharer ids are blank' do
      post :create, construct_params({ ticket_id: ticket.display_id}, { sharer_ids: ''})
      expect(response).to have_http_status(:ok)
    end

    it('share ticket to user if max share limit not reached') do
      share_to_user = add_new_user(@account, { active: true } )
      test_ticket = create_ticket({ status: 2, requester_id: @account.users.first.id })
      post :create, construct_params({ ticket_id: test_ticket.display_id, sharer_ids: share_to_user.id.to_s})
      assert_response(200)
    end

    it('render error if sharing ticket to more than 50 user') do
      sharers_user_ids = @account.users.map(&:id)
      users_count = sharers_user_ids.length
      # create more than 50 users
      (users_count .. 52).each do
        sharers_user_ids << add_new_user(@account, { active: true } ).id
      end
      test_ticket = create_ticket({ status: 2, requester_id: sharers_user_ids.first })
      post :create, construct_params({ ticket_id: test_ticket.display_id, sharer_ids: sharers_user_ids.join(',')})
      assert_response(400)
      error_message = JSON.parse(response.body)['errors'][0]['message']
      expect(error_message).to eq(I18n.t('portal.max_sharer_emails_added'))
    end

  end

  describe 'destroy' do
    it 'should destroy one sharer' do
      ticket.sharer_subscriptions.create(user_id: user.id)
      delete(:destroy, controller_params(id: "#{user.id}", ticket_id: ticket.display_id))
      expect(response).to have_http_status(204)
    end

    it 'should not destroy when invalid sharer is passed' do
      delete(:destroy, controller_params(id: "#{user.id}", ticket_id: ticket.display_id))
      expect(response).to have_http_status(:not_found)
    end

    it 'should not destroy when error in save' do
      ticket.sharer_subscriptions.create(user_id: user.id)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:save).and_return(false)
      delete(:destroy, controller_params(id: "#{user.id}", ticket_id: ticket.display_id))
      expect(response).to have_http_status(:internal_server_error)
    end
  end

  describe 'email notification' do
    it 'should not send email notification if Sharer not found' do
      put(:email_notification, controller_params(id: "#{user.id}", ticket_id: ticket.display_id))
      expect(response).to have_http_status(:not_found)
    end

    it 'should send email notification if Sharer has notification enabled' do
      ticket.sharer_subscriptions.create(user_id: user.id)
      put(:email_notification, construct_params({ ticket_id: ticket.display_id, id:"#{user.id}"}, { enabled: true}))
      expect(response).to have_http_status(:ok)
    end

    it 'should send email notification if Sharer is current agent and has notification enabled' do
      ticket.sharer_subscriptions.create(user_id: @agent.id)
      put(:email_notification, construct_params({ ticket_id: ticket.display_id, id:"#{@agent.id}"}, { enabled: true}))
      expect(response).to have_http_status(:ok)
    end

    it 'should not send email notification if error in saving ticket' do
      ticket.sharer_subscriptions.create(user_id: user.id)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:save).and_return(false)
      put(:email_notification, construct_params({ ticket_id: ticket.display_id, id:"#{user.id}"}, { enabled: true}))
      expect(response).to have_http_status(:internal_server_error)
    end

    it 'should send email notification if Sharer has notification disabled but ccmail doesnot contains sharer email' do
      ticket.sharer_subscriptions.create(user_id: user.id)
      put(:email_notification, construct_params({ ticket_id: ticket.display_id, id:"#{user.id}"}, { enabled: false}))
      expect(response).to have_http_status(:ok)
    end

    it 'should send notification to others if Sharer has notification disabled but ccmail contains sharer email' do
      ticket.sharer_subscriptions.create(user_id: user.id)
      ticket.cc_email = Helpdesk::Ticket.default_cc_hash.merge(cc_emails: [user.email], fwd_emails: [], reply_cc: ['test@example.com'])
      ticket.save!
      put(:email_notification, construct_params({ ticket_id: ticket.display_id, id:"#{user.id}"}, { enabled: false}))
      expect(response).to have_http_status(:ok)
    end

    it 'should send notification to others if Sharer has notification disabled but ccmail contains sharer email' do
      ticket.sharer_subscriptions.create(user_id: user.id)
      ticket.cc_email = Helpdesk::Ticket.default_cc_hash.merge(cc_emails: [user.email, 'test2@example.com', 'test3@example.com'], fwd_emails: [], reply_cc: ['test@example.com'])
      ticket.save!
      allow(TicketConstants).to receive(:max_email_count).and_return(2)
      put(:email_notification, construct_params({ ticket_id: ticket.display_id, id:"#{user.id}"}, { enabled: true}))
      expect(response.status).to eq(422)
    end
  end

  describe 'auto suggest' do
    it 'should not send email notification if Sharer not found' do
      put(:email_notification, controller_params(id: "#{user.id}", ticket_id: ticket.display_id))
      expect(response).to have_http_status(:not_found)
    end

    it 'should not auto suggest if requester is having access' do
      note_body_text = Faker::Lorem.sentence
      note_params = {
                  to_emails: requester.email,
                  note_body_attributes:  {body: note_body_text, body_html: "<div>#{note_body_text}</div>" },
                  source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
                  account_id: ticket.account.id,
                  user_id: requester.id
              }
      note = ticket.notes.build(note_params)
      note.save_note
      params = { ticket_id: ticket.display_id, conversation_id: note.id }
      allow_any_instance_of(User).to receive(:support_ticket_accessible_without_share?).and_return(true)
      get(:auto_suggest, controller_params(params))
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['users'].length).to be_eql(0)
    end

    it 'should not auto suggest if agent is having access' do
      note_body_text = Faker::Lorem.sentence
      note_params = {
                  to_emails: user.email,
                  note_body_attributes:  {body: note_body_text, body_html: "<div>#{note_body_text}</div>" },
                  source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
                  account_id: ticket.account.id,
                  user_id: user.id
              }
      note = ticket.notes.build(note_params)
      note.save_note
      params = { ticket_id: ticket.display_id, conversation_id: note.id }
      allow(controller).to receive(:verify_ticket_permission).and_return(true)
      get(:auto_suggest, controller_params(params))
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['users'].length).to be_eql(0)
    end

    it 'should not auto suggest if user has no restricted access and ticket sharing for group is disabled in additional settings' do
      note_body_text = Faker::Lorem.sentence
      note_params = {
                  to_emails: user.email,
                  note_body_attributes: {body: note_body_text, body_html: "<div>#{note_body_text}</div>" },
                  source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
                  account_id: ticket.account.id,
                  user_id: user.id
              }
      note = ticket.notes.build(note_params)
      note.save_note
      params = { ticket_id: ticket.display_id, conversation_id: note.id}
      allow(controller).to receive(:restricted_entity_access).and_return(false)
      account_additional_settings = @account.account_additional_settings
      old_val = account_additional_settings
      account_additional_settings.additional_settings[:ticket_sharing_restricted_group_or_workspace] = false
      @account.account_additional_settings.save!
      @account.clear_account_additional_settings_from_cache
      get(:auto_suggest, controller_params(params))
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['users'].length).to be_eql(0)
    ensure
      @account.account_additional_settings = old_val
      @account.account_additional_settings.save!
    end

    it 'should not auto suggest on other than notes' do
      note_body_text = Faker::Lorem.sentence
      note_params = {
                  to_emails: user.email,
                  note_body_attributes: {body: note_body_text, body_html: "<div>#{note_body_text}</div>" },
                  source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['feedback'],
                  account_id: ticket.account.id,
                  user_id: user.id
              }
      note = ticket.notes.build(note_params)
      note.save_note
      params = { ticket_id: ticket.display_id, conversation_id: note.id}
      get(:auto_suggest, controller_params(params))
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['users'].length).to be_eql(0)
    end

    it 'should auto suggest when its restricted acc' do
      ws_role = create_role({ privilege_list: [:edit_ticket_properties, :manage_tickets] })
      @accessible_workspace, @inaccessible_workspace = create_workspaces, create_workspaces
      @another_accessible_workspace = create_workspaces
      ws_info = {
          workspace_info: [
              { workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ws_role.id }] }
          ]
      }
      @esm_agent = add_test_esm_agent(@account, ws_info)
      allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(@account.priority_matrix_values_from_cache)
      ticket = create_ticket(workspace_id:@accessible_workspace.display_id)
      note_body_text = Faker::Lorem.sentence
      note_params = {
                  to_emails: user.email,
                  note_body_attributes: {body: note_body_text, body_html: "<div>#{note_body_text}</div>" },
                  source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
                  account_id: ticket.account.id,
                  user_id: user.id
              }
      note = ticket.notes.build(note_params)
      note.save_note
      params = { ticket_id: ticket.display_id, conversation_id:note.id}
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@esm_agent.single_access_token, 'X')
      get(:auto_suggest, controller_params(params))
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['users'].length).to be_eql(1)
    end

    it 'should auto suggest on feedback restricted acc extra' do
      ws_role = create_role({ privilege_list: [:edit_ticket_properties, :manage_tickets] })
      @accessible_workspace, @inaccessible_workspace = create_workspaces, create_workspaces
      @another_accessible_workspace = create_workspaces
      ws_info = {
          workspace_info: [
              { workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ws_role.id }] }
          ]
      }
      @esm_agent = add_test_esm_agent(@account, ws_info)
      allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(@account.priority_matrix_values_from_cache)
      ticket = create_ticket(workspace_id:@accessible_workspace.display_id)
      note_body_text = Faker::Lorem.sentence
      note_params = {
                  to_emails: user.email,
                  note_body_attributes: {body: note_body_text, body_html: "<div>#{note_body_text}</div>" },
                  source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
                  account_id: ticket.account.id,
                  user_id: user.id
              }
      note = ticket.notes.build(note_params)
      note.save_note
      params = { ticket_id: ticket.display_id, conversation_id:note.id}
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@esm_agent.single_access_token, 'X')
      get(:auto_suggest, controller_params(params))
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['users'].length).to be_eql(1)
    end

    it 'auto suggest on note restricted acc with support ticket access for user enabled' do
      ws_role = create_role({ privilege_list: [:edit_ticket_properties, :manage_tickets] })
      @accessible_workspace, @inaccessible_workspace = create_workspaces, create_workspaces
      @another_accessible_workspace = create_workspaces
      ws_info = {
          workspace_info: [
              { workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ws_role.id }] }
          ]
      }
      @esm_agent = add_test_esm_agent(@account, ws_info)
      allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(@account.priority_matrix_values_from_cache)
      ticket = create_ticket({workspace_id: @accessible_workspace.display_id, requester_id: requester.id})
      note_body_text = Faker::Lorem.sentence
      note_params = {
                  to_emails: requester.email,
                  note_body_attributes: {body: note_body_text, body_html: "<div>#{note_body_text}</div>" },
                  source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
                  account_id: ticket.account.id,
                  user_id: requester.id
              }
      note = ticket.notes.build(note_params)
      note.save_note
      params = { ticket_id: ticket.display_id, conversation_id:note.id}
      allow_any_instance_of(Account).to receive(:object_workspace_access).and_return(true)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@esm_agent.single_access_token, 'X')
      get(:auto_suggest, controller_params(params))
      expect(response).to have_http_status(:ok)
    end

    it 'auto suggest on note restricted acc with support ticket access for user disabled' do
      ws_role = create_role({ privilege_list: [:edit_ticket_properties, :manage_tickets] })
      @accessible_workspace, @inaccessible_workspace = create_workspaces, create_workspaces
      @another_accessible_workspace = create_workspaces
      ws_info = {
          workspace_info: [
              { workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ws_role.id }] }
          ]
      }
      @esm_agent = add_test_esm_agent(@account, ws_info)
      allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(@account.priority_matrix_values_from_cache)
      ticket = create_ticket(workspace_id: @accessible_workspace.display_id)
      note_body_text = Faker::Lorem.sentence
      note_params = {
                  to_emails: requester.email,
                  note_body_attributes: {body: note_body_text, body_html: "<div>#{note_body_text}</div>" },
                  source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
                  account_id: ticket.account.id,
                  user_id: requester.id
              }
      note = ticket.notes.build(note_params)
      note.save_note
      params = { ticket_id: ticket.display_id, conversation_id:note.id}
      allow_any_instance_of(Account).to receive(:object_workspace_access).and_return(true)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@esm_agent.single_access_token, 'X')
      get(:auto_suggest, controller_params(params))
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['users'].length).to be_eql(1)
    end
  end
end
