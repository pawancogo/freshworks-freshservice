require 'spec_helper'
module Channel
  module Phone
    RSpec.describe SettingsController, type: :controller, v2_controller: true do
      include PhoneControllerTestHelper
      before do
        setup
        common_setup
      end
      def common_setup
        @fc_user = add_agent(@account, :name => Faker::Name.name, :email => Faker::Internet.email, :active => 1, :role => 1, :agent => 1, :role_ids => ([@account.roles.find_by(:name => (SpecConstants::ACCOUNT_ADMIN)).id.to_s]), :ticket_permission => 1)
      end

      describe 'user session actions validations' do
        before do
          allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(true)
        end

        context 'when CHANNEL_API_JWT_ENFORCED is set' do
          %w[link_account signup_account get_fc_account redirect_to_fc add_member remove_member ticket_call_assoc play_recording].each do |action_name|
            it "does not force JWT auth for #{action_name} (allows user session)" do
              allow(@controller).to receive(:action_name).and_return(action_name)
              expect(@controller.safe_send(:force_jwt_auth?)).to be false
            end
          end
        end

        context 'when CHANNEL_API_JWT_ENFORCED is not set (legacy flow)' do
          before do
            allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(false)
          end

          it 'does not force JWT auth for any action' do
            %w[link_account signup_account get_fc_account redirect_to_fc add_member remove_member ticket_call_assoc play_recording].each do |action|
              allow(@controller).to receive(:action_name).and_return(action)
              expect(@controller.safe_send(:force_jwt_auth?)).to be false
            end
          end
        end
      end

      describe '#force_jwt_auth_except_actions' do
        it 'returns the expected user session actions' do
          expect(@controller.safe_send(:force_jwt_auth_except_actions)).to eq(%w[link_account signup_account get_fc_account redirect_to_fc add_member remove_member ticket_call_assoc play_recording])
        end
      end

      it "freshcaller signup account" do
        begin
          (allow_any_instance_of(Freshcaller::Account).to receive(:save).and_return(@fc_user)
          post(:signup_account, controller_params(:email => @fc_user.email, :password => Faker::Name.name))
          assert_response(204))
        ensure

        end
      end
      it "freshcaller signup account with freshidv2" do
        begin
          (allow_any_instance_of(Freshcaller::Account).to receive(:save).and_return(@fc_user)
          allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
          post(:signup_account, controller_params(:email => @fc_user.email, :password => Faker::Name.name))
          assert_response(204))
        ensure


        end
      end
      it "freshcaller link account" do
        allow_any_instance_of(Freshcaller::Account).to receive(:link).and_return(@fc_user)
        post :link_account, params: controller_params({ setting: {}, email: @fc_user.email, password: Faker::Name.name, domain: Faker::Internet.domain_word }, false)[:params]
        assert_response(204)

      end

      it 'freshcaller link with invalid domain' do
        allow_any_instance_of(Freshcaller::Account).to receive(:link).and_return(@fc_user)
        post :link_account, params: controller_params({ setting: {}, email: @fc_user.email, password: Faker::Name.name, domain: Faker::Internet.url }, false)[:params]
        assert_includes(response.body, "It should be in the 'valid domain' format")
      end

      it "freshcaller signup to already linked account" do
        begin
          (save_installed_app
          allow_any_instance_of(Freshcaller::Account).to receive(:save).and_return(@fc_user)
          post(:signup_account, controller_params(:domain => Faker::Internet.url, :email => @fc_user.email, :password => Faker::Name.name))
          assert_response(400)
          assert_includes(response.body, "Account already integrated with freshcaller"))
        ensure

        end
      end
      it "freshcaller link with invalid email" do
        begin
          (allow_any_instance_of(Freshcaller::Account).to receive(:save).and_return(@fc_user)
           post :link_account, params: controller_params({ setting: {}, domain: Faker::Internet.domain_word, email: Faker::Name.name, password: Faker::Name.name }, false)[:params]
          assert_includes(response.body, "It should be in the 'valid email address' format"))
        ensure

        end
      end
      it "add agent" do
        begin
          (save_installed_app
          allow_any_instance_of(Freshcaller::Account).to receive(:create_user).and_return(@fc_user)
          allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
          user_count = @account.user_credentials.count
          post(:add_member, controller_params(:user_id => @fc_user.id))
          assert_response(200)
          expect((@account.user_credentials.count == (user_count + 1))).to be_truthy)
        ensure


          @fc_user.user_credentials.destroy_all
        end
      end
      it "remove agent" do
        save_installed_app
        user_cred = build_fc_user(@fc_user.id, @fc_user.id, @account.installed_applications.first)
        user_cred.save
        user_count = @account.user_credentials.count
        delete(:remove_member, controller_params(:user_id => @fc_user.id))
        assert_response(204)
        expect((@account.user_credentials.count == (user_count - 1))).to be_truthy
      end
      it "get fc account" do
        begin
          (save_installed_app
          allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
          user_cred = build_fc_user(@fc_user.id, @fc_user.id, @account.installed_applications.first)
          user_cred.save
          get(:get_fc_account, controller_params)
          assert_response(200)
          assert_includes(response.body, "freshcaller_account"))
        ensure

        end
      end
      it "redirect to fc" do
        save_installed_app
        get(:redirect_to_fc, controller_params)
        assert_response(200)
        assert_includes(response.body, "account_url")
      end
      it "freshcaller play recording" do
        begin
          (allow_any_instance_of(Freshcaller::Account).to receive(:fetch_recording).and_return("https://freshcall-attachments.s3.amazonaws.com")
          save_installed_app
          get(:play_recording, controller_params({ :recording => ({ :fc_call_id => "1111111" }) }, false))
          assert_response(200)
          assert_includes(response.body, "https://freshcall-attachments.s3.amazonaws.com"))
        ensure

        end
      end
      it "ticket call assoc with ticket" do
        begin
          (save_installed_app
          allow_any_instance_of(Freshcaller::Account).to receive(:add_resource).and_return(true)
          @ticket = @account.tickets.build(:source => TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone], :requester_id => @fc_user.id)
          @ticket.save!
          @int_res = @account.freshcaller_account.integrated_resources.build(:remote_integratable_id => 111111111, :installed_application_id => fc_app.id)
          @int_res.save!
          post(:ticket_call_assoc, controller_params({ :associate => ({ :fc_call_id => "111111111", :tkt_id => @ticket.id }) }, false))
          assert_response(204))
        ensure

        end
      end
      it "ticket call assoc without ticket" do
        begin
          (save_installed_app
          allow_any_instance_of(Freshcaller::Account).to receive(:add_resource).and_return(true)
          @ticket = @account.tickets.build(:source => TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone], :requester_id => @fc_user.id)
          @ticket.save!
          post(:ticket_call_assoc, controller_params({ :associate => ({ :fc_call_id => "111111111", :tkt_id => @ticket.id }) }, false))
          assert_response(204))
        ensure

        end
      end
      it "freshcaller error" do
        begin
          (save_installed_app
          expect_any_instance_of(Freshcaller::Account).to receive(:create_user).and_raise(Freshcaller::Error)
          post(:add_member, controller_params(:user_id => @fc_user.id))
          assert_response(403)
          assert_includes(response.body, "Unknown Error has occured"))
        ensure

          @fc_user.user_credentials.destroy_all
        end
      end
      after do
        (@fc_user and @fc_user.destroy)
        (fc_app and fc_app.destroy)
      end
    end
  end
end
