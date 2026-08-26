# frozen_string_literal: true
require 'spec_helper'
module ServiceBot::Channel
  RSpec.describe FreshchannelController, type: :controller, v2_controller: true do
    routes { ServiceBot::Engine.routes }
    before do
      setup
      stub_private_api
      create_service_bot_slack_application
    end
    def request_params
      { version: "_", format: :json }
    end
    def create_service_bot_slack_application
      return if Integrations::Application.find_by(name: "service_bot_slack")
      Integrations::Application.create(name: "service_bot_slack", display_name: "integrations.servicebot.slack.label", description: "integrations.servicebot.slack.description", listing_order: 53, options: ({ direct_install: true, auth_url: "/integrations/service_bot/slack/oauth", edit_url: "/integrations/service_bot/slack/edit" }), application_type: "slack")
    end
    it "unknown application" do
      params = { application: "unknown-application", channel_id: 1234, installer_email_id: @account.all_agents.first.user.email }
      post(:sync, construct_params(params))
      assert_response(:unprocessable_entity)
    end
    it "sync application" do
      allow_any_instance_of(::Integrations::InstalledApplication).to receive(:native_app?).and_return(false)
      expect_any_instance_of(::Integrations::InstalledApplication).to receive(:native_app?).at_most(:once)
      params = { application: "service_bot_slack", channel_id: 1234, installer_email_id: @account.all_agents.first.user.email }
      post(:sync, construct_params(params))
      assert_response(:created)

    end
    it "sync install failed" do
      allow_any_instance_of(::IntegrationServices::Services::ServiceBot::Slack).to receive(:install).and_return(false)
      expect_any_instance_of(::IntegrationServices::Services::ServiceBot::Slack).to receive(:install).at_most(:once)
      allow_any_instance_of(::IntegrationServices::Services::ServiceBot::Slack).to receive(:errors).and_return("Install Failed")
      expect_any_instance_of(::IntegrationServices::Services::ServiceBot::Slack).to receive(:errors).at_most(:once)
      params = { application: "service_bot_slack", channel_id: 1234, installer_email_id: @account.all_agents.first.user.email }
      post(:sync, construct_params(params))
      assert_response(:unprocessable_entity)
    end
    it "sync app errors" do
      allow_any_instance_of(IntegrationServices::Services::ServiceBot::Slack).to receive(:install).and_return(false)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:errors).and_return(ActiveModel::Errors.new(Integrations::InstalledApplication.new).tap do |e|
        e.add(:error, "Installation Failed")
      end)
      params = { application: "service_bot_slack", channel_id: 1234, installer_email_id: @account.all_agents.first.user.email }
      post(:sync, construct_params(params))
      assert_response(:unprocessable_entity)


    end

  end
end
