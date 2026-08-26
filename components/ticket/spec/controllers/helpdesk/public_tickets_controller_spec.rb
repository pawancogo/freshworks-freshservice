require_relative '../../spec_helper'

describe Public::TicketsController do
  include TicketHelper
  include AttachmentHelper
  include RolesHelper
  include GroupHelper
  include NoteHelper

  setup :activate_authlogic

  before do
    @account.reload
    @test_ticket = create_ticket({ :status => 2 })
    stub_attachment_virus_check
  end

  describe "If access token of a ticket is valid" do
    context "For logged in agents" do
      it "must redirect to helpdesk/ticket/:id page" do
        log_in(@agent)
        access_token  =  @test_ticket.access_token
        get :show, params: {:id => access_token }
        response.should redirect_to(helpdesk_ticket_path(@test_ticket))
      end
    end
    context "For not logged in agents" do
      it "must render show template" do
        access_token  =  @test_ticket.access_token
        get :show, params: {:id => access_token }
        response.body.should =~ /#{@test_ticket.description}/
        response.body.should =~ /#{access_token}/
        response.should render_template :show
      end

      it "must render attachment in show template" do
        file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
        tkt_with_attachment = create_ticket({
            status: 2,
            attachments: {
              resource: file,
              description: Faker::Lorem.characters(number: 10)
            }
        })
        access_token = tkt_with_attachment.access_token
        get :show, params: { id: access_token }
        response.body.include?("helpdesk/attachments/#{tkt_with_attachment.attachment_ids.first}?access_token=#{access_token}")
        response.should render_template :show
      end
    end

    it "must render mobile ticket json for nmobile format" do
      access_token = @test_ticket.access_token
      note = @test_ticket.public_notes.build(user_id: @agent.id,
                                        account_id: @account.id,
                                        notable_type: 'Helpdesk::Ticket',
                                        note_body_attributes: {
                                          body: Faker::Lorem.paragraph,
                                          body_html: Faker::Lorem.paragraph,
                                        },
                                        incoming: true)
      note.save_note
      get :show, params: {id: access_token }, format: :nmobile
      response.body.should =~ /#{@test_ticket.description}/
    end
    
    context "For users" do
      it "must render show template " do
        access_token  =  @test_ticket.access_token
        get :show, params: {:id => access_token }
        response.body.should =~ /#{@test_ticket.description}/
        response.body.should =~ /#{access_token}/
        response.should render_template :show
      end
    end 
  end
  
  
  describe "If access token of a ticket is invalid" do
    it "must redirect to access denied" do
      access_token_in_valid = rand(36**32).to_s(36)
      get :show, params: {:id => access_token_in_valid }
      response.should redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE))
    end
  end

  describe "Security - Open Public Ticket URL cases - New Signup" do
    
    before_all do
      NewFeature.clear(:restrict_public_url)
      NewFeature.set_id(:restrict_public_url, -999999999999)
    end

    it "redirect to login page (WITHOUT USER LOGIN)- If restricted public ticket url" do
      UserSession.find&.destroy
      get :show, params: { :id => @test_ticket.access_token }
      response.should redirect_to support_login_path
    end

    it "redirect to helpdesk ticket page (WITH USER LOGIN & TICKET PERMISSION)- If restricted public ticket url" do
      log_in(@agent)
      get :show, params: { :id => @test_ticket.access_token }
      response.should redirect_to(helpdesk_ticket_path(@test_ticket))
    end

    it "redirect to public ticket page (WITH USER LOGIN & WITHOUT TICKET PERMISSION)- If restricted public ticket url" do
      restricted_role = create_ticket_restricted_role
      restricted_role_arr = [{ role_id: restricted_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
      restricted_agent = add_test_agent(@account, {user_roles_attributes: restricted_role_arr})
      log_in(restricted_agent)
      get :show, params: { :id => @test_ticket.access_token }
      response.body.should =~ /#{@test_ticket.description}/
      response.body.should =~ /#{@test_ticket.access_token}/
      response.should render_template :show
    end

    it "redirect to public ticket page - ( WITHOUT USER LOGIN ) - If open public url settings" do
      # setting flag for new signups should open public url access
      @account.enable_public_url!
      get :show, params: { :id => @test_ticket.access_token }
      response.body.should =~ /#{@test_ticket.description}/
      response.body.should =~ /#{@test_ticket.access_token}/
      response.should render_template :show
      @account.clear_public_url!
    end

  end

  describe "Security - Open Public Ticket URL cases - Older Accounts" do
    
    before_all do
      NewFeature.clear(:restrict_public_url)
      NewFeature.set_id(:restrict_public_url, 999999999999)
    end

    it "redirect to public url page - If public url is open by default" do
      get :show, params: { :id => @test_ticket.access_token }
      response.body.should =~ /#{@test_ticket.description}/
      response.body.should =~ /#{@test_ticket.access_token}/
      response.should render_template :show
    end

    it "redirect to helpdesk ticket page (WITH USER LOGIN & TICKET PERMISSION)- If public url is open by default" do
      log_in(@agent)
      get :show, params: { :id => @test_ticket.access_token }
      response.should redirect_to(helpdesk_ticket_path(@test_ticket))
    end

    it "redirect to public ticket page (WITH USER LOGIN & WITHOUT TICKET PERMISSION)- If restricted public ticket url" do
      restricted_role = create_ticket_restricted_role
      restricted_role_arr = [{ role_id: restricted_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
      restricted_agent = add_test_agent(@account, {user_roles_attributes: restricted_role_arr})
      log_in(restricted_agent)
      get :show, params: { :id => @test_ticket.access_token }
      response.body.should =~ /#{@test_ticket.description}/
      response.body.should =~ /#{@test_ticket.access_token}/
      response.should render_template :show
    end

    it "redirect to login page - ( WITHOUT USER LOGIN ) - If restrict public url in settings" do
      # setting flag for new signups should open public url access
      UserSession.find&.destroy
      Account.current.enable_public_url!
      get :show, params: { :id => @test_ticket.access_token }
      response.should redirect_to support_login_path
    end
  end
  
  describe 'Public Ticket page lazy load notes' do
    before do
      @test_ticket.notes.destroy_all
      40.times do
        create_note({ source: @test_ticket.source, ticket_id: @test_ticket.id, body: Faker::Lorem.paragraph, user_id: @agent.id })
      end
      @test_ticket.reload
    end

    it 'should load ticket details without notes' do
      get :show, params: { id: @test_ticket.access_token }
      response.body.should =~ /#{@test_ticket.description}/
      response.body.should =~ /#{@test_ticket.access_token}/
      response.body.should_not =~ /#{@test_ticket.notes.first.body}/
      response.should render_template :show
    end

    it 'should load ticket details with all notes for Native mobile' do
      get :show, params: { id: @test_ticket.access_token }, format: :nmobile

      expect(response).to be_successful
      response_json = JSON.parse(response.body)
      @test_ticket.notes.count.should == response_json['public_notes'].size
    end

    it 'should load ticket details with 30 notes for Native mobile' do
      get :show, params: { id: @test_ticket.access_token, paginate: 'true' }, format: :nmobile

      expect(response).to be_successful
      response_json = JSON.parse(response.body)
      response_json['public_notes'].size.should == 30
    end
  end

  describe 'Restricted group on public ticket url' do
    before do
      @restrict_group = create_group(@account, {restricted: true})
      @secret_group_ticket = create_ticket({ status: 2 }, @restrict_group)
      @secret_group_ticket2 = create_ticket({ status: 2 }, @restrict_group)
      @view_ticket_role = create_role({ name: "View_Tkt_role #{(Time.now.to_f * 1000).to_i}",
                                        privilege_list: ["manage_tickets"]})
      @account.add_feature(:secret_groups)
      allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
      @restrict_group.reload
      @restrict_group.restricted = true
      @restrict_group.save(validate: false)
    end

    context "Restricted group ticket can be access" do
      it 'by requester' do
        requester = @secret_group_ticket.requester
        requester.clear_unaccessible_group_cache
        log_in(requester)
        access_token = @secret_group_ticket.access_token
        get :show, params: {id: access_token }
        response.body.should =~ /#{@secret_group_ticket.description}/
        response.body.should =~ /#{access_token}/
        response.should render_template :show
      end

      it 'by restricted group members' do
        group_role_arr = [{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
        group_view_agent = add_agent(@account, {user_roles_attributes: group_role_arr, group_id: @restrict_group.id })
        group_view_agent.clear_unaccessible_group_cache
        log_in(group_view_agent)
        access_token = @secret_group_ticket.access_token
        get :show, params: { id: access_token }
        response.should redirect_to(helpdesk_ticket_path(@secret_group_ticket))
      end

      it 'by approvers' do
        admin = get_admin
        log_in(admin)
        admin.clear_unaccessible_group_cache
        FactoryBot.create(:itil_approvals, user: @agent, member: admin, approvable_id: @secret_group_ticket.id, approvable_type: "Helpdesk::Ticket", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        access_token = @secret_group_ticket.access_token
        get :show, params: { id: access_token }
        response.body.should =~ /#{@secret_group_ticket.description}/
        response.body.should =~ /#{access_token}/
        response.should render_template :show
      end

      it 'by users with shared ticket access' do
        shared_user = add_test_agent(@account)
        log_in(shared_user)
        shared_user.clear_unaccessible_group_cache

        @secret_group_ticket.sharer_subscriptions.create(user_id: shared_user.id)

        access_token = @secret_group_ticket.access_token
        get :show, params: { id: access_token }
        response.body.should =~ /#{@secret_group_ticket.description}/
        response.body.should =~ /#{access_token}/
        response.should render_template :show
      end
    end

    context "Restricted group ticket can't be access" do
      it "by non group agent" do
        admin = get_admin
        admin.clear_unaccessible_group_cache
        log_in(admin)
        access_token = @secret_group_ticket2.access_token
        get :show, params: { id: access_token }
        response.should redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE))
      end
    end
  end

  describe 'Archived ticket access via public URL' do
    context 'when archived ticket is found by access_token' do
      it 'should call load_archived_associations when archived_ticket is found' do
        access_token = 'test_access_token_123'
        display_id = '12345'
        archived_ticket_entry = double(display_id: display_id)
        archived_ticket_object = double('ArchivedTicket', id: 1, display_id: display_id)

        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:schema_less_tickets).and_return(double(find_by: nil))
        allow(Account.current).to receive(:ticket_archival?).and_return(true)
        archived_tickets_relation = double('ArchivedTicketsRelation')
        exclude_archived_ws_relation = double('ExcludeArchivedWsRelation')
        allow(Account.current).to receive(:archived_tickets).and_return(archived_tickets_relation)
        allow(archived_tickets_relation).to receive(:exclude_archived_ws).and_return(exclude_archived_ws_relation)
        allow(exclude_archived_ws_relation).to receive(:find_by).with(access_token: access_token).and_return(archived_ticket_entry)
        allow(controller).to receive(:params).and_return({ id: access_token })

        expect(Helpdesk::Archived::Ticket).to receive(:load_archived_associations).with(display_id).and_return(archived_ticket_object)

        controller.send(:load_ticket)
        expect(controller.instance_variable_get(:@ticket)).to eq(archived_ticket_object)
      end
    end

    context 'when archived ticket is not found by access_token' do
      it 'should not call load_archived_associations when archived_ticket is nil' do
        access_token = 'invalid_access_token'

        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:schema_less_tickets).and_return(double(find_by: nil))
        allow(Account.current).to receive(:ticket_archival?).and_return(true)
        archived_tickets_relation = double('ArchivedTicketsRelation')
        exclude_archived_ws_relation = double('ExcludeArchivedWsRelation')
        allow(Account.current).to receive(:archived_tickets).and_return(archived_tickets_relation)
        allow(archived_tickets_relation).to receive(:exclude_archived_ws).and_return(exclude_archived_ws_relation)
        allow(exclude_archived_ws_relation).to receive(:find_by).with(access_token: access_token).and_return(nil)
        allow(controller).to receive(:params).and_return({ id: access_token })
        allow(controller).to receive(:access_denied).and_return(nil)

        expect(Helpdesk::Archived::Ticket).not_to receive(:load_archived_associations)

        controller.send(:load_ticket)
        expect(controller.instance_variable_get(:@ticket)).to be_nil
      end
    end

    context 'when ticket_archival is disabled' do
      it 'should not query archived_tickets when ticket_archival is false' do
        access_token = 'test_access_token'

        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:schema_less_tickets).and_return(double(find_by: nil))
        allow(Account.current).to receive(:ticket_archival?).and_return(false)
        allow(controller).to receive(:params).and_return({ id: access_token })
        allow(controller).to receive(:access_denied).and_return(nil)

        expect(Account.current).not_to receive(:archived_tickets)
        expect(Helpdesk::Archived::Ticket).not_to receive(:load_archived_associations)

        controller.send(:load_ticket)
        expect(controller.instance_variable_get(:@ticket)).to be_nil
      end
    end

    context 'when schema_less_ticket is found first' do
      it 'should not query archived_tickets when schema_less_ticket exists' do
        access_token = 'test_access_token'
        ticket = create_ticket({ status: 2 })
        schema_less_ticket = double(ticket: ticket)

        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:schema_less_tickets).and_return(double(find_by: schema_less_ticket))
        allow(ticket).to receive(:from_non_archived_ws).and_return(ticket)
        allow(controller).to receive(:params).and_return({ id: access_token })
        allow(Sharding).to receive(:run_on_replica).and_yield

        expect(Account.current).not_to receive(:archived_tickets)
        expect(Helpdesk::Archived::Ticket).not_to receive(:load_archived_associations)

        controller.send(:load_ticket)
        expect(controller.instance_variable_get(:@ticket)).to eq(ticket)
      end

      it 'should call from_non_archived_ws on ticket when schema_less_ticket.ticket exists' do
        access_token = 'test_access_token'
        ticket = create_ticket({ status: 2 })
        schema_less_ticket = double(ticket: ticket)

        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:schema_less_tickets).and_return(double(find_by: schema_less_ticket))
        allow(controller).to receive(:params).and_return({ id: access_token })
        allow(Sharding).to receive(:run_on_replica).and_yield

        expect(ticket).to receive(:from_non_archived_ws).and_return(ticket)

        controller.send(:load_ticket)
        expect(controller.instance_variable_get(:@ticket)).to eq(ticket)
      end

      it 'should return nil when ticket workspace is archived' do
        access_token = 'test_access_token'
        ticket = create_ticket({ status: 2 })
        schema_less_ticket = double(ticket: ticket)

        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:schema_less_tickets).and_return(double(find_by: schema_less_ticket))
        allow(controller).to receive(:params).and_return({ id: access_token })
        allow(controller).to receive(:access_denied).and_return(nil)
        allow(Sharding).to receive(:run_on_replica).and_yield

        expect(ticket).to receive(:from_non_archived_ws).and_return(nil)

        controller.send(:load_ticket)
        expect(controller.instance_variable_get(:@ticket)).to be_nil
      end

      it 'should handle nil ticket gracefully with safe navigation operator' do
        access_token = 'test_access_token'
        schema_less_ticket = double(ticket: nil)

        allow(controller).to receive(:current_account).and_return(Account.current)
        allow(Account.current).to receive(:schema_less_tickets).and_return(double(find_by: schema_less_ticket))
        allow(controller).to receive(:params).and_return({ id: access_token })
        allow(controller).to receive(:access_denied).and_return(nil)
        allow(Sharding).to receive(:run_on_replica).and_yield

        expect(Account.current).not_to receive(:archived_tickets)

        controller.send(:load_ticket)
        expect(controller.instance_variable_get(:@ticket)).to be_nil
      end
    end
  end
end
