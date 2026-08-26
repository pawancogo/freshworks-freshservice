# frozen_string_literal: true

RSpec.describe Freshchat::Integration do
  let(:valid_params) do
    {
      action: "create",
      freshchat_account: {
        app_id: "your_app_id",
        token: "your_token",
        is_signup: true
      }
    }
  end

  let(:invalid_params) do
    {
      action: "create",
      freshchat_account: {
        app_id: "invalid_app_id",
        token: "invalid_token",
        is_signup: true
      }
    }
  end

  let(:freshchat_update_params) do
    {
      action: "update",
      freshchat_account: {
        app_id: "invalid_app_id",
        token: "invalid_token",
        is_signup: true,
        portal_widget_enabled: true,
        portal_check: true,
        selected_portals: []
      }
    }
  end

  describe "#create" do
    context "when app_id is valid" do
      it "integrate the freshchat account with domain" do
        freshchat_account = ActionController::Parameters.new(valid_params)
        Account.first.make_current
        allow_any_instance_of(Freshchat::AppIdValidator).to receive(:call).and_return(true)
        integration = Freshchat::Integration.new(params: freshchat_account)
        expect(integration.create).to be true
      end
    end

    context "when app_id is invalid" do
      it "should not integrate the freshchat account with domain" do
        Account.first.make_current
        allow_any_instance_of(Freshchat::AppIdValidator).to receive(:call).and_return(false)
        integration = Freshchat::Integration.new(params: invalid_params)
        expect(integration.create).to be false
        expect(integration.errors).to eq('Invalid app id or widget token')
      end
    end
  end

  describe "#update" do
    context "when data saved succesfully in database" do
      it "updates the installed application" do
        Account.first.make_current
        freshchat_account = ActionController::Parameters.new(freshchat_update_params)
        allow_any_instance_of(Integrations::Application).to receive(:save).and_return(true)
        integration = Freshchat::Integration.new(params: freshchat_account)
        expect(integration.update).to be true
      end
    end

    context "when data not saved succesfully in database" do
      it "throws linking account error" do
        Account.first.make_current
        allow_any_instance_of(Freshchat::Integration).to receive(:app_id_valid?).and_return(true)
        allow_any_instance_of(Freshchat::Integration).to receive(:installed_application).and_return(double('installed_application', save: false, errors: double('errors', full_messages: ['Error 1', 'Error 2'])))
        integration = Freshchat::Integration.new(params: freshchat_update_params)
        expect(integration.update).to be false
        expect(integration.errors).to eq('Problem in linking the account')
      end
    end
  end
end
