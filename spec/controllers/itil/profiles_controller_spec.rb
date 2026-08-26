require 'spec_helper'

describe ProfilesController do

  setup :activate_authlogic

  before_all do
    @account.delegations.destroy_all
    @account.delegations.reload
  	@account.features.delegate_approvals.create
  end

  before(:each) do
    log_in(@agent)
    Sidekiq::Worker.clear_all
    @account.reload
  end

  it "should create a new delegation" do
  	delegatee = add_test_agent
		notes = Faker::Lorem.paragraphs.to_s
		Sidekiq::Worker.clear_all
		Sidekiq::Testing.fake! do
			post :create_delegate, format: :json, params: { delegate: { id: "", delegatee_id: delegatee.id,
																					 notes: notes,
																					 start_date: Time.zone.now + 1.hour,
																					 end_date: Time.zone.now + 1.day } }
			@account.delegations.reload
			delegation = @account.delegations.first
			delegation.should be_an_instance_of Itil::Delegation
			@agent.id.should be_eql delegation.user_id
			job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
			expect( job.size == 1 )
			job[0]["args"][0]["performable"].should include("notify_delegatee")
		end
	end

	it "should update a delegation" do
		@agent.reload
		user = add_test_agent(@account)
		delegate = FactoryBot.build(:delegations, user_id: @agent.id, delegatee_id: user.id)
		delegate.save
		delegation = @agent.delegation
		notes = Faker::Lorem.paragraphs.to_s
    end_date = Time.zone.now + 10.days
		Sidekiq::Worker.clear_all
		Sidekiq::Testing.fake! do
			put :update_delegate, format: :json, params: { delegate: { id: "", delegatee_id: delegation.id, notes: notes,
																						end_date: end_date } }
			delegation.reload.notes.should be_eql notes
			delegation.end_date.to_i.should be_eql end_date.to_i
			job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
			expect( job.size == 1 )
			job[0]["args"][0]["performable"].should include("notify_delegatee")
		end
	end

	it "should destroy a delegation" do
		user = add_test_agent(@account)
		delegate = FactoryBot.build(:delegations, user_id: @agent.id, delegatee_id: user.id)
		delegate.save
		delegation = @agent.delegation
		delete :destroy_delegate,  :format => "json" 
		@account.delegations.find_by(id: delegation.id).should be_nil
	end

	# Test case for destroy_delegate with nil check
	it "should handle nil delegation gracefully" do
		allow_any_instance_of(User).to receive(:delegation).and_return(nil)
		delete :destroy_delegate, format: :json
		expect(response).to have_http_status(:success)
		expect(JSON.parse(response.body)).to eq({ "delegate" => nil })
	end

  it "should notify delegate" do
    @account.delegations.destroy_all
    delegatee = add_test_agent
		notes = Faker::Lorem.paragraphs.to_s
		Sidekiq::Worker.clear_all
		Sidekiq::Testing.fake! do
			post :create_delegate, format: :json, params: { delegate: { id: "",
																					 delegatee_id: delegatee.id,
																					 notes: notes,
																					 start_date: Time.zone.now + 1.hour,
																					 end_date: Time.zone.now + 1.day } }
			@account.delegations.reload
			delegation = @account.delegations.first
			delegation.should be_an_instance_of Itil::Delegation
			@agent.id.should be_eql delegation.user_id
			job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
			expect( job.size == 1 )
			job[0]["args"][0]["performable"].should include("notify_delegatee")
		end
  end

  it "should delagtee to agent" do 
    @account.delegations.destroy_all
    @account.delegations.reload
    delegatee = add_test_agent
		notes = Faker::Lorem.paragraphs.to_s
		Sidekiq::Worker.clear_all
		Sidekiq::Testing.fake! do
			post :create_delegate, format: :json, params: { delegate: { id: "",
																					 delegatee_id: delegatee.id,
																					 notes: notes,
																					 start_date: Time.zone.now + 1.hour,
																					 end_date: Time.zone.now + 1.day } }
			@account.delegations.reload
			delegation = @account.delegations.first
			@agent.id.should be_eql delegation.user_id
			delegate_user = @account.users.find_by(id: delegation.delegatee_id)
			delegate_user.agent?.should be_eql true
			@agent.id.should be_eql delegation.user_id
			job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
			expect( job.size == 1 )
			job[0]["args"][0]["performable"].should include("notify_delegatee")
		end
  end

  it "should delegate to requester" do
    @account.delegations.destroy_all 
    @account.delegations.reload
    user = add_new_user(@account)
		notes = Faker::Lorem.paragraphs.to_s
		Sidekiq::Worker.clear_all
		Sidekiq::Testing.fake! do
			post :create_delegate, format: :json, params: { delegate: { id: "",
																					 delegatee_id: user.id,
																					 notes: notes,
																					 start_date: Time.zone.now + 1.hour,
																					 end_date: Time.zone.now + 1.day } }
			@account.delegations.reload
			delegation = @account.delegations.first
			delegate_user = @account.users.find_by(id: delegation.delegatee_id)
			delegate_user.agent?.should be_eql false
			job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
			expect( job.size == 1 )
			job[0]["args"][0]["performable"].should include("notify_delegatee")
		end
	end

	it "should return conflict error for duplicate delegation" do
		delegatee = add_test_agent
		notes = Faker::Lorem.paragraphs.to_s
		allow_any_instance_of(User).to receive(:create_delegation).and_raise(ActiveRecord::RecordNotUnique, "Duplicate entry")

		post :create_delegate, format: :json, params: { delegate: { id: "",
																																delegatee_id: delegatee.id,
																																notes: notes,
																																start_date: Time.zone.now + 1.hour,
																																end_date: Time.zone.now + 1.day } }

		expect(response).to have_http_status(:conflict)
	end

end