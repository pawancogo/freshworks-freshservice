require 'spec_helper'
require 'sidekiq/testing'
require 'authlogic/test_case'
require_relative '../../../components/ticket/spec/helpers/ticket/archival_helper.rb'

describe Itil::ApprovalsController do
	include TicketHelper
	include UsersHelper
	include Itil::ItilModuleHelper
	include Itil::ChangeHelper
	include AttachmentHelper
	include RolesHelper
	include MobileHelper
	include WorkflowsHelper
	include WorkspaceHelper
	include ::Ticket::ArchivalHelper
	include Itil::ApprovalHelperMethods
	include ControllerTestHelper

    setup :activate_authlogic

    before(:each) { log_in(@agent) }

	let(:users) { (1..(@users_count || 2)).inject([]) { |result| result << add_new_user(@account) } }

	let(:cab) { create_itil_cab }

	let(:change) { create_change }
	let(:ticket) { create_ticket(:ticket_type => 'Service Request') }
	let(:non_acl_role) do
		non_acl_role_params = { name: "Ticket_Role_With_Restricted_Access#{(Time.now.to_f * 1000).to_i}",
        		privilege_list: %w(manage_tickets edit_ticket_properties), modules_scope: { 'tickets_scope' => '2' } }
    create_role(non_acl_role_params)
	end
	let(:non_acl_agent) { add_test_agent(@account, { role: non_acl_role.id }) }
	let(:acl_role) do
		acl_role_params = { name: "Ticket_Role_With_Restricted_Access#{(Time.now.to_f * 1000).to_i}",
        			privilege_list: %w(manage_tickets edit_ticket_properties) }
    create_role(acl_role_params)
	end
	let(:acl_agent) do
		acl_role_arr = [{ role_id: acl_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]
		add_test_agent(@account, { user_roles_attributes: acl_role_arr })
	end

  def create_approval(params)
    parameters = { approvable_id: if params[:approvable_type].eql?("Itil::Change") then
                                    params[:approvable_id] or create_change.id
                                  else
                                    params[:approvable_id] or create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST)).id
                                  end,
                   member_id: params[:member_id], delegatee_id: ((params[:delegatee_id] or User.first.id)), deleted: false, approval_status: ((params[:status] or Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])), approvable_type: ((params[:approvable_type] or "Helpdesk::Ticket")), approval_type: ((params[:approval_type] or 1)) }
    FactoryBot.create(:itil_approvals, parameters)
  end

	before do
		@user = add_new_user(@account)
		@user_agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
		stub_attachment_virus_check
	end

	describe "index" do

		before(:each) do
			FactoryBot.create(:itil_approvals,
				user: @agent,
				member: @user,
				approvable_id: change.id,
				approval_type: 1,
				level_id: 1)
		end

			it 'should not render approvals format nmobile' do
			 	log_in(acl_agent)
	      get :index, params: { type: 'ticket', id: ticket.display_id }, format: 'nmobile'
	      expect(JSON.parse(response.body)).to eq({ 'access_denied' => true })
	    end

	    it "should render approvals format nmobile" do
	      get :index, params: { type: "itil_change", id: change.display_id }, format: 'nmobile'
	      expect(response).to be_successful
	      response.body.should =~ /#{@user.id}/
	    end

		it 'should not load the item with unsupported type' do
			get :index, params: { type: 'dummy_type' }, format: 'json'
			error_msg = "#{ I18n.t('unsupported_type') } - #{ %w[ticket itil_change].join(',') }"
			expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
			expect(parsed_response['error']).to(eq(error_msg))
		end
			it "should render approvals format nmobile" do
				allow_any_instance_of(Account).to receive(:has_admin_tasks).and_return(true)

				allow_any_instance_of(Itil::ApprovalsController).to receive(:allowed_to_access?).and_return(true)
				allow_any_instance_of(Itil::ApprovalsController).to receive(:check_user_workspace).and_return(true)
				allow_any_instance_of(Itil::ApprovalsController).to receive(:accessible_workspace).and_return(true)
				ws = Workspace.primary_workspace
				allow_any_instance_of(Itil::ChangeCustField).to receive(:workspace).and_return(ws)
				chng = create_change(workspace_id: ws.display_id)
				FactoryBot.create(:itil_approvals,
					user: @agent,
					member: @user,
					approvable_id: chng.id,
					approval_type: 1,
					level_id: 1)
				get :index, params: { type: "itil_change", id: chng.display_id, workspace_id: ws.display_id}, format: 'nmobile'
				expect(response).to be_successful
				response.body.should =~ /#{@user.id}/
			end

	end

  describe 'Archived Tickets' do
  	before(:each) do
  		@ticket = create_ticket({requester_id: @user.id, ticket_type: "Service Request"})
			@approval = create_approval(approvable_id: @ticket.id, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone))
		end

  	it "Should render approvals of archived ticket" do
      Sidekiq::Testing.inline! do
      	stub_archived_lego_record(@ticket.id)
	      get :index, params: { type: "ticket", id: @ticket.display_id }, format: 'nmobile'
	      expect(response).to be_successful
	      response.body.should =~ /#{@approval.id}/
	    end
	  end
  end

	describe "#get_group_members" do

		before_all do
		 @users_count = 2
		 FactoryBot.create(:itil_approvals,
				user: @agent,
				member: users.first,
				approvable_id: change.id,
				approval_type: 1,
				level_id: 1)
		end

		before(:each) { cab.populate_agents(:agent_list => "#{users.collect(&:id).join(',')}") }

  end

		describe "#get_service_owners" do
			before_all do
				@ci = @account.ci_types.services.config_items.create(name: Faker::Name.name)
				@ci.agent = @account.agents.first.user
				@ci.save
				@change = create_change
				@change.update({ 'cmdb_requests_attributes' => { 'item_ids' => @ci.id.to_s, 'type' => '3' } })
				@change.save
      end

			it "should send approval request" do
				get :get_service_owners, params: { type: "itil_change", id: @change.display_id }, format: "json"
				expect(response).to be_successful
				response_json = JSON.parse(response.body)
				response_json[0]["id"].should be_eql @ci.agent_id
			end

			it 'should get service owners when change is aleady approved' do
				allow_any_instance_of(Cmdb::ConfigItem).to receive(:agent).and_return(users.first)
				FactoryBot.create(:itil_approvals,
									user: @ci.agent,
									member: users.first,
									approvable_id: @change.id,
									approvable_type: "Itil::Change",
									approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone),
									level_id: 1,
									approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
								)
				get :get_service_owners, params: { type: "itil_change", id: @change.display_id }, format: "json"
				expect(response).to be_successful
				parsed_response[0]['id'].should be_eql(users.first.id)
				parsed_response[0]['selected'].should be_truthy
			end

			it "should not send approval request when agent is not present" do
				allow_any_instance_of(Cmdb::ConfigItem).to receive(:agent).and_return(nil)
				get :get_service_owners, params: { type: "itil_change", id: @change.display_id }, format: "json"
				expect(response).to be_successful
				parsed_response.should be_empty
			end
		end

	describe "#send" do

		describe "#send_approval_email" do

			before(:each) { cab.populate_agents(:agent_list => "#{users.collect(&:id).join(',')}") }

			context "when member_id array is not empty" do

        it "should send approval request" do
          Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            post :send_approval_email, params: { member_list: users.collect(&:id), id: change.display_id, type: "itil_change", approval_type: "1" }, format: 'js'
            change.reload
            @approvals = change.approvals
            response.should render_template "itil/public/approvals/_send_approval"
          end
        end

        it "should send approval request old approvals approval type update " do
          FactoryBot.create(:itil_approvals,
                             user: @agent,
                             member: users.first,
                             approvable_id: change.id,
                             approvable_type: "Itil::Change",
                             approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone),
                             level_id: 1,
                             approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
          post :send_approval_email, params: { :member_list => [users[1].id], :id => change.display_id, :type => "itil_change", :approval_type => "2" }, :format => 'js'
          change.reload
          @approvals = change.approvals
          @approvals.each do |approval|
            assert_equal approval.approval_type, 2
          end
          response.should render_template "itil/public/approvals/_send_approval"
				end

				it "should send approval request json" do
					Sidekiq::Worker.clear_all
					Sidekiq::Testing.fake! do
						post :send_approval_email, params: { member_list: users.collect(&:id), id: change.display_id, type: "itil_change", approval_type: "1" }, format: 'json'
						change.reload
						@approvals = change.approvals
						json_response["success"].should be_truthy
					end
				end

				it "should not send approval request if approval is frozen" do
					field_name = Itil::ChangeConstants::APPROVAL_FREEZE_CONFIG[:new_approval][0]
					allow_any_instance_of(Itil::Change).to receive(:get_frozen_fields).and_return([Itil::ChangeConstants::APPROVAL_FREEZE_CONFIG[:new_approval][1]])
					post :send_approval_email, params: { :member_list => users.collect(&:id), :id => change.display_id, :type => "itil_change", :approval_type => "1" }, :format => 'json'
					change.reload
					change.approvals.should be_empty
					json_response["success"].should false
					json_response["error"].should be_eql I18n.t("change_lifecycle.frozen_field_error", field: I18n.t(field_name))
				end

				it "should send approval via Itil Notifier" do
					new_change = create_change({ owner_id: @agent.id })
					expect(Itil::Notifier).to receive(:send_with_sidekiq).at_least(:once)
					post :send_approval_email, params: { member_list: users.collect(&:id), id: new_change.display_id, type: "itil_change", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone) }, format: 'json'
					parsed_response['success'].should be_truthy
				end
			end

			context "when member_id array is empty" do

				it "should send render nothing" do
					post :send_approval_email, params: { :member_list => [], :id => change.display_id, :type => "itil_change",:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone) }, :format => 'js'
					response.body.should be_blank
				end

			end

			context "when invalid data" do

 				it "should do nothing and raise exception" do
					allow_any_instance_of(Itil::Approval).to receive(:save!).and_raise('Exception')
					post :send_approval_email, params: { :member_list => users.collect(&:id), :id => change.display_id, :type => "itil_change",:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone) }, :format => 'js'
					change.approvals.should be_empty
				end


				it "should  handle false response format js" do
					post :send_approval_email, params: { :member_list => [], :id => change.display_id, :type => "itil_change",:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone) }, :format => 'js'
					change.approvals.should be_empty
				end

				it "should handle false response format json" do
					post :send_approval_email, params: { :member_list => [], :id => change.display_id, :type => "itil_change",:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone) }, :format => 'js'
					change.approvals.should be_empty
				end

				it "should handle false response format nmobile" do
					post :send_approval_email, params: { member_list: [], id: change.display_id, type: "itil_change", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone) }, format: 'nmobile'
					response.body.should =~ /false/
					change.approvals.should be_empty
				end

			end

			context 'when approval type is changed from agent change portal' do
				it 'should update approval type attribute' do
					put :send_approval_email, params: { approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
																		member_list: users.collect(&:id),
																		id: change.display_id,
																		type: 'itil_change' },
																		format: 'js'
					change.remove_instance_variable(:@approval_level)
					expect(change.reload.approval_type).to eq(Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone))
				end
			end

			describe 'workspace privilege check for send_approval_email' do
				context 'when agent without edit_changes privilege in a workspace tries to send_approval_email it should not allow the agent send approval email and return access_denied' do
					it 'for a change in that workspace' do
						it_agent_role_id = Role.find_by(name: 'IT Agent').id
						test_role_id = create_role(privilege_list: %w[manage_tickets]).id
						test_workspace = create_workspaces({template_type: 1})
						Workspace.primary_workspace.make_current
						ws_info = {
							workspace_info: [
								{ workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [], roles: [{ role_id: it_agent_role_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] },
								{ workspace_id: test_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
							]
						}
						test_agent = add_test_esm_agent(@account, ws_info)
						test_change = create_change({ workspace_id: test_workspace.display_id })
						login_as(test_agent)

						post :send_approval_email, params: { member_list: users.collect(&:id), id: test_change.display_id, type: 'itil_change', approval_type: '1' }, format: 'json'

						response.body.should be_eql "{\"access_denied\":true}".freeze
					end
				end

				it 'for a ticket in that workspace' do
					it_agent_role_id = Role.find_by(name: 'IT Agent').id
					test_role_id = create_role(privilege_list: %w[manage_tickets]).id
					test_workspace = create_workspaces
					Workspace.primary_workspace.make_current
					ws_info = {
						workspace_info: [
							{ workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [], roles: [{ role_id: it_agent_role_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] },
							{ workspace_id: test_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
						]
					}
					test_agent = add_test_esm_agent(@account, ws_info)
					test_ticket = create_ticket({ workspace_id: test_workspace.display_id })
					login_as(test_agent)

					post :send_approval_email, params: { member_list: users.collect(&:id), id: test_ticket.display_id, type: 'ticket', approval_type: '1' }, format: 'json'

					response.body.should be_eql "{\"access_denied\":true}".freeze
				end
			end
		end

		describe "#send_approval_email for delegation approvals" do

			before(:each) do
				@account.delegations.destroy_all
			end

			before_all do
  				@account.features.delegate_approvals.create
  			end

			it "should send approval request for agent delegatee if start_date is less than or equal to present date" do
				@delegatee = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
				delegate = FactoryBot.build(:delegations, :id => "", :user_id => @agent.id, :delegatee_id => @delegatee.id, :start_date => Time.now.strftime("%d-%m-%Y %H:%M%P"), :end_date => (Time.now + 1.day).strftime("%d-%m-%Y %H:%M%P"), :notes =>Faker::Name.name)
				delegate.save
				@account.delegations.reload
				Sidekiq::Worker.clear_all
				Sidekiq::Testing.fake! do
					post :send_approval_email, params: { member_list: [@agent.id], id: change.display_id, type: "itil_change", approval_type: "1" }, format: 'js'
					# delegation = Itil::Delegation.last
					expect(delegate.start_date).to be <= Time.now.strftime("%d-%m-%Y %H:%M%P")
					@agent.id.should be_eql delegate.user_id
					job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
					success = false
					job.each do |value|
						next unless value["args"][0]["performable"].include?("notify_approval_member_delegatee")
						success = true
						break
					end
					expect( success == true )
				end
			end

			it "should not send approval request for agent delegatee if start_date is greater than present date" do
				@delegatee = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
				delegate = FactoryBot.build(:delegations, :id => "", :user_id => @agent.id, :delegatee_id => @delegatee.id, :start_date => (Time.now + 1.day).strftime("%d-%m-%Y %H:%M%P"), :end_date => (Time.now + 2.day).strftime("%d-%m-%Y %H:%M%P"), :notes =>Faker::Name.name)
				delegate.save
				@account.delegations.reload
				Sidekiq::Worker.clear_all
				Sidekiq::Testing.fake! do
					post :send_approval_email, params: { member_list: [@agent.id], id: change.display_id, type: "itil_change", approval_type: "1" }, format: 'js'
					# delegation = Itil::Delegation.last
					expect(Date.parse(delegate.start_date.strftime("%d-%m-%Y %H:%M%P"))).to be >= Date.parse(Time.now.strftime("%d-%m-%Y %H:%M%P"))
					@agent.id.should be_eql delegate.user_id
					job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
					expect( job.size == 0 )
					job[0]["args"][0]["performable"].should_not include("notify_approval_member_delegatee")
				end
			end

			it "should send approval request for requester delegatee if start_date is less than or equal to present date" do
				user = FactoryBot.build(:user, :account => @account, :phone => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :active => true)
				user.save
				delegate = FactoryBot.build(:delegations, :id => "", :user_id => @agent.id, :delegatee_id => user.id, :start_date => Time.now.strftime("%d-%m-%Y %H:%M%P"), :end_date => (Time.now + 1.day).strftime("%d-%m-%Y %H:%M%P"), :notes =>Faker::Name.name)
				delegate.save
				@account.delegations.reload
				Sidekiq::Worker.clear_all
				Sidekiq::Testing.fake! do
					post :send_approval_email, params: { member_list: [@agent.id], id: change.display_id, type: "itil_change", approval_type: "1" }, format: 'js'
					# delegation = Itil::Delegation.last
					expect(delegate.start_date).to be <= Time.now.strftime("%d-%m-%Y %H:%M%P")
					@agent.id.should be_eql delegate.user_id
					job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
					success = false
					job.each do |value|
						next unless value["args"][0]["performable"].include?("notify_approval_member_delegatee")
						success = true
						break
					end
					expect( success == true )
				end
			end

			it "should not send approval request for requester delegatee if start_date is greater than present date" do
				user = FactoryBot.build(:user, :account => @account, :phone => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :active => true)
				user.save
				delegate = FactoryBot.build(:delegations, :id => "", :user_id => @agent.id, :delegatee_id => user.id, :start_date => (Time.now + 1.day).strftime("%d-%m-%Y %H:%M%P"), :end_date => (Time.now + 2.day).strftime("%d-%m-%Y %H:%M%P"), :notes =>Faker::Name.name)
				delegate.save
				@account.delegations.reload
				Sidekiq::Worker.clear_all
				Sidekiq::Testing.fake! do
					post :send_approval_email, params: { member_list: [@agent.id], id: change.display_id, type: "itil_change", approval_type: "1" }, format: 'js'
					# delegation = Itil::Delegation.last
					expect(Date.parse(delegate.start_date.strftime("%d-%m-%Y %H:%M%P"))).to be >= Date.parse(Time.now.strftime("%d-%m-%Y %H:%M%P"))
					@agent.id.should be_eql delegate.user_id
					job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
					expect( job.size == 0 )
					job[0]["args"][0]["performable"].should_not include("notify_approval_member_delegatee")
				end
			end

		end

		describe "#multi_level_approval" do
			before_all { @users_count = 2 }
			let(:ticket) { create_ticket(:ticket_type => 'Service Request') }

			it "should add second level approval for ticket" do

				approval = FactoryBot.create(:itil_approvals,
													user: @agent,
													member: users.first,
													delegatee: users.last,
													approvable_id: ticket.id,
													approvable_type: 'Helpdesk::Ticket',
													approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
													level_id: 1,
													approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
				old_level = approval.level_id
				ticket.itil_ticket.update_attribute(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])

				post :service_request_approval, params: { :id => ticket.display_id, :type => 'ticket', :approval => {
						:notified_to => users.collect(&:id),
						:email_content => Faker::Lorem.paragraph,
						:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
					}}, format: 'js'

				latest_approvals = ticket.latest_approvals
				level_id = latest_approvals[0].level_id
				expect(level_id).to eq(old_level+1)
			end

			it "should not add second level approval for incident ticket format js" do
				inc_ticket = create_ticket
				post :service_request_approval, params: { :id => inc_ticket.display_id, :type => 'ticket', :approval => {
						:notified_to => users.collect(&:id),
						:email_content => Faker::Lorem.paragraph,
						:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
					}}, format: 'js'

				response.body.should be_blank
			end

			it "should not add second level approval for incident ticket format nmobile" do
				inc_ticket = create_ticket
				post :service_request_approval, params: { :id => inc_ticket.display_id, :type => 'ticket', :approval => {
						:notified_to => users.collect(&:id),
						:email_content => Faker::Lorem.paragraph,
						:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
					}}, format: 'nmobile'
				response.body.should be_eql "{\"success\":false}".freeze
			end

			it "should not add second level approval for incident ticket format json" do
				inc_ticket = create_ticket
				post :service_request_approval, params: { :id => inc_ticket.display_id, :type => 'ticket', :approval => {
						:notified_to => users.collect(&:id),
						:email_content => Faker::Lorem.paragraph,
						:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
					}}, format: 'json'
				response.body.should be_eql "{\"success\":false}".freeze
			end

			it "should add same level approval for ticket" do

				approval = FactoryBot.create(:itil_approvals,
													user: @agent,
													member: users.first,
													delegatee: users.last,
													approvable_id: ticket.id,
													approvable_type: 'Helpdesk::Ticket',
													approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone),
													level_id: 1,
													approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
				old_level = approval.level_id

				post :service_request_approval, params: { :id => ticket.display_id, :type => 'ticket', :approval => {
						:notified_to => users.collect(&:id),
						:email_content => Faker::Lorem.paragraph,
						:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
					}}, format: 'js'
				latest_approvals = ticket.latest_approvals
				level_id = latest_approvals[0].level_id
				expect(level_id).to eq(old_level)
				expect(level_id).not_to eq(old_level+1)
			end

			it "should add next level approval for ticket for rejection" do

				approval = FactoryBot.create(:itil_approvals,
													user: @agent,
													member: users.first,
													delegatee: users.last,
													approvable_id: ticket.id,
													approvable_type: 'Helpdesk::Ticket',
													approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone),
													level_id: 1,
													approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
				old_level = approval.level_id

				ticket.itil_ticket.update_attribute(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])

				post :service_request_approval, params: { :id => ticket.display_id, :type => 'ticket', :approval => {
						:notified_to => users.collect(&:id),
						:email_content => Faker::Lorem.paragraph,
						:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
					}}, format: 'js'

				latest_approvals = ticket.latest_approvals
				level_id = latest_approvals[0].level_id
				expect(level_id).to eq(old_level+1)
			end
		end
		describe "when assume identity is enabled" do
			let(:ticket) { create_ticket(:ticket_type => 'Service Request') }
			it "should not show approval container in view_tab" do
				user = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
				users.push(user)
				post :service_request_approval, params: { :id => ticket.display_id, :type => 'ticket', :approval => {
					:notified_to => users.collect(&:id),
					:email_content => Faker::Lorem.paragraph,
					:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
				}}, format: 'json'
				@approvals = ticket.approvals
				@controller = UsersController.new
				get :assume_identity, params: { id: user.id }
				e_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotification::SERVICE_REQUEST_APPROVAL)
				if e_notification.nil?
					e_notification = @account.email_notifications.build(notification_type: Itil::EmailNotification::SERVICE_REQUEST_APPROVAL,
	                    			requester_notification: false, agent_notification: true, version: 2,
	                        	agent_subject_template: "Request for Approval - [\#{{ticket.id}}] {{ticket.subject}}")
	  				e_notification.agent_template = '<p>Hi {{approval.member.name}}, <br /><br />A new service request (#{{ticket.id}})
	                      {{ticket.subject}} has been submitted for your approval. You can find all the details about this
	                      Service Request by clicking on the link below. Please <a href="{{ticket.url}}">go
	                      through the service request</a> and confirm your approval. <br /><br />Approval Link: {{approval.portal_url}}
	                      <br />Priority: {{ticket.priority}}<br />{{ticket.subject}}<br />{{ticket.description}}<br /><br />
	                      Regards,<br />{{service_desk_name}}</p>'
	        		e_notification.save!
					@account.email_notifications.reload
    			end
				@controller = Itil::TicketsController.new
		 		get :view_tab, params: { :tab_type => 'approval', :id => ticket.display_id }, :format => 'html'
				response.should render_template "itil/shared/tabs/_view_approval"
				response.body.should_not =~ /Approve Reject/
				expect(response).to be_successful
			end

			it "should not show approval container in ticket_details_sidebar"  do
				primary_workspace = Workspace.primary_workspace
				test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_tickets manage_tickets])
				ws_info = {
				workspace_info: [
					{ workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
				]
				}
				agent = add_test_esm_agent(@account, ws_info)
				log_in(agent)
				users.push(agent)
				post :service_request_approval, params: { :id => ticket.display_id, :type => 'ticket', :approval => {
					:notified_to => users.collect(&:id),
					:email_content => Faker::Lorem.paragraph,
					:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
				}}, format: 'json'
				@approvals = ticket.approvals
				@controller = UsersController.new
				get :assume_identity, params: { id: agent.id }
    			@controller = Helpdesk::TicketsController.new
				get :status, params: { id: ticket.display_id }, format: :html
				response.body.should_not =~ /Approve Reject/
				expect(response).to be_successful
			end
		 end
		describe "#service_request_approval" do

			before_all { @users_count = 2 }

			let(:ticket) { create_ticket(:ticket_type => 'Service Request') }

			context "when notified_to is present" do

				it "should send service requests approvals " do
					post :service_request_approval, params: { :id => ticket.display_id, :type => 'ticket', :approval => {
						:notified_to => users.collect(&:id),
						:email_content => Faker::Lorem.paragraph,
						:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
					}}, format: 'js'
					@approvals = ticket.approvals
					response.should render_template "itil/public/approvals/_send_approval"
				end

				it "should send service requests approvals for json" do
					post :service_request_approval, params: { :id => ticket.display_id, :type => 'ticket', :approval => {
							:notified_to => users.collect(&:id),
							:email_content => Faker::Lorem.paragraph,
							:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
					}}, format: 'json'
					@approvals = ticket.approvals
					json_response["success"].should be_truthy
				end

				it 'Should not send service requests approvals for user who does not have access - ACL Enabled' do
  				log_in(acl_agent)
  				post :service_request_approval, params: { id: ticket.display_id, type: 'ticket',
  					 	 approval: 	{
    												notified_to: users.collect(&:id),
    												email_content: Faker::Lorem.paragraph,
    												approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
  												}}, format: 'json'
  				expect(json_response).to eq({'access_denied' => true})
				end

				it 'should sanitize sr-approval custom email content' do
				  Sidekiq::Testing.inline! do
				    post :service_request_approval, params: { id: ticket.display_id, type: 'ticket', approval: {
				    notified_to: users.collect(&:id),
				    email_content: '<p>newla <br></p><<img onerror=alert(666) src>'
				    }}, format: 'js'
				  end
				  res_content = JSON.load(CloudAdapter::Storage.read(Itil::Approval.approval_file_name(@account.id, ticket.approvals.last.id), S3_CONFIG[:bucket], {region: PodConfig["GLOBAL_REGION"]}))
				  res_content['content'].should_not include('<<img onerror=alert(666) src>')
				end
			end

			context "when notified_to is empty" do

				it "should send service requests approvals " do
					post :service_request_approval, params: { :id => ticket.display_id, :type => 'ticket', :approval => {
						:notified_to => [],
						:email_content => Faker::Lorem.paragraph,
						:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
					}}, format: 'js'
					response.body.should be_blank
				end

			end

			context 'when approval type is changed from agent ticket portal' do
				it 'should update approval type attribute' do
					put :service_request_approval, params: {	id: ticket.display_id,
																		type: 'ticket',
																		approval: {
																				notified_to: users.collect(&:id),
																				email_content: Faker::Lorem.paragraph,
																				approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone)
																			}}, format: 'js'

					updated_ticket = Helpdesk::Ticket.find_by(id: ticket.id)

					expect(updated_ticket.approval_type).to eq(Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone))
				end
			end

			context "when approval type is first_response" do

				it "should send approvals with first_response" do
					post :service_request_approval, params: { :id => ticket.display_id, :type => 'ticket', :approval => {
						:notified_to => users.collect(&:id),
						:email_content => Faker::Lorem.paragraph,
						:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:first_responder)
					}}, format: 'js'
					@approvals = ticket.approvals
					response.should render_template "itil/public/approvals/_send_approval"
				end

				it "should send approvals with first_responsefor json" do
					post :service_request_approval, params: { :id => ticket.display_id, :type => 'ticket', :approval => {
							:notified_to => users.collect(&:id),
							:email_content => Faker::Lorem.paragraph,
							:approval_type => Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:first_responder)
					}}, format: 'json'
					@approvals = ticket.approvals
					json_response["success"].should be_truthy
				end

			end

			it 'should not send approval request for unpriveleged and current user' do
				allow(@controller).to receive(:privilege?).and_return(false)
				allow_any_instance_of(Account).to receive(:block_self_approvals?).and_return(true)
				new_users = users
				new_users.push(@agent)

				post :service_request_approval, params: { id: ticket.display_id, type: 'ticket', approval: {
					notified_to: new_users.collect(&:id),
					email_content: Faker::Lorem.paragraph,
					approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:first_responder)
				}}, format: 'json'

				parsed_response['success'].should be_truthy
				expect(ticket.approvals.size).to(eql(new_users.size - 1))
			end
		end

		describe "#resend_approval" do

			it "should resend approval" do
				approval = FactoryBot.create(:itil_approvals,
					user: @agent,
					member: users.first,
					approvable_id: change.id,
					approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone),
					level_id: 1,
					approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
				put :resend_approval, params: { id: approval.id }, format: 'js'
				@approvals = [approval.reload]
				response.body.should be_blank
			end

			it 'should not resend approval when current approval is already rejected' do
				approval = FactoryBot.create(:itil_approvals,
				user: @agent,
				member: users.first,
				approvable_id: change.id,
				approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone),
				level_id: 1,
				approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
				put :resend_approval, params: { id: approval.id }, format: 'js'
				expect(approval.reload.approval_status).to equal(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
			end

			it "should return false when resend approval" do
				approval = FactoryBot.create(:itil_approvals,
					user: @agent,
					member: users.first,
					approvable_id: change.id,
					approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone),
					level_id: 1,
					approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
				allow_any_instance_of(Itil::Approval).to receive(:update).and_return(false)
				put :resend_approval, params: { :id => approval.id }, :format => 'nmobile'
				response.body.should =~ /false/
				expect(response).to be_successful
			end

			it "should enqueue job in sidekiq when service_request_approval is resent" do
				ticket1 = create_ticket(ticket_type: 'Service Request')
				approval = FactoryBot.create(:service_request_approvals,
					user: @agent,
					member: users.first,
					delegatee: users.last,
					approvable_id: ticket1.id,
					approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone),
					level_id: 1,
					approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
				Sidekiq::Worker.clear_all
				put :resend_approval, params: { :id => approval.id }, :format => 'js'
				@approvals = [approval.reload]
				Sidekiq::Worker.jobs.select{ |process_id, thread_id|
					if process_id == FreshPipe
					job = thread_id[0]["args"][0]["params"]
					expect(job["properties"]["member_id"]).to eq(approval.member_id)
					expect(job["properties"]["delegatee_id"]).to eq(approval.delegatee_id)
					expect(job["changes"]["approval_status"][1]).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
					expect(job["properties"]["parent"]["requester_name"]).to eq(ticket1.requester_name)
					end
				}
			end

			it "should enqueue job in sidekiq when change_approval is resent" do
				approval = FactoryBot.create(:itil_approvals,
					user: @agent,
					member: users.first,
					delegatee: users.last,
					approvable_id: change.id,
					approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone),
					level_id: 1,
					approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
				Sidekiq::Worker.clear_all
				put :resend_approval, params: { :id => approval.id }, :format => "nmobile"
				@approvals = [approval.reload]
				Sidekiq::Worker.jobs.select{ |process_id, thread_id|
					if process_id == FreshPipe
					job = thread_id[0]["args"][0]["params"]
					expect(job["properties"]["member_id"]).to eq(approval.member_id)
					expect(job["properties"]["delegatee_id"]).to eq(approval.delegatee_id)
					expect(job["changes"]["approval_status"][1]).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
					expect(job["properties"]["parent"]["requester_name"]).to eq(change.requester_name)
					end
				}
			end

			it 'should send the reminder email with updated properties' do
				Sidekiq::Worker.clear_all
				approvable = change
				Sidekiq::Testing.inline! do
					@approval = FactoryBot.create(:itil_approvals, user: @agent, member: users.first, delegatee: users.last, approvable_id: approvable.id, approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone), level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
					approval_content = load_approval_content
					expect(approval_content['subject']).to include(approvable.subject)
					approvable.subject = 'Test Change 1'
					approvable.save!
					approvable.reload
					put :resend_approval, params: { id: @approval.id }, format: "nmobile"
				end
				approval_content = load_approval_content
				expect(approval_content['subject']).to include(approvable.subject)
			end
		end

		after :each do
			if @approvals
				user_ids = users.collect(&:id)
				@approvals.each do |approval|
					user_ids.should include(approval.member_id)
					approval.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
				end
				approval_ids = @approvals.collect(&:id)
				count = 0
				job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
				job.each do |value|
					next unless value["args"][0]["performable"].include?("notify_approval_member")
					approval_ids.should include(value["args"][0]["performable"].scan(/Itil::Approval:\s*(\d+)/).first.first.to_i)
					count = count + 1
				end
				expect( count == user_ids.count ) # Verifying approval member count
			end
		end

	end

	describe "#update_approvals_on_close" do

		it "should render send_approval when parent is present" do
			get :update_approvals_on_close, params: { :type => 'itil_change', :id => change.display_id }, :format => 'js'
			response.should render_template "itil/public/approvals/_send_approval"
		end

		it "should render nothing when parent is empty" do
			change.destroy
			get :update_approvals_on_close, params: { :type => 'itil_change', :id => change.display_id }
			response.body.should be_blank
		end

	end

	describe "#cancel_approval" do

		it "should cancel approval" do
			approval = FactoryBot.create(:itil_approvals,
				user: @agent,
				member: users.first,
				approvable_id: change.id)
			put :cancel_approval, params: { :id => approval.id }, :format => 'js'
			approval.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
			response.should render_template "itil/public/approvals/_send_approval"
		end

		it 'should not cancel approval if current user is not present' do
			approval = FactoryBot.create(:itil_approvals, user: @agent, member: users.first, approvable_id: change.id)
			allow_any_instance_of(Itil::ApprovalsController).to receive(:current_user).and_return(@agent)
			allow_any_instance_of(Itil::ApprovalsController).to receive_message_chain(:current_user, :present?).and_return(nil)
			put :cancel_approval, params: { id: approval.id }, format: 'js'
			approval.reload.approval_status.should_not be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
		end

		it "should cancel approval" do
			approval = FactoryBot.create(:itil_approvals,
				user: @agent,
				member: users.first,
				approvable_id: change.id)
			allow_any_instance_of(Itil::Approval).to receive(:cancel!).and_return(false)
			put :cancel_approval, params: { :id => approval.id }, :format => 'nmobile'
			response.body.should =~ /false/
			expect(response).to be_successful
		end

		it "should cancel approval and wf event id" do
			change1 = create_change
			workflow = create_workflow({account_id: @account.id, module_id: 3, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}} })
            event = create_event({data: {}, flow: {}, wf_node: 2, additional_config: {type: 1}, label: 'Test create parent'}, workflow.id)
			change1.update(wf_event_id: event.id)
			puts "change wf_event_id before:: #{change1.wf_event_id}"
			approval = FactoryBot.create(:itil_approvals, user: @agent, member: users.first, approvable_id: change1.id)
			put :cancel_approval, params: { id: approval.id }, format: 'js'
			approval.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
			puts "change wf_event_id after:: #{change1.reload.wf_event_id}"
			expect(change1.reload.wf_event_id).to be(nil)
		end

		it "approval drop" do
			approval = FactoryBot.create(:itil_approvals,
				user: @agent,
				member: users.first,
				approvable_id: change.id)

			allow_any_instance_of(Itil::Approval).to receive(:delegatee).and_return(users.first)
            approval_drop = approval.to_liquid
			approval_drop.id.should be_eql(approval.id)
			approval_drop.member.should be_eql(approval.member)
			approval_drop.delegatee_name.should be_eql(approval.delegatee.name)
			approval_drop.change.should be_eql(approval.approvable)
			approval_drop.url.should be_eql(approval.public_url)
			approval_drop.user.should be_eql(approval.user)
			approval_drop.approvable.should be_eql(approval.approvable)
			approval_drop.member_id.should be_eql(approval.member_id)
			approval_drop.created_on.should be_eql(approval.created_at)
			approval_drop.last_approver_name.should be_eql(approval.approvable.get_final_approval&.member&.name)
        end

        it "should enqueue last updated approval in Email Notifications when approval gets cancelled" do
        	approved_approval = FactoryBot.create(:itil_approvals, user: @agent, member: users.first, approvable_id: ticket.id,
        		                approvable_type: "Helpdesk::Ticket", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone),
        		                approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] )
        	approval = FactoryBot.create(:itil_approvals, user: @agent, member: users.last, approvable_id: ticket.id,
        		       approvable_type: "Helpdesk::Ticket", approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone),
        		       approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
					expect(Itil::Notifier).to receive(:send_with_sidekiq).with(:notify_approval_process, EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED, ticket, approved_approval).once
					expect(Itil::Notifier).to receive(:send_with_sidekiq).with(:notify_approval_to_requester, EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED, ticket, approved_approval).once
        	put :cancel_approval, params: { id: approval.id }, format: 'js'
        end
	end
	context "Mobile API" do

    before(:each) do
      api_login
    end

    it "index" do
      get :index, params: { id: change.display_id, type: "itil_change" }
      properties = ["created_at", "id", "name"]
      expect(response).to be_successful
      json_response["approvals"].should_not be_nil
      json_response["service_request_approval_template"].should_not be_nil
    end
    it "should add to approvals_array" do
	    get :index, params: { id: change.display_id, type: "itil_change" }
		expect(response).to be_successful
	    json_response["approvals"].should_not be_nil
    end


    it "get group members" do
    	cab.populate_agents(agent_list: "#{users.collect(&:id).join(',')}")
    	get :get_group_members, params: { cab_id: cab.id, type: "itil_change", id: change.display_id }
			selected_members = change.approvals.map(&:member_id)
			group_members = users.inject([]) { |result, user| result << {
				'name' => user.name,
				'id' => user.id,
				'selected' => selected_members.include?(user.id),
				'email' => user.email}
			}
		expect(response).to be_successful
      	json_response["group_members"].sort_by{|hsh| hsh["name"]}.should be_eql group_members.sort_by{ |hsh| hsh["name"] }
    end
    it "send approval request" do
			post :send_approval_email, params: { member_list: users.collect(&:id), id: change.display_id, type: "itil_change" }
			expect(response).to be_successful
      		json_response["success"].should be_truthy
		end
		it "send service requests approvals " do
			ticket = create_ticket(:ticket_type => 'Service Request')
			post :service_request_approval, params: { id: ticket.display_id, type: 'ticket', approval: {
				notified_to: users.collect(&:id),
				email_content: Faker::Lorem.paragraph
			}}
			expect(response).to be_successful
      		json_response["success"].should be_truthy
		end
		it "should resend approval" do
			approval = FactoryBot.create(:itil_approvals,
				user: @agent,
				member: users.last,
				approvable_id: change.id,
				approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
			put :resend_approval, params: { id: approval.id }
			expect(response).to be_successful
      		json_response["success"].should be_truthy
		end
		it "should cancel approval" do
			approval = FactoryBot.create(:itil_approvals,
				user: @agent,
				member: users.last,
				approvable_id: change.id)
			put :cancel_approval, params: { id: approval.id }
			approval.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
			expect(response).to be_successful
 	        json_response["success"].should be_truthy
		end
  end

		describe "#Get Approval Content" do
			it "should get the content approval" do
				approval = FactoryBot.create(:itil_approvals, user:  @agent, member: users.first, approvable_id: change.id)
        dummy_json = {subject: "This is mock subject", content: "This is dummy content"}.to_json

				allow(CloudAdapter::Storage).to receive(:read).and_return(dummy_json)
        get :approval_content, params: { :id => approval.id }, :format => 'json'

				expect(response).to be_successful
				json_response["content"].should be_eql "This is dummy content"
      end

			it "New approval content case within 3 mins" do
				approval = FactoryBot.create(:itil_approvals, user:  @agent, member: users.first, approvable_id: change.id)

				allow(CloudAdapter::Storage).to receive(:read).and_raise(Aws::S3::Errors::NoSuchKey.new('', ''))
				get :approval_content, params: { :id => approval.id }, :format => 'json'

				expect(response).to be_successful
        json_response["content"].should be_eql "Content will be updated shortly"
      end

			it "should get handle exception case" do
				approval = FactoryBot.create(:itil_approvals, user:  @agent, member: users.first, approvable_id: change.id)

				allow(CloudAdapter::Storage).to receive(:read).and_raise(StandardError)
				get :approval_content, params: { :id => approval.id }, :format => 'json'

				expect(response).to be_successful
				json_response["content"].should be_eql "Oops! Something went wrong..."
      end

			it "should get handle key miss case" do
				approval = FactoryBot.create(:itil_approvals, user:  @agent, member: users.first, approvable_id: change.id)
				allow(CloudAdapter::Storage).to receive(:read).and_raise(Aws::S3::Errors::NoSuchKey.new('', ''))
        proposed_time = Time.now+10.minutes
				allow(Time).to receive(:now).and_return(proposed_time)
        get :approval_content, params: { :id => approval.id }, :format => 'json'
        expect(response).to be_successful
				json_response["content"].should be_eql "Content unavailable"
			end

			it 'Should restrict user when they do not have permission to view approval content - ACL Enabled' do
        begin
        	log_in(acl_agent)
        	approval = FactoryBot.create(:itil_approvals, user: @agent, member: users.first, approvable_id: ticket.id,
        															approvable_type: 'Helpdesk::Ticket', approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone),
        															approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        	mock_response = { subject: 'This is mock subject', content: 'This is dummy content' }.to_json

					allow(CloudAdapter::Storage).to receive(:read).and_return(mock_response)
        	get :approval_content, params: { id: approval.id }, format: 'json'

        	expect(json_response).to eq({'access_denied' => true})
        end
			end

			it 'placeholder delegatee approval comments approver_name' do
        approval = FactoryBot.create(:itil_approvals,
				user: @agent,
				member: @agent,
				approvable_id: change.id,
				approvable_type: 'Itil::Change',
				approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved],
				delegatee_id: change.id, remark: [[{delegatee_id: change.id}]])
        allow_any_instance_of(Itil::Approval).to receive(:delegatee).and_return(users.first)
				approval_drop = approval.to_liquid
				approval_drop.comments
				expect(response).to be_successful
				approval_drop.comments[@agent.name].should be_truthy
			ensure
				approval&.destroy
			end

			it 'placeholder delegatee approval comments delegatee_name' do
        approval = FactoryBot.create(:itil_approvals,
				user: @agent,
				member: @agent,
				approvable_id: change.id,
				approvable_type: 'Itil::Change' ,
				approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved],
				delegatee_id: 2, remark: [[change.id, users.first.id, 'approved', {delegatee_id: change.id}]])
        allow_any_instance_of(Itil::Approval).to receive(:delegatee).and_return(users.first)
				approval_drop = approval.to_liquid
				approval_drop.comments
				expect(response).to be_successful
				approval_drop.comments[users.first.name].should be_truthy
			ensure
				approval&.destroy
			end
    end

    describe '#get_approver_details_v2' do
      let(:ticket) { create_ticket(ticket_type: 'Service Request') }
			let(:mock_approvals) { [double('approval', member: double('member', id: 1, name: 'Test User', avatar_url_with_expiry: 'avatar.jpg'), delegatee: nil)] }

			context 'when approvals are present' do
				before do
					allow(self).to receive(:get_approver_details_for_sr).with(ticket).and_return(mock_approvals)
        end

        it 'should call approval_chain_details with ticket' do
					allow(self).to receive(:approval_chain_details).with(ticket).and_return({ status: 1 })
          result = get_approver_details_v2(ticket)
          expect(result).to be_present
					expect(result[:status_id]).to eq(1)
        end
      end

      context 'when approval_chain_details are nil' do
        before do
          allow(self).to receive(:get_approver_details_for_sr).with(ticket).and_return(mock_approvals)
        end

        it 'should return tkt status when approvals are nil' do
					allow(self).to receive(:approval_chain_details).with(ticket).and_return({})
          result = get_approver_details_v2(ticket)
					expect(result[:status_id]).to eq(ticket.approval_status)
        end

				it 'should return tkt status when approvals are nil' do
					allow(self).to receive(:approval_chain_details).with(ticket).and_return(nil)
          result = get_approver_details_v2(ticket)
					expect(result[:status_id]).to eq(ticket.approval_status)
        end
      end
    end

    describe '#get_member_info_v2' do
      let(:member) { add_new_user(@account) }
      let(:delegatee) { add_new_user(@account) }
      context 'when approval has no delegatee' do
        it 'should return only member details' do
          approval = double('approval',
            member: member,
            delegatee: nil
          )
          result = get_member_info_v2([approval])
          expect(result).to have_key(member.id)
          expect(result[member.id]).to include(
            name: member.name,
            avatar_url: member.avatar_url_with_expiry(:thumb, '')
          )
          expect(result).not_to have_key(delegatee.id)
        end
      end

      context 'when approval has delegatee' do
        it 'should include both member and delegatee details' do
          approval = double('approval',
            member: member,
            delegatee: delegatee
          )
          result = get_member_info_v2([approval])
          expect(result).to have_key(member.id)
          expect(result).to have_key(delegatee.id)
          expect(result[member.id]).to include(
            name: member.name,
            avatar_url: member.avatar_url_with_expiry(:thumb, '')
          )
          expect(result[delegatee.id]).to include(
            name: delegatee.name,
            avatar_url: delegatee.avatar_url_with_expiry(:thumb, '')
          )
        end

        it 'should not duplicate delegatee if already an approver' do
          approval1 = double('approval1',
            member: member,
            delegatee: delegatee
          )
          approval2 = double('approval2',
            member: delegatee,
            delegatee: nil
          )
          result = get_member_info_v2([approval1, approval2])
          expect(result.keys).to contain_exactly(member.id, delegatee.id)
          expect(result[delegatee.id][:name]).to eq(delegatee.name)
        end
      end

      context 'with multiple approvals with different delegatees' do
        it 'should return all unique members and delegatees' do
          delegatee2 = add_new_user(@account)
          approval1 = double('approval1',
            member: member,
            delegatee: delegatee
          )
          approval2 = double('approval2',
            member: users.first,
            delegatee: delegatee2
          )
          result = get_member_info_v2([approval1, approval2])
          expect(result.keys).to contain_exactly(member.id, users.first.id, delegatee.id, delegatee2.id)
        end
      end
    end
end
