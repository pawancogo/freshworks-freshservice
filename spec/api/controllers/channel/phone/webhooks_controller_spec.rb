require 'spec_helper'
module Channel
  module Phone
    RSpec.describe WebhooksController, type: :controller, v2_controller: true do
      include PhoneControllerTestHelper
      before do
        setup
        common_setup
      end
      def common_setup
        freshcaller_application = Integrations::Application.find_by(name: Integrations::Constants::HIDDEN_APPS[:freshcaller])
        Account.current.installed_applications.build(
          application: freshcaller_application,
          configs: ({ domain_name: Faker::Internet.url, account_id: Account.current.id, email: Faker::Internet.email })
        ).save
        create_agent
        set_fc_authentication
      end

      it "delete account" do
        @installed_app_count = @account.installed_applications.count
        delete(:delete_account, controller_params)
        expect((@account.installed_applications.count == (@installed_app_count - 1))).to be_truthy
        assert_response(204)
        assert_includes(response.body, "success")
      end

      it "call agents recording updated" do
        create_ticket
        create_int_res_ticket
        recording_duration = 76
        post(:call_events, controller_params({ :payload_type => "recording_updated", :webhook => ({ :payload => ({ :id => 111111111, :direction => "outgoing", :external_number => nil, :status => "completed", :from => Faker::PhoneNumber.phone_number, :number => Faker::PhoneNumber.phone_number, :number_name => nil, :number_country => "US", :total_duration => nil, :call_queue_id => nil, :recording_url => nil, :recording_duration => recording_duration, :transfered_at => -1, :queue_name => nil, :ancestry => nil, :cost => "0.00", :supervised_agent => nil, :conversation => nil, :business_hour_call => true, :team_name => nil, :bill_duration => nil, :caller => ({ :id => 3428, :number => Faker::PhoneNumber.phone_number, :caller_type => "normal" }), :contact => ({ :id => 1111, :name => Faker::Name.name, :email => nil }), :agent_legs => ([{ :id => 1111, :user_id => @fc_user.id, :email => @fc_user.email, :status => 1, :duration => 108, :cost => nil, :connected_type => 1, :conference_sid => nil, :source_app => "freshservice", :device_type => 1, :ringing_duration => nil }]) }) }) }, false))
        assert_response(200)
        assert_includes(response.body, "success")
        expect((@ticket.integrated_resources.first[:config_data].present? == true)).to be_truthy
        expect((@ticket.integrated_resources.first[:config_data][:duration_in_seconds])).to eq(recording_duration)
      end

      it 'stores recording_duration in seconds as such' do
        create_ticket
        call_duration = 19820 # seconds
        call_id = Faker::Number.number(digits: 10)
        installed_app = Integrations::InstalledApplication.new(configs: { fc_account_id: Faker::Number.number(digits: 4)}, account_id: @account.id)
        allow_any_instance_of(Account).to receive(:freshcaller_account).and_return(installed_app)
        create_int_res_ticket(call_id: call_id)
        post :call_events, params: { payload_type: 'recording_updated', webhook: ({ payload: ({ id: call_id, direction: 'incoming', external_number: nil, status: 'completed', transcription_status: 'completed', transcription: 'test message', call_transcription: nil, from: Faker::PhoneNumber.phone_number, number: Faker::PhoneNumber.phone_number, number_name: nil, number_country: 'US', total_duration: nil, call_queue_id: nil, recording_url: nil, recording_duration: call_duration, transfered_at: -1, queue_name: nil, ancestry: nil, cost: '0.00', supervised_agent: nil, conversation: nil, business_hour_call: true, team_name: nil, bill_duration: nil, caller: ({ id: 3428, number: Faker::PhoneNumber.phone_number, caller_type: 'normal' }), contact: ({ id: 1111, name: Faker::Name.name, email: nil }), agent_legs: ([{ id: 1111, user_id: @fc_user.id, email: @fc_user.email, status: 1, duration: 88, cost: nil, connected_type: 1, conference_sid: nil, source_app: 'freshservice', device_type: 1, ringing_duration: nil }]) }) }) }, format: 'json'
        expect(response.status).to eq(200)
        int_resource = Integrations::IntegratedResource.find_by(account_id: @account.id, remote_integratable_id: call_id)
        expect(int_resource.config_data[:duration_in_seconds]).to eq(call_duration)
      end

      it "call agents recording updated trans inprogress" do
        create_ticket
        create_int_res_ticket
        transcription_status = "in-progress"
        post(:call_events, controller_params({ :payload_type => "recording_updated", :webhook => ({ :payload => ({ :id => 111111111, :direction => "incoming", :external_number => nil, :status => "completed", :transcription_status => transcription_status, :transcription => nil, :call_transcription => nil, :from => Faker::PhoneNumber.phone_number, :number => Faker::PhoneNumber.phone_number, :number_name => nil, :number_country => "US", :total_duration => nil, :call_queue_id => nil, :recording_url => nil, :recording_duration => 70, :transfered_at => -1, :queue_name => nil, :ancestry => nil, :cost => "0.00", :supervised_agent => nil, :conversation => nil, :business_hour_call => true, :team_name => nil, :bill_duration => nil, :caller => ({ :id => 3428, :number => Faker::PhoneNumber.phone_number, :caller_type => "normal" }), :contact => ({ :id => 1111, :name => Faker::Name.name, :email => nil }), :agent_legs => ([{ :id => 1111, :user_id => @fc_user.id, :email => @fc_user.email, :status => 1, :duration => 98, :cost => nil, :connected_type => 1, :conference_sid => nil, :source_app => "freshservice", :device_type => 1, :ringing_duration => nil }]) }) }) }, false))
        assert_response(200)
        assert_includes(response.body, "success")
        expect((@ticket.integrated_resources.first[:config_data].present? == true)).to be_truthy
        expect((@ticket.integrated_resources.first[:config_data][:transcription_status] == transcription_status)).to be_truthy
      end
      it "call agents recording updated trans completed" do
        create_ticket
        create_int_res_ticket
        transcription_status = "completed"
        transcription_msg = "Please call me. transcription testmsg"
        post(:call_events, controller_params({ :payload_type => "recording_updated", :webhook => ({ :payload => ({ :id => 111111111, :direction => "incoming", :external_number => nil, :status => "completed", :transcription_status => transcription_status, :transcription => transcription_msg, :call_transcription => nil, :from => Faker::PhoneNumber.phone_number, :number => Faker::PhoneNumber.phone_number, :number_name => nil, :number_country => "US", :total_duration => nil, :call_queue_id => nil, :recording_url => nil, :recording_duration => 46, :transfered_at => -1, :queue_name => nil, :ancestry => nil, :cost => "0.00", :supervised_agent => nil, :conversation => nil, :business_hour_call => true, :team_name => nil, :bill_duration => nil, :caller => ({ :id => 3428, :number => Faker::PhoneNumber.phone_number, :caller_type => "normal" }), :contact => ({ :id => 1111, :name => Faker::Name.name, :email => nil }), :agent_legs => ([{ :id => 1111, :user_id => @fc_user.id, :email => @fc_user.email, :status => 1, :duration => 88, :cost => nil, :connected_type => 1, :conference_sid => nil, :source_app => "freshservice", :device_type => 1, :ringing_duration => nil }]) }) }) }, false))
        assert_response(200)
        assert_includes(response.body, "success")
        expect((@ticket.integrated_resources.first[:config_data].present? == true)).to be_truthy
        expect((@ticket.integrated_resources.first[:config_data][:transcription] == transcription_msg)).to be_truthy
        expect((@ticket.integrated_resources.first[:config_data][:transcription_status] == transcription_status)).to be_truthy
      end

      it "call agents recording updated trans invalid" do
        create_ticket
        create_int_res_ticket
        transcription_status = "in-progress"
        post(:call_events, controller_params({ :payload_type => "recording_updated", :webhook => ({ :payload => ({ :id => 111111111, :direction => "incoming", :external_number => nil, :status => "completed", :transcription_status => "invalid", :transcription => nil, :call_transcription => nil, :from => Faker::PhoneNumber.phone_number, :number => Faker::PhoneNumber.phone_number, :number_name => nil, :number_country => "US", :total_duration => nil, :call_queue_id => nil, :recording_url => nil, :recording_duration => 70, :transfered_at => -1, :queue_name => nil, :ancestry => nil, :cost => "0.00", :supervised_agent => nil, :conversation => nil, :business_hour_call => true, :team_name => nil, :bill_duration => nil, :caller => ({ :id => 3428, :number => Faker::PhoneNumber.phone_number, :caller_type => "normal" }), :contact => ({ :id => 1111, :name => Faker::Name.name, :email => nil }), :agent_legs => ([{ :id => 1111, :user_id => @fc_user.id, :email => @fc_user.email, :status => 1, :duration => 98, :cost => nil, :connected_type => 1, :conference_sid => nil, :source_app => "freshservice", :device_type => 1, :ringing_duration => nil }]) }) }) }, false))
        assert_response(200)
        assert_includes(response.body, "success")
        expect((@ticket.integrated_resources.first[:config_data].present? == true)).to be_truthy
        expect((@ticket.integrated_resources.first[:config_data][:transcription_status] == transcription_status)).to be_truthy
      end
      it "call agents call notes create" do
        allow(controller).to receive(:freshcaller_add_resource).and_return(true)
        create_ticket
        create_int_res_ticket
        note_count = @ticket.notes.count
        post(:call_events, controller_params({ :payload_type => "call_notes", :webhook => ({ :call_id => "111111111", :note => "add note", :agent_number => Faker::PhoneNumber.phone_number, :duration => 19, :agent_email => @fc_user.email, :customer_number => Faker::PhoneNumber.phone_number }) }, false))
        assert_response(200)
        assert_includes(response.body, "ticket")
        expect((@ticket.notes.count == (note_count + 1))).to be_truthy

      end
      it "call agents call notes update" do
        allow(controller).to receive(:freshcaller_add_resource).and_return(true)
        create_ticket
        create_note
        note_count = @ticket.notes.count
        integrated_resource_note
        post(:call_events, controller_params({ :payload_type => "call_notes", :webhook => ({ :call_id => "111111111", :note => "add note", :agent_number => Faker::PhoneNumber.phone_number, :duration => 19, :agent_email => @fc_user.email, :customer_number => Faker::PhoneNumber.phone_number }) }, false))
        assert_response(200)
        assert_includes(response.body, "ticket")
        expect((@ticket.notes.count == note_count)).to be_truthy

      end
      it "call agents call notes without ticket" do
        begin
          (allow(controller).to receive(:freshcaller_add_resource).and_return(true)
          post(:call_events, controller_params({ :payload_type => "call_notes", :webhook => ({ :call_id => "111111111", :note => "add note", :agent_number => Faker::PhoneNumber.phone_number, :duration => 19, :agent_email => @fc_user.email, :customer_number => Faker::PhoneNumber.phone_number }) }, false))
          assert_response(404)
          expect("").to(eq(response.body)))
        ensure

        end
      end
      it "call agents call created" do
        post(:call_events, controller_params({ :payload_type => "call_created", :fc_account_id => 111, :webhook => ({ :payload => ({ :id => 1111, :direction => "outgoing", :status => "default", :from => Faker::PhoneNumber.phone_number, :number => Faker::PhoneNumber.phone_number, :total_duration => nil, :call_queue_id => nil, :recording_url => nil, :recording_duration => nil, :transfered_at => 1542548219, :queue_name => nil, :ancestry => nil, :cost => "0.00", :business_hour_call => true, :team_name => nil, :bill_duration => nil, :caller => ({ :id => 3428, :number => Faker::PhoneNumber.phone_number, :caller_type => "normal" }), :contact => ({ :id => 1111, :name => Faker::Name.name, :email => nil }), :agent_legs => nil }) }) }, false))
        assert_response(400)
        assert_includes(response.body, "It should be one of these values: 'voicemail_inprogress,voicemail,abandoned,completed")
      end
      it "call agents call completed" do
        allow(controller).to receive(:freshcaller_add_resource).and_return(true)
        create_ticket
        create_int_res_ticket
        post(:call_events, controller_params({ :payload_type => "add_ticket", :webhook => ({ :call_id => "111111111", :ticket_display_id => @ticket.display_id.to_s, :customer_number => Faker::PhoneNumber.phone_number, :agent_number => Faker::PhoneNumber.phone_number }) }, false))
        assert_response(200)
        assert_includes(response.body, "ticket")

      end
      it "call agents call updated" do
        allow(controller).to receive(:freshcaller_add_resource).and_return(true)
        post(:call_events, controller_params({ :payload_type => "call_updated", :fc_account_id => 111, :webhook => ({ :payload => ({ :id => 1111, :direction => "incoming", :status => "abandoned", :from => Faker::PhoneNumber.phone_number, :number => Faker::PhoneNumber.phone_number, :total_duration => nil, :call_queue_id => nil, :recording_url => nil, :recording_duration => nil, :queue_name => nil, :ancestry => nil, :cost => "0.00", :business_hour_call => true, :team_name => nil, :bill_duration => nil, :caller => ({ :id => 3428, :number => Faker::PhoneNumber.phone_number, :caller_type => "normal" }), :contact => ({ :id => 1111, :name => Faker::Name.name, :email => nil }), :agent_legs => nil }) }) }, false))
        assert_response(200)
        assert_includes(response.body, "success")

      end
      it "freshcaller error" do
        allow_any_instance_of(Integrations::IntegratedResource).to receive(:save).and_return(false)
        allow(controller).to receive(:freshcaller_add_resource).and_return(true)
        create_ticket
        post(:call_events, controller_params({ :payload_type => "add_ticket", :webhook => ({ :call_id => "111111111", :ticket_display_id => @ticket.display_id.to_s, :customer_number => Faker::PhoneNumber.phone_number, :agent_number => Faker::PhoneNumber.phone_number }) }, false))
        assert_response(500)

        assert_includes(response.body, "We're sorry, but something went wrong")

      end
      it "freshcaller not linked error" do
        allow(controller).to receive(:freshcaller_app).and_return(false)
        create_ticket
        create_int_res_ticket
        post(:call_events, controller_params({ :payload_type => "add_ticket", :webhook => ({ :call_id => "111111111", :ticket_display_id => @ticket.display_id.to_s, :customer_number => Faker::PhoneNumber.phone_number, :agent_number => Faker::PhoneNumber.phone_number }) }, false))
        assert_response(403)
        assert_includes(response.body, "Account not integrated with freshcaller")

      end
      it "call agents call updated with generate title" do
        allow(controller).to receive(:freshcaller_add_resource).and_return(true)
        from_number = Faker::PhoneNumber.phone_number.to_s
        to_number = Faker::PhoneNumber.phone_number.to_s
        post(:call_events, controller_params({ :payload_type => "call_updated", :fc_account_id => 111, :webhook => ({ :payload => ({ :id => 111, :direction => "incoming", :status => "abandoned", :from => from_number, :number => to_number, :total_duration => nil, :call_queue_id => nil, :recording_url => nil, :recording_duration => nil, :queue_name => nil, :ancestry => nil, :cost => "0.00", :business_hour_call => true, :team_name => nil, :bill_duration => nil, :caller => ({ :id => 3428, :number => Faker::PhoneNumber.phone_number, :caller_type => "normal" }), :contact => ({ :id => 1111, :name => Faker::Name.name, :email => nil }), :agent_legs => nil }) }) }, false))
        result = ((("Abandoned call from " + from_number) + " to ") + to_number)
        Helpdesk::Ticket.all.detect { |ticket| (ticket.subject == result) }.present?

      end

      after do
        (@ticket and @ticket.destroy)
      end
    end
  end
end
