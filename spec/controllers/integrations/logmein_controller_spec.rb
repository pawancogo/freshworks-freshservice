require 'spec_helper'

RSpec.describe Integrations::LogmeinController do
	include TicketHelper
	include Redis::RedisKeys
	include Redis::IntegrationsRedis
	include Integrations::AppsUtil
	include GroupHelper
	include Redis::RedisKeys
	include Redis::IntegrationsRedis

	setup :activate_authlogic

	before do
		allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
		allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
		allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
		@test_ticket = create_ticket({ status: 2 }, create_group(@account, {name: "Tickets"}))
		@success_json = {status: "Success"}.to_json
		@failure_json = {'error': ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket]}.to_json
		@installing_application = Integrations::Application.find_by(name: "logmein")
		@installed_application = @account.installed_applications.find_by(application_id: @installing_application)
    	if @installed_application.blank?
		    @installed_application = Integrations::InstalledApplication.new()
		    @installed_application.application = @installing_application
		    @installed_application.account = @account
		    app_param = {title: "LogMeIn Rescue", company_id: "sample@freshdesk.com", password: "test"}
		    @installed_application.set_configs app_param
		    @installed_application.save(validate: false)
     end
	end

	before(:each) do
		log_in(@agent)
		@md5 = get_secret
		@logmein_session_hash = {agent_id: @agent.id, secret: @md5, pincode: "384178", pintime: Time.zone.now.to_s}
		@redis_key = "INTEGRATIONS_LOGMEIN:#{@account.id}:#{@test_ticket.id}:#{@agent.id}"
		set_integ_redis_key(@redis_key, @logmein_session_hash.to_json)
	end

	it "should update pincode on redis" do
		new_logmein_session_hash = @logmein_session_hash.merge({pincode: "123456"})
		put :update_pincode, format: :json, params: {ticket_id: @test_ticket.id, account_id: @account.id,
													logmein_session: new_logmein_session_hash.to_json, agent_id: @agent.id }
		response.body.should == @success_json
		get_integ_redis_key(@redis_key).should == new_logmein_session_hash.to_json
	end

	it "should create a note for a ticket and remove a redis key" do
		post :rescue_session, format: :json, params: rescue_session_params(**{})
		response.body.should == @success_json
		@test_ticket.notes.should_not be_empty
		@test_ticket.notes.last.note_body.body.start_with?('Your LogMeIn Rescue Session details').should be_truthy
		get_integ_redis_key(@redis_key).should be_nil
	end

  it "should create a note for a ticket and remove a redis key when param keys have labels in downcase" do
		post :rescue_session, format: :json, params: rescue_session_params(**{}, downcase: true)
		response.body.should == @success_json
		@test_ticket.notes.should_not be_empty
		@test_ticket.notes.last.note_body.body.start_with?('Your LogMeIn Rescue Session details').should be_truthy
		get_integ_redis_key(@redis_key).should be_nil
	end

  it 'should create a note when ChatLog and Note is empty' do
		post :rescue_session, format: :json, params: rescue_session_params(**{ 'Note' => '', 'ChatLog' => '' })
		response.body.should == @success_json
		@test_ticket.notes.should_not be_empty
		@test_ticket.notes.last.note_body.body.start_with?('Your LogMeIn Rescue Session details').should be_truthy
  end

  it 'should create a note when params is sent as JSON' do
    post :rescue_session, format: :json, params: rescue_session_params(**{ 'type' => 'json' })
    response.body.should == @success_json
    @test_ticket.notes.should_not be_empty
    @test_ticket.notes.last.note_body.body.start_with?('Your LogMeIn Rescue Session details').should be_truthy
  end

  it 'should create a note when params is sent as XML' do
    post :rescue_session, format: :json, params: rescue_session_params(**{ 'type' => 'xml' })
    response.body.should == @success_json
    @test_ticket.notes.should_not be_empty
    @test_ticket.notes.last.note_body.body.start_with?('Your LogMeIn Rescue Session details').should be_truthy
  end

  it 'should create a note when params is sent as HTML form parameters' do
    post :rescue_session, format: :json, params: rescue_session_params(**{ 'type' => 'html' })
    response.body.should == @success_json
    @test_ticket.notes.should_not be_empty
    @test_ticket.notes.last.note_body.body.start_with?('Your LogMeIn Rescue Session details').should be_truthy
  end

  it 'should not create a note when Tracking0 is blank' do
		post :rescue_session, params: rescue_session_params(**{ 'Tracking0' => '' })
		expect(response).to be_successful
    @test_ticket.notes.should be_empty
	end

  it 'should not create a note when redis_key_string is nil' do
    remove_integ_redis_key(@redis_key)
		post :rescue_session, format: :json, params: rescue_session_params(**{})
    expect(response).to be_successful
    @test_ticket.notes.should be_empty
	end

  it 'should not create a note when acc_ticket secret mismatches' do
		# get_secret hashes (DateTime.now.to_f * 1000).to_i; two calls in the same ms match (see example below).
		# The mismatch example uses a random wrong secret so it cannot collide with @md5 from before(:each).
		wrong_secret = "spec-mismatch-#{SecureRandom.hex(16)}"
    post :rescue_session, format: :json, params: rescue_session_params(**{ 'Tracking0' => "#{@redis_key}:" + wrong_secret })
    expect(response).to be_successful
    @test_ticket.notes.should be_empty
  end

  it 'should not create a note when ticket is nil' do
    allow(Helpdesk::Ticket).to receive(:find_by).and_return(nil)
		post :rescue_session, format: :json, params: rescue_session_params(**{})
    expect(response).to be_successful
    @test_ticket.notes.should be_empty
  end

	it "should not create a note for archived ticket" do
    ticket = create_ticket({ status: 5}, create_group(@account, {name: 'Tickets'}))
		redis_key = "INTEGRATIONS_LOGMEIN:#{@account.id}:#{ticket.id}:#{@agent.id}"
    set_integ_redis_key(redis_key, @logmein_session_hash.to_json)
		allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
		allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
		allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
		Archive::TicketWorker.new.perform(ticket_id: ticket.id)
		post :rescue_session , format: :json, params: rescue_session_params(**{ 'Tracking0' => "#{redis_key}:" + @md5 })
		response.body.should == @failure_json
  end

  it 'should render error when exception occurs in rescue session' do
    allow_any_instance_of(Integrations::LogmeinController).to receive(:render_to_string).and_raise(StandardError)
    post :rescue_session , format: :json, params: rescue_session_params
    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)['error']).to eq('Error while adding note')
  end

  def rescue_session_params(options = {}, downcase = false)
    type = options.delete('type')

    base_params = {
      'sessionid' => '1234567890',
      'techname' => 'Technician 256102 - 2',
      'techemail' => 'RANDOM EMAIL',
      'tracking0' => "#{@redis_key}:" + @md5,
      'chatlog' => '23:49 Connected to gateway: control.rsc-app24-05.logmeinrescue.com\n23:50 Technician 256102 - 2: hi\n23:50 Jack: hi\n23:50 Jack: format\n23:50 Technician 256102 - 2: test\n23:50 Jack: ok thanks\n23:50 Technician 256102 - 2: closing session now\n23:50 The technician ended the session.\n',
      'note' => 'SOME RANDOM TEXT',
      'worktime' => '45',
      'platform' => 'MAC OS X',
    }
    params = if type.to_s == 'xml'
              { 'session' => base_params }
            elsif type.present?
              base_params
            else
              {
                'Tracking0' => "#{@redis_key}:#{@md5}",
                'ChatLog' => 'SOME RANDOM TEXT',
                'Note' => 'SOME RANDOM TEXT',
                'SessionID' => '1234567890',
                'TechName' => 'RANDOM NAME',
                'TechEmail' => 'RANDOM EMAIL',
                'Platform' => @request.user_agent,
                'WorkTime' => Time.now.zone.to_s
              }
    end
    params = params.transform_keys(&:downcase) if downcase
    params.merge(options || {})
  end
end
