require 'spec_helper'

describe Integrations::BomgarController do
  include TicketHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper

  setup :activate_authlogic

  before(:each) do
    login_admin
  end

  before do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @bomgar_app = FactoryBot.build(
      :installed_application,
      'application_id' => Integrations::Application.find_by(name: 'bomgar').id,
      'account_id' => @account.id,
      'configs' => {
        inputs: {
        'title' => 'bomgar',
        'bomgar_url' => 'freshdesk.bomgar.com',
        'user_name' => 'admin',
        'password' => 'ZZtB0O1qcHGmOMjz24ykC9dBxh/3S4g+kGu+c8SzcUIP9pEoThq4CNRqy9ZV
        bFQmX7q/+C8YdJWbeh/WTJ6zcRfGfgUgb4E+h4tOq5J41BRyGwA+gCPsn/Ob
        Cu8Zipqfq9imy3W2n1HZXGyR2lRkOwPdCRKVrBM8VegYN89XGX4wbYvssbRL
        sAx5TdOOn4rfFjqGU+esfxLQ40qa+inUfVcrjmwXYyS41hD/yW/EOf4umZ3y
        BOgd195UEsmUhUXXPLVeNSmAb5E5nLnzCHT3El1pDbAq/BLdmAJkjGrRzS6W
        fgOxfYwD6EFroRKOlx6MBDRB0aKtYDC/lm85U0fgPg=='
        }
      }
    )
    @bomgar_app.save(validate: false)
    @params = {"event"=>"support_conference_end", "external_key"=>"1", "lsid"=>"1eb5ae99627a450dacca02a4517b79d2", "timestamp"=>"1447744630", "version"=>"1.1", "controller"=>"integrations/bomgar", "action"=>"session_end"}
    @bomgar_api_request_url = "https://freshdesk.bomgar.com/api/reporting?username=admin&password=Opmanager@123&generate_report=SupportSession&lsid=1eb5ae99627a450dacca02a4517b79d2"
    @bomgar_session_string =  "{\"session_type\":\"support\",\"lseq\":\"442\",\"start_time\":{\"__content__\":\"2015-11-17T12:46:18+05:30\",\"timestamp\":\"1447744578\"},\"end_time\":{\"__content__\":\"2015-11-17T12:47:10+05:30\",\"timestamp\":\"1447744630\"},\"duration\":\"00:00:52\",\"public_site\":{\"__content__\":\"Default\",\"id\":\"1\"},\"external_key\":\"1\",\"custom_attributes\":{\"custom_attribute\":[{\"__content__\":\"1\",\"display_name\":\"External Key\",\"code_name\":\"external_key\"},{\"__content__\":\"2\",\"display_name\":\"Agent ID\",\"code_name\":\"agent_id\"}]},\"session_chat_view_url\":\"https://freshdesk.bomgar.com/session_download?lsid=l%3D1eb5ae99627a450dacca02a4517b79d2%3Bh%3Df4fd64d8f5bd9d58cb0b418be53e45ed6a55eabc%3Bt%3Dsd%3Bm%3Dchat&dl_action=chat&view=1\",\"session_chat_download_url\":\"https://freshdesk.bomgar.com/session_download?lsid=l%3D1eb5ae99627a450dacca02a4517b79d2%3Bh%3Df4fd64d8f5bd9d58cb0b418be53e45ed6a55eabc%3Bt%3Dsd%3Bm%3Dchat&dl_action=chat\",\"file_transfer_count\":\"0\",\"file_move_count\":\"0\",\"file_delete_count\":\"0\",\"primary_customer\":{\"__content__\":\"Vignesh\",\"gsnumber\":\"39\"},\"primary_rep\":{\"__content__\":\"Srinivasan\",\"gsnumber\":\"36\",\"id\":\"3\"},\"primary_team\":{\"__content__\":\"General\",\"id\":\"0\"},\"customer_list\":{\"customer\":{\"username\":\"Vignesh\",\"public_ip\":\"14.141.101.134:49598\",\"private_ip\":\"192.168.7.27\",\"hostname\":\"FDLMC174 MacBook Pro\",\"os\":\"Mac OS X Version 10.10.2 (Build 14C109)\",\"primary_cust\":\"1\",\"info\":{\"name\":null,\"company\":null,\"company_code\":null,\"issue\":null,\"details\":null},\"gsnumber\":\"39\"}},\"rep_list\":{\"representative\":{\"username\":\"srinifd\",\"display_name\":\"Srinivasan\",\"public_display_name\":\"Srinivasan\",\"private_display_name\":\"Srinivasan\",\"display_number\":\"2\",\"public_ip\":\"14.141.101.134:64989\",\"private_ip\":\"192.168.7.27\",\"hostname\":\"FDLMC174 MacBook Pro\",\"os\":\"Mac OS X Version 10.10.2 (Build 14C109)\",\"session_owner\":\"1\",\"primary_rep\":\"1\",\"seconds_involved\":\"47\",\"gsnumber\":\"36\",\"id\":\"3\"}},\"team_list\":{\"team\":{\"__content__\":\"General\",\"id\":\"0\",\"primary_team\":\"1\"}},\"rep_survey_list\":{\"rep_exit_survey\":{\"value\":[{\"name\":\"ScriptsRequested\",\"value\":\"\"},{\"name\":\"bomgar-more-effective\",\"value\":\"\"},{\"name\":\"comments\",\"value\":\"\"},{\"name\":\"ease-of-use\",\"value\":\"\"},{\"name\":\"faster-with-bomgar\",\"value\":\"\"},{\"name\":\"kbase_candidate\",\"value\":\"\"},{\"name\":\"satisfaction-with-bomgar\",\"value\":\"\"},{\"name\":\"supervisor_followup\",\"value\":\"\"}],\"gsnumber\":\"36\"}},\"session_details\":{\"event\":[{\"timestamp\":\"1447744578\",\"event_type\":\"Session Start\"},{\"destination\":{\"__content__\":\"Customer Pre-wait Conference\",\"type\":\"system\",\"gsnumber\":\"0\"},\"data\":{\"value\":{\"name\":\"owner\",\"value\":\"Customer Pre-wait Conference\"}},\"timestamp\":\"1447744578\",\"event_type\":\"Conference Owner Changed\"},{\"performed_by\":{\"__content__\":\"Vignesh\",\"type\":\"customer\",\"gsnumber\":\"39\"},\"data\":{\"value\":[{\"name\":\"customer_info\",\"value\":\";name=;company=;company_code=;details=;\"},{\"name\":\"name\",\"value\":\"Vignesh\"},{\"name\":\"private_ip\",\"value\":\"192.168.7.27\"},{\"name\":\"public_ip\",\"value\":\"14.141.101.134:49598\"},{\"name\":\"hostname\",\"value\":\"FDLMC174 MacBook Pro\"},{\"name\":\"os\",\"value\":\"Mac OS X Version 10.10.2 (Build 14C109)\"}]},\"timestamp\":\"1447744578\",\"event_type\":\"Conference Member Added\"},{\"performed_by\":{\"__content__\":\"Vignesh\",\"type\":\"customer\",\"gsnumber\":\"39\"},\"data\":{\"value\":{\"name\":\"state\",\"value\":\"connected\"}},\"timestamp\":\"1447744580\",\"event_type\":\"Conference Member State Changed\"},{\"performed_by\":{\"__content__\":\"Bomgar\",\"type\":\"system\",\"gsnumber\":\"0\"},\"destination\":{\"__content__\":\"All Customers\",\"type\":\"all customers\",\"gsnumber\":\"0\"},\"body\":\"A secure encrypted SSL connection has been established.\",\"timestamp\":\"1447744580\",\"event_type\":\"Chat Message\"},{\"destination\":{\"__content__\":\"General\",\"type\":\"team\",\"gsnumber\":\"0\"},\"data\":{\"value\":{\"name\":\"owner\",\"value\":\"General\"}},\"timestamp\":\"1447744580\",\"event_type\":\"Conference Owner Changed\"},{\"performed_by\":{\"__content__\":\"Bomgar\",\"type\":\"system\",\"gsnumber\":\"0\"},\"destination\":{\"__content__\":\"All Customers\",\"type\":\"all customers\",\"gsnumber\":\"0\"},\"body\":\"Your support representative will be with you shortly. This session may be recorded for quality assurance.\\n[b][color=blue]Your position in queue is 1.[/b][/color]\",\"timestamp\":\"1447744580\",\"event_type\":\"Chat Message\"},{\"performed_by\":{\"__content__\":\"Bomgar\",\"type\":\"system\",\"gsnumber\":\"0\"},\"data\":{\"value\":[{\"name\":\"user_id\",\"value\":\"3\"},{\"name\":\"username\",\"value\":\"srinifd\"},{\"name\":\"timeout\",\"value\":\"30\"}]},\"timestamp\":\"1447744580\",\"event_type\":\"Session Assigned\"},{\"system_information\":{\"category\":{\"description\":{\"field\":[{\"name\":\"Application Version\"},{\"name\":\"System Version\"},{\"name\":\"Processor Type\"},{\"name\":\"Processor Speed\"},{\"name\":\"Number of Processors\"},{\"name\":\"L2 Cache (per processor)\"},{\"name\":\"Memory\"},{\"name\":\"Bus Speed\"},{\"name\":\"Serial Number\"},{\"name\":\"Machine Class\"},{\"name\":\"Machine Model\"},{\"name\":\"Computer Name\"},{\"name\":\"User Name\"},{\"name\":\"System Up Time\"}]},\"data\":{\"row\":{\"field\":[{\"__content__\":\"\\n\\t\\t\\t\\t\\t\\t15.1.4 (58408)\\n\\t\\t\\t\\t\\t\",\"id\":\"Application Version\"},{\"__content__\":\"\\n\\t\\t\\t\\t\\t\\t10.10.2\\n\\t\\t\\t\\t\\t\",\"id\":\"System Version\"},{\"__content__\":\"\\n\\t\\t\\t\\t\\t\\t7,4\\n\\t\\t\\t\\t\\t\",\"id\":\"Processor Type\"},{\"__content__\":\"\\n\\t\\t\\t\\t\\t\\t2.50 GHz\\n\\t\\t\\t\\t\\t\",\"id\":\"Processor Speed\"},{\"__content__\":\"\\n\\t\\t\\t\\t\\t\\t4\\n\\t\\t\\t\\t\\t\",\"id\":\"Number of Processors\"},{\"__content__\":\"\\n\\t\\t\\t\\t\\t\\t256 KBytes\\n\\t\\t\\t\\t\\t\",\"id\":\"L2 Cache (per processor)\"},{\"__content__\":\"\\n\\t\\t\\t\\t\\t\\t8.00 GB\\n\\t\\t\\t\\t\\t\",\"id\":\"Memory\"},{\"__content__\":\"\\n\\t\\t\\t\\t\\t\\t100.00 MHz\\n\\t\\t\\t\\t\\t\",\"id\":\"Bus Speed\"},{\"__content__\":\"\\n\\t\\t\\t\\t\\t\\tC1MMJ06QDTY3\\n\\t\\t\\t\\t\\t\",\"id\":\"Serial Number\"},{\"__content__\":\"\\n\\t\\t\\t\\t\\t\\tx86_64\\n\\t\\t\\t\\t\\t\",\"id\":\"Machine Class\"},{\"__content__\":\"\\n\\t\\t\\t\\t\\t\\tMacBookPro9,2\\n\\t\\t\\t\\t\\t\",\"id\":\"Machine Model\"},{\"__content__\":\"\\n\\t\\t\\t\\t\\t\\tFDLMC174 MacBook Pro\\n\\t\\t\\t\\t\\t\",\"id\":\"Computer Name\"},{\"__content__\":\"\\n\\t\\t\\t\\t\\t\\tVignesh\\n\\t\\t\\t\\t\\t\",\"id\":\"User Name\"},{\"__content__\":\"\\n\\t\\t\\t\\t\\t\\t12:46  up 5 days, 16:08, 8 users, load averages: 2.15 1.92 1.69\\n\\t\\t\\t\\t\\t\",\"id\":\"System Up Time\"}]}},\"name\":\"General\"}},\"timestamp\":\"1447744581\",\"event_type\":\"System Information Retrieved\"},{\"performed_by\":{\"__content__\":\"Bomgar\",\"type\":\"system\",\"gsnumber\":\"0\"},\"data\":{\"value\":{\"name\":\"response\",\"value\":\"accept\"}},\"timestamp\":\"1447744583\",\"event_type\":\"Session Assignment Response\"},{\"performed_by\":{\"__content__\":\"Bomgar\",\"type\":\"system\",\"gsnumber\":\"0\"},\"destination\":{\"__content__\":\"All Representatives\",\"type\":\"all representatives\",\"gsnumber\":\"0\"},\"body\":\"This session has been transferred to Srinivasan.\",\"timestamp\":\"1447744583\",\"event_type\":\"Chat Message\"},{\"performed_by\":{\"__content__\":\"Bomgar\",\"type\":\"system\",\"gsnumber\":\"0\"},\"destination\":{\"__content__\":\"All Customers\",\"type\":\"all customers\",\"gsnumber\":\"0\"},\"body\":\"This session has been transferred to Srinivasan.\",\"timestamp\":\"1447744583\",\"event_type\":\"Chat Message\"},{\"destination\":{\"__content__\":\"Srinivasan\",\"type\":\"representative\",\"gsnumber\":\"36\"},\"data\":{\"value\":{\"name\":\"owner\",\"value\":\"Srinivasan\"}},\"timestamp\":\"1447744583\",\"event_type\":\"Conference Owner Changed\"},{\"performed_by\":{\"__content__\":\"Srinivasan\",\"type\":\"representative\",\"gsnumber\":\"36\"},\"data\":{\"value\":[{\"name\":\"private_name\",\"value\":\"Srinivasan\"},{\"name\":\"public_name\",\"value\":\"Srinivasan\"},{\"name\":\"username\",\"value\":\"srinifd\"},{\"name\":\"private_ip\",\"value\":\"192.168.7.27\"},{\"name\":\"public_ip\",\"value\":\"14.141.101.134:64989\"},{\"name\":\"hostname\",\"value\":\"FDLMC174 MacBook Pro\"},{\"name\":\"os\",\"value\":\"Mac OS X Version 10.10.2 (Build 14C109)\"},{\"name\":\"user_id\",\"value\":\"3\"}]},\"timestamp\":\"1447744583\",\"event_type\":\"Conference Member Added\"},{\"performed_by\":{\"__content__\":\"Vignesh\",\"type\":\"customer\",\"gsnumber\":\"39\"},\"destination\":{\"__content__\":\"Everyone\",\"type\":\"everyone\",\"gsnumber\":\"0\"},\"body\":\"hi agent\",\"timestamp\":\"1447744594\",\"event_type\":\"Chat Message\"},{\"performed_by\":{\"__content__\":\"Vignesh\",\"type\":\"customer\",\"gsnumber\":\"39\"},\"destination\":{\"__content__\":\"Everyone\",\"type\":\"everyone\",\"gsnumber\":\"0\"},\"body\":\"the problem is\",\"timestamp\":\"1447744597\",\"event_type\":\"Chat Message\"},{\"performed_by\":{\"__content__\":\"Vignesh\",\"type\":\"customer\",\"gsnumber\":\"39\"},\"destination\":{\"__content__\":\"Everyone\",\"type\":\"everyone\",\"gsnumber\":\"0\"},\"body\":\"i cannot reach office\",\"timestamp\":\"1447744602\",\"event_type\":\"Chat Message\"},{\"performed_by\":{\"__content__\":\"Srinivasan\",\"type\":\"representative\",\"gsnumber\":\"36\"},\"destination\":{\"__content__\":\"Everyone\",\"type\":\"everyone\",\"gsnumber\":\"0\"},\"body\":\"ok\",\"timestamp\":\"1447744619\",\"event_type\":\"Chat Message\"},{\"performed_by\":{\"__content__\":\"Srinivasan\",\"type\":\"representative\",\"gsnumber\":\"36\"},\"destination\":{\"__content__\":\"Everyone\",\"type\":\"everyone\",\"gsnumber\":\"0\"},\"body\":\"WFH\",\"timestamp\":\"1447744624\",\"event_type\":\"Chat Message\"},{\"performed_by\":{\"__content__\":\"Vignesh\",\"type\":\"customer\",\"gsnumber\":\"39\"},\"timestamp\":\"1447744628\",\"event_type\":\"Conference Member Departed\"},{\"performed_by\":{\"__content__\":\"Srinivasan\",\"type\":\"representative\",\"gsnumber\":\"36\"},\"timestamp\":\"1447744630\",\"event_type\":\"Conference Member Departed\"},{\"timestamp\":\"1447744630\",\"event_type\":\"Session End\"},{\"performed_by\":{\"__content__\":\"Srinivasan\",\"type\":\"representative\",\"gsnumber\":\"36\"},\"data\":{\"value\":[{\"name\":\"ScriptsRequested\",\"value\":\"\"},{\"name\":\"bomgar-more-effective\",\"value\":\"\"},{\"name\":\"comments\",\"value\":\"\"},{\"name\":\"ease-of-use\",\"value\":\"\"},{\"name\":\"faster-with-bomgar\",\"value\":\"\"},{\"name\":\"kbase_candidate\",\"value\":\"\"},{\"name\":\"satisfaction-with-bomgar\",\"value\":\"\"},{\"name\":\"supervisor_followup\",\"value\":\"\"}]},\"timestamp\":\"1447744630\",\"event_type\":\"Representative Exit Survey\"}]},\"lsid\":\"1eb5ae99627a450dacca02a4517b79d2\"}".gsub("Vignesh", "REQUESTER")
  end

  def get_bomgar_response bomgar_session
    {
      "session_list" => {
        "session" => bomgar_session
      }
    }
  end

  def get_params(display_id=nil)
    @params.merge({"external_key" => display_id})
  end

  describe "GET #session_end" do

    it "should add a note to ticket" do
      test_ticket = create_ticket
      @bomgar_session = JSON.parse(@bomgar_session_string.gsub("REQUESTER", test_ticket.requester.name)).with_indifferent_access
      @bomgar_session[:external_key] = test_ticket.display_id
      stub_request(:any, @bomgar_api_request_url).to_return(:body => get_bomgar_response(@bomgar_session).to_json, :headers => {:content_type => "application/json"}, :status => 200)
      get :session_end, params: get_params(test_ticket.display_id)
      expect(response).to be_successful
      test_ticket.reload
      test_ticket.notes.count.should_not eql 0
    end

    it "should create a ticket for an existing requester" do
      user = add_new_user(@account)
      @bomgar_session = JSON.parse(@bomgar_session_string.gsub("REQUESTER", user.name)).with_indifferent_access
      @bomgar_session[:custom_attributes]["custom_attribute"] << {"__content__"=>user.id, "display_name"=>"Requester ID", "code_name"=>"requester_id"}
      stub_request(:any, @bomgar_api_request_url).to_return(:body => get_bomgar_response(@bomgar_session).to_json, :headers => {:content_type => "application/json"}, :status => 200)
      get :session_end, params: get_params
      expect(response).to be_successful
      @account.tickets.find_by(subject: "Chat with #{user.name}", requester_id: user.id).should be_an_instance_of(Helpdesk::Ticket)
    end

    it "should create a new requester when creating a ticket" do
      new_requester_name = "testuser#{Time.now.utc.to_i.to_s}"
      @bomgar_session = JSON.parse(@bomgar_session_string.gsub("REQUESTER", new_requester_name)).with_indifferent_access
      stub_request(:any, @bomgar_api_request_url).to_return(:body => get_bomgar_response(@bomgar_session).to_json, :headers => {:content_type => "application/json"},:status => 200)
      get :session_end, params: get_params
      expect(response).to be_successful
      @account.tickets.find_by(subject: "Chat with #{new_requester_name}").should be_an_instance_of(Helpdesk::Ticket)
    end

    it "should attach a CI's user as requester when creating a ticket" do
      user = add_new_user(@account)
      ci = create_config_item(requester_id: user.id, user_id: user.id, ci_type_id: Cmdb::CiType.hardware.id)
      hostname = "TEST_COMPUTER#{Time.now.utc.to_i.to_s}"
      ci.build_cmdb_ci_level_1_field.string_ci_50 = hostname
      ci.cmdb_ci_level_1_field.save
      @bomgar_session = JSON.parse(@bomgar_session_string.gsub("REQUESTER", "#{hostname}[Pinned]")).with_indifferent_access
      stub_request(:any, @bomgar_api_request_url).to_return(:body => get_bomgar_response(@bomgar_session).to_json, :headers => {:content_type => "application/json"},:status => 200)
      get :session_end, params: get_params
      expect(response).to be_successful
      @account.tickets.find_by(subject: "Chat with #{user.name}").should be_an_instance_of(Helpdesk::Ticket)
    ensure
      ci&.destroy
    end

    it "should create ticket with system user when a CI has no user" do
      ci = create_config_item(ci_type_id: Cmdb::CiType.hardware.id)
      hostname = "TEST_COMPUTER_1#{Time.now.utc.to_i.to_s}"
      ci.build_cmdb_ci_level_1_field.string_ci_50 = hostname
      ci.cmdb_ci_level_1_field.save
      @bomgar_session = JSON.parse(@bomgar_session_string.gsub("REQUESTER", "#{hostname}[Pinned]")).with_indifferent_access
      stub_request(:any, @bomgar_api_request_url).to_return(:body => get_bomgar_response(@bomgar_session).to_json, :headers => {:content_type => "application/json"},:status => 200)
      get :session_end, params: get_params
      expect(response).to be_successful
      system_user = Account.current.system_user_from_cache
      ticket = @account.tickets.find_by(subject: "Chat with #{hostname}[Pinned]")
      ticket.should be_an_instance_of(Helpdesk::Ticket)
      ticket.requester.name.should eql "System"
    ensure
      ci&.destroy
    end

    it "should create ticket with details in the subject" do
      details = "DETAILS#{Time.now.utc.to_i.to_s}"
      user = add_new_user(@account)
      @bomgar_session = JSON.parse(@bomgar_session_string.gsub("REQUESTER", user.name)).with_indifferent_access
      @bomgar_session["customer_list"]["customer"]["info"]["details"] = details
      stub_request(:any, @bomgar_api_request_url).to_return(:body => get_bomgar_response(@bomgar_session).to_json, :headers => {:content_type => "application/json"},:status => 200)
      get :session_end, params: get_params
      expect(response).to be_successful
      @account.tickets.find_by(subject: details).should be_an_instance_of(Helpdesk::Ticket)
    end

    it "should add a work note as a note to ticket" do
      details = "DETAILS#{Time.now.utc.to_i.to_s}"
      user = add_new_user(@account)
      @bomgar_session = JSON.parse(@bomgar_session_string.gsub("REQUESTER", user.name)).with_indifferent_access
      @bomgar_session["customer_list"]["customer"]["info"]["details"] = details
      @bomgar_session["session_details"]["event"] << {
        "performed_by"=>{"__content__"=>"Srinivasan", 
          "type"=>"representative", 
          "gsnumber"=>"36"}, 
          "destination"=>{"__content__"=>"Everyone", "type"=>"everyone", "gsnumber"=>"0"}, 
          "body"=>"THIS IS A TEST BODY", 
          "timestamp"=>"1447744624", 
          "event_type"=>"Session Note Added"
      }
      stub_request(:any, @bomgar_api_request_url).to_return(:body => get_bomgar_response(@bomgar_session).to_json, :headers => {:content_type => "application/json"},:status => 200)
      get :session_end, params: get_params
      expect(response).to be_successful
      @account.tickets.find_by(subject: details).should be_an_instance_of(Helpdesk::Ticket)
    end

    it "should add a note with only ticket id as custom_attribute" do
      user = add_new_user(@account)
      test_ticket = create_ticket(requester_id: user.id)
      @bomgar_session = JSON.parse(@bomgar_session_string.gsub("REQUESTER", test_ticket.requester.name)).with_indifferent_access
      @bomgar_session[:custom_attributes]["custom_attribute"] = {"__content__"=>test_ticket.display_id, "display_name"=>"External Key", "code_name"=>"external_key"}
      @bomgar_session[:external_key] = test_ticket.display_id
      stub_request(:any, @bomgar_api_request_url).to_return(:body => get_bomgar_response(@bomgar_session).to_json, :headers => {:content_type => "application/json"},:status => 200)
      get :session_end, params: get_params(test_ticket.display_id)
      expect(response).to be_successful
      test_ticket.reload
      test_ticket.notes.count.should_not eql 0
    end

    it "should raise Httparty::ResponseError when the bomgar is not reachable" do
      new_requester_name = "testuser#{Time.now.utc.to_i.to_s}"
      @bomgar_session = JSON.parse(@bomgar_session_string.gsub("REQUESTER", new_requester_name)).with_indifferent_access
      stub_request(:any, @bomgar_api_request_url).to_return(status: 502)
      get :session_end, params: get_params
      expect(response.status).to eq(422)
    end

  end

end
