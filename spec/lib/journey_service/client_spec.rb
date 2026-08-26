# frozen_string_literal: true

require 'spec_helper'

# rubocop:disable all
RSpec.describe JourneyService::Client do
  include JourneyHelper

  let(:client) { described_class.new }
  let(:uuid) { "test-uuid" }
  let(:auth_token) { "test-token" }
  let(:client_id) { "test-client-id" }
  let(:user_locale) { "en" }
  let(:current_user) { double("User", make_current: true) }
  let(:account) { double("Account", all_users: double("ActiveRecord::Relation"), full_domain: "test-domain.com") }
  
  before do
    allow(RequestStore).to receive(:store).and_return({ message_uuid: uuid })
    allow(User).to receive(:current).and_return(current_user)
    allow(Account).to receive(:current).and_return(account)
    allow(Channel::Iam::JourneyServiceAuthenticator).to receive_message_chain(:new, :send)
      .with('').with(:build_channel_headers).and_return(auth_token)
    allow(ER_JOURNEY_CONFIG).to receive(:[]).with(:client_id).and_return(client_id)
    allow(Helpdesk::Utils::LocaleMethods).to receive(:set_locale).and_return(user_locale)
  end

  describe "#initialize" do
    context "when message_uuid exists" do
      it "sets uuid from message_uuid" do
        expect(client.uuid).to eq(uuid)
      end
    end

    context "when message_uuid doesn't exist" do
      before do
        allow(RequestStore).to receive(:store).and_return({})
        allow(UUIDTools::UUID).to receive_message_chain(:timestamp_create, :hexdigest).and_return(uuid)
      end

      it "generates new uuid" do
        expect(client.uuid).to eq(uuid)
      end
    end

    context "when User.current is blank" do
      before do
        allow(User).to receive(:current).and_return(nil)
      end

      it "sets current user" do
        expect(account.all_users).to receive(:where)
          .with(deleted: false, blocked: false)
          .and_return([current_user])
        client
      end

      it "handles observer_doer_id" do
        Thread.current[:observer_doer_id] = 123
        expect(account.all_users).to receive(:where)
          .with(deleted: false, blocked: false)
          .and_return(double("Users", find_by: current_user))
        client
        Thread.current[:observer_doer_id] = nil
      end
    end
  end

  describe "request methods" do
    let(:request_double) { instance_double(JourneyService::Request) }
    let(:response_double) { double("Response", data: {}) }
    let(:default_headers) { auth_token }

    before do
      allow(request_double).to receive(:response).and_return(response_double)
    end

    describe "#journeys" do
      it "makes correct request" do
        expect(JourneyService::Request).to receive(:new)
          .with(JourneyService::Constants::JOURNEY_META_PATH, :get, uuid, auth_token, {}, {})
          .and_return(request_double)
        client.journeys
      end
    end

    describe "#activities" do
      let(:journey_id) { "123" }
      let(:params) { { "journey_id" => journey_id, "page" => 1 } }

      it "makes correct request" do
        expect(JourneyService::Request).to receive(:new)
          .with(
            JourneyService::Constants::ACTIVITY_META_PATH % { journey_id: journey_id },
            :get, uuid, auth_token, { "page" => 1 }, {}
          )
          .and_return(request_double)
        client.activities(params)
      end
    end

    describe "#placeholders" do
      let(:journey_id) { "123" }
      let(:params) { { "journey_id" => journey_id, "page" => 1 } }

      it "makes correct request" do
        expect(JourneyService::Request).to receive(:new)
          .with(
            JourneyService::Constants::PLACEHOLDER_META_PATH % { journey_id: journey_id },
            :get, uuid, auth_token, { "page" => 1 }, {}
          )
          .and_return(request_double)
        client.placeholders(params)
      end
    end

    describe "#associated_journey" do
      let(:ticket_id) { "123" }
      let(:params) { { "source" => ticket_id } }

      it "makes correct request" do
        expect(JourneyService::Request).to receive(:new)
          .with(
            JourneyService::Constants::ASSOCIATED_JOURNEY_PATH,
            :get, uuid, auth_token, params, {}
          )
          .and_return(request_double)
        client.associated_journey(params)
      end
    end
  end

  describe "private methods" do
    describe "#user_locale" do
      it "gets locale from LocaleMethods" do
        expect(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)
        client.send(:user_locale)
      end
    end

    describe "#request_headers" do
      it "returns correct headers" do
        # The method returns the value from build_channel_headers, which is stubbed as auth_token
        expect(client.send(:request_headers)).to eq(auth_token)
      end
    end

    describe "path methods" do
      it "#journey_path returns correct path" do
        expect(client.send(:journey_path)).to eq(JourneyService::Constants::JOURNEY_META_PATH)
      end

      it "#activity_path returns formatted path" do
        expect(client.send(:activity_path, "123")).to eq(
          JourneyService::Constants::ACTIVITY_META_PATH % { journey_id: "123" }
        )
      end

      it "#placeholder_path returns formatted path" do
        expect(client.send(:placeholder_path, "123")).to eq(
          JourneyService::Constants::PLACEHOLDER_META_PATH % { journey_id: "123" }
        )
      end

      it "#associated_journey_path returns formatted path" do
        expect(client.send(:associated_journey_path)).to eq(
          JourneyService::Constants::ASSOCIATED_JOURNEY_PATH
        )
      end
    end
  end
end
# rubocop:enable all
