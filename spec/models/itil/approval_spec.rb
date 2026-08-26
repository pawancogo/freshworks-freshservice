require 'spec_helper'
require 'sidekiq/testing'

describe Itil::Approval do
	include TicketHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper

	#26 Examples as of now
    let(:users) { (1..(@users_count || 2)).inject([]) { |result| result << add_new_user(@account) } }
	
	let(:approval) { 
		create_approval(
			:approvable => (approvable if respond_to?(:approvable)),
			:status => (status if respond_to?(:status)),
			:email_content => (email_content if respond_to?(:email_content)) 
		) 
	}
	let(:delegation){
		users.first.create_delegation(:delegatee_id => users.last.id, 
                                        :notes => Faker::Lorem.paragraphs.to_s,
                                        :start_date => Time.zone.now,
                                        :end_date => Time.zone.now + 10.day )
	}
	let(:service_request){
		create_ticket(:ticket_type => 'Service Request') 
	}
	let(:change){
		create_change
	}
	let(:service_request_approval){
		create_service_request_approval(:approvable => service_request, 
					:member_id => users.first.id,:delegatee_id =>users.last.id
					)
		
	}
	let(:change_approval){
		create_approval(:approvable => change, 
					:member_id => users.first.id,:delegatee_id =>users.last.id,
					)
	}
	

	describe "accessible attributes" do

		subject { Itil::Approval }

		@attr_protected = %W(account_id approvable_id approvable_type token)

		@attr_accessible = %W(user_id member_id deleted remark executed_at)

		it_should_behave_like :AccessibleAttributesSpecs, @attr_accessible, @attr_protected

	end

	describe "#cancel!" do

		it "should cancel approval" do
			approval.cancel!
			approval.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
		end
		
	end

	describe "when status updated" do 

		%W(ticket change).each do |approvable_type|
			
			let(:approvable){
				approvable_type.eql?("ticket") ? create_ticket(:ticket_type => 'Service Request') : create_change
			} 

			describe "when approvable is #{approvable_type}" do

				context "new status = requested" do  
					
					let(:status) { Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] }

					it "should update approvable status to rejected if already one approval is rejected" do
						rejected_approval = create_approval(
							:approvable => approvable, 
							:status => Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
						approvable.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
						approval
						approvable.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
					end

					it "should update approvable approval_status to requested" do
						approval
						approvable.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
					end

				end

				context "new status = rejected" do 

					let(:status) { Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected] }

					it "should update approvable approval_status to rejected" do
						approval 
						approvable.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
					end

					it "should update approvable approval_status to rejected eventhough there is a requested approval" do
						requested_approval = create_approval(:approvable => approvable)
						approvable.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
						approval
						approvable.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
					end

				end

				context "new status = cancelled" do 

					let(:status) { Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] }

					it "should update approvable approval_status to cancelled" do
						approval
						approvable.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
					end

					it "should update approvable approval status to requested when atleast one approval is in requested status" do 
						requested_approval = create_approval(:approvable => approvable)
						approvable.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
						approval
						approvable.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
					end

					it "should update approvable approval status to rejected when atleast one approval is in rejected status" do
						rejected_approval = create_approval(
							:approvable => approvable, 
							:status => Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
						approvable.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
						approval
						approvable.reload.approval_status.should be_eql Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected] 
					end

				end

			end

			describe "should notify watchers" do

				let(:email_content) { Faker::Lorem.paragraph }

				it "should notify_members when approval requested" do 
					Sidekiq::Worker.clear_all
					Sidekiq::Testing.fake! do
						approval
						job_created = false
						job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
						job.each do |item|
							if item["args"][0]["performable"].gsub("\n ", '') =~ /#{email_content}/
								job_created = true
								break
							end
						end
						expect(job_created).to be true
					end
				end 

			end

		end

	end

	it "should create a service_request_approval" do
		service_request
		delegation
		Sidekiq::Worker.clear_all
		service_request_approval
		Sidekiq::Worker.jobs.select{ |process_id, thread_id|
			if process_id == FreshPipe
				job = thread_id[0]["args"][0]["params"]
				expect(job["properties"]["approval_status"]).to eq(service_request_approval.approval_status)
				expect(job["properties"]["member_id"]).to eq(service_request_approval.member_id)
				expect(job["properties"]["delegatee_id"]).to eq(service_request_approval.delegatee_id)
				expect(job["properties"]["parent"]["requester_name"]).to eq(service_request.requester_name)
				expect(job["properties"]["updated_at"]).to eq(service_request.updated_at.iso8601)
			end
		}
		
	end

	it "should create a change_approval" do
		change
		delegation
		Sidekiq::Worker.clear_all
		change_approval
		Sidekiq::Worker.jobs.select{ |process_id, thread_id|
			if process_id == FreshPipe
				job = thread_id[0]["args"][0]["params"]
				expect(job["properties"]["approval_status"]).to eq(change_approval.approval_status)
				expect(job["properties"]["member_id"]).to eq(change_approval.member_id)
				expect(job["properties"]["delegatee_id"]).to eq(change_approval.delegatee_id)
				expect(job["properties"]["parent"]["requester_name"]).to eq(change.requester_name)
				expect(job["properties"]["updated_at"]).to eq(change_approval.updated_at.iso8601)
			end
		}
		
	end

	it "should approve a service_request_approval" do
		service_request
		service_request_approval
		Sidekiq::Worker.clear_all
		service_request_approval.update({ approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] })
    	Sidekiq::Worker.jobs.select{ |process_id, thread_id|
			if process_id == FreshPipe
				job = thread_id[0]["args"][0]["params"]
				expect(job["changes"]["approval_status"][1]).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
				expect(job["properties"]["parent"]["requester_id"]).to eq(service_request.requester_id)
				expect(job["properties"]["updated_at"]).to eq(service_request_approval.updated_at.iso8601)
			end
		}
	end

	it "should reject a service_request_approval" do
		service_request
		service_request_approval
		Sidekiq::Worker.clear_all
		service_request_approval.update({ approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected] })
    	Sidekiq::Worker.jobs.select{ |process_id, thread_id|
			if process_id == FreshPipe
				job = thread_id[0]["args"][0]["params"]
				expect(job["changes"]["approval_status"][1]).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
				expect(job["properties"]["parent"]["requester_id"]).to eq(service_request.requester_id)
				expect(job["properties"]["updated_at"]).to eq(service_request_approval.updated_at.iso8601)
			end
		}
	end

	it "should approve a change_approval" do
		change
		change_approval
		Sidekiq::Worker.clear_all
		change_approval.update({ approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] })
    	Sidekiq::Worker.jobs.select{ |process_id, thread_id|
			if process_id == FreshPipe
				job = thread_id[0]["args"][0]["params"]
				expect(job["changes"]["approval_status"][1]).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
				expect(job["properties"]["parent"]["requester_id"]).to eq(change.requester_id)
				expect(job["properties"]["updated_at"]).to eq(change_approval.updated_at.iso8601)
			end
		}
	end

	it "should reject a change_approval" do
		change
		change_approval
		change_approval.update({ approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected] })
    	
    	Sidekiq::Worker.clear_all
    	Sidekiq::Worker.jobs.select{ |process_id, thread_id|
			if process_id == FreshPipe
				job = thread_id[0]["args"][0]["params"]
				expect(job["changes"]["approval_status"][1]).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
				expect(job["properties"]["parent"]["requester_id"]).to eq(change.requester_id)
				expect(job["properties"]["updated_at"]).to eq(change_approval.updated_at.iso8601)
			end
		}
	end

	it "should create approval delegation" do
	@account.add_feature(:delegate_approvals)
	@delegator = add_test_agent(@account)
    @delegatee = add_test_agent(@account)
    Sidekiq::Worker.clear_all
    @delegator.create_delegation(:delegatee_id => @delegatee.id, 
                                        :notes => Faker::Lorem.paragraphs.to_s,
                                        :start_date => Time.zone.now,
                                        :end_date => Time.zone.now + 10.day )
    	Sidekiq::Worker.jobs.select{ |process_id, thread_id|
			if process_id == FreshPipe
				job = thread_id[0]["args"][0]["params"]
				expect(job["properties"]["delegatee_id"]).to eq(@delegatee.id)
			end
		}
	end

	describe '.from_portal_workspaces_itsm' do
		include TicketHelper
		include Itil::ChangeHelper

		let(:account) { Account.current }
		let(:portal) { account.main_portal }

		before do
			allow(Portal).to receive(:current_or_main).and_return(portal)
		end

		context 'when esm_multiple_portals_itsm? is disabled' do
			before do
				allow(account).to receive(:esm_multiple_portals_itsm?).and_return(false)
				allow(account).to receive(:msp_enabled?).and_return(false)
			end

			it 'returns all approvals without workspace filtering' do
				result = Itil::Approval.from_portal_workspaces_itsm
				expect(result.to_sql).not_to include('workspace_id')
			end
		end

		context 'when msp_enabled? is true' do
			before do
				allow(account).to receive(:esm_multiple_portals_itsm?).and_return(true)
				allow(account).to receive(:msp_enabled?).and_return(true)
			end

			it 'returns all approvals without workspace filtering' do
				result = Itil::Approval.from_portal_workspaces_itsm
				expect(result.to_sql).not_to include('workspace_id')
			end
		end

		context 'when all_workspaces_mapped? is true' do
			before do
				allow(account).to receive(:esm_multiple_portals_itsm?).and_return(true)
				allow(account).to receive(:msp_enabled?).and_return(false)
				allow(portal).to receive(:all_workspaces_mapped?).and_return(true)
			end

			it 'returns all approvals without workspace filtering' do
				result = Itil::Approval.from_portal_workspaces_itsm
				expect(result.to_sql).not_to include('workspace_id')
			end
		end

		context 'when portal has specific workspaces mapped' do
			let(:mapped_workspace_ids) { [1, 2] }

			before do
				allow(account).to receive(:esm_multiple_portals_itsm?).and_return(true)
				allow(account).to receive(:msp_enabled?).and_return(false)
				allow(portal).to receive(:all_workspaces_mapped?).and_return(false)
				allow(portal).to receive(:workspace_display_ids).and_return(mapped_workspace_ids)
			end

			it 'filters approvals by workspace_id through approvable subqueries' do
				sql = Itil::Approval.from_portal_workspaces_itsm.to_sql
				expect(sql).to include('workspace_id IN')
				expect(sql).to include('helpdesk_tickets')
				expect(sql).to include('itil_changes')
			end
		end
	end

	describe '#skip_approvable_status_update?' do
		context 'when approvable is itil::change' do
			context 'when the approvals are in cancelled state' do
				it 'should return true if execution is through workflow' do
					change = create_change
					approval = create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled], level_id: 0)
					Thread.current[:workspace_evaluate_on] = change
					result = approval.safe_send(:skip_approvable_status_update?)
					expect(result).to be_truthy
					Thread.current[:workspace_evaluate_on] = nil
				end

				it 'should return false if execution is not through workflow' do
					change = create_change
					approval = create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled], level_id: 0)
					result = approval.safe_send(:skip_approvable_status_update?)
					expect(result).to be_falsey
				end
			end

			context 'when the approvals are not in cancelled state' do
				it 'should return false' do
					change = create_change
					approval = create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], level_id: 0)
					result = approval.safe_send(:skip_approvable_status_update?)
					expect(result).to be_falsey
				end
			end
		end

		context 'when approvable is not itil::change' do
			it 'should return false' do
				sr = create_ticket(ticket_type: 'Service Request')
				approval = create_service_request_approval(approvable: sr)
				result = approval.safe_send(:skip_approvable_status_update?)
				expect(result).to be_falsey
			end
		end
	end

	describe '#set_approvable_status' do
		context 'when skip_approvable_status_update? is true' do
			it 'should not update the approvable status' do
				change = create_change
				allow_any_instance_of(Itil::Approval).to receive(:skip_approvable_status_update?).and_return(true)
				create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], level_id: 0)
				change.reload
				expect(change.approval_status).to be(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested])
			end
		end

		context 'when skip_approvable_status_update? is false' do
			it 'should update the approvable status as per the approval' do
				change = create_change
				allow_any_instance_of(Itil::Approval).to receive(:skip_approvable_status_update?).and_return(false)
				create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], level_id: 0)
				change.reload
				expect(change.approval_status).to be(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
			end
		end
	end

	describe '#collect_model_changes' do
		context 'when approval status is updated through workflow' do
			it 'update_through_workflow should be truthy' do
				change = create_change
				Thread.current[:workspace_evaluate_on] = change
				approval = create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], level_id: 0)
				approval.cancel!
				expect(approval.instance_variable_get(:@central_changes)).to include(:update_through_workflow)
				expect(approval.instance_variable_get(:@central_changes)[:update_through_workflow]).to be_truthy
				Thread.current[:workspace_evaluate_on] = nil
			end

			it 'update_through_workflow should be falsey' do
				change = create_change
				Thread.current[:workspace_evaluate_on] = nil
				approval = create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], level_id: 0)
				approval.cancel!
				expect(approval.instance_variable_get(:@central_changes)).to include(:update_through_workflow)
				expect(approval.instance_variable_get(:@central_changes)[:update_through_workflow]).to be_falsey
			end
		end

		context 'when approval status is not updated through workflow' do
			it 'should add update_through_workflow key' do
				change = create_change
				approval = create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], level_id: 0)
				approval.member = Account.current.users.first
				approval.save
				expect(approval.instance_variable_get(:@central_changes)).to include(:update_through_workflow)
				expect(approval.instance_variable_get(:@central_changes)[:update_through_workflow]).to be_falsey
			end
		end
	end
end
