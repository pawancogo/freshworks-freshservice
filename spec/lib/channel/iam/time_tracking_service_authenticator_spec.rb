# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('api/lib/channel/privileges')
require Rails.root.join('lib/time_tracking/privileges')
require Rails.root.join('api/lib/channel/iam/time_tracking_service_authenticator')

module TimeTracking
  module Privileges
    def self.for(user)
      [{workspace_id: 1, privileges: '1'}]
    end
  end
end

module Channel
  module Iam
    RSpec.describe TimeTrackingServiceAuthenticator, type: :model do
       include JwtTestHelper
       include UsersHelper

       before_all do
         @account = create_test_account
       end

       before do
         @account.make_current
         @user = @account.users.first
         @user.make_current
         @authenticator = described_class.new('/api/_/time-tracking/', 'GET')
       end

       describe '.path_feature_mapping' do
         it 'returns the correct feature mapping' do
           expect(described_class.path_feature_mapping).to eq({
             'default' => [:timesheets]
           })
         end
       end

       describe '#build_headers' do
         before do
           allow(@authenticator).to receive(:build_iam_jwt).and_return('test_jwt_token')
         end

         context 'when http_user_agent is present in Thread.current' do
           before do
             Thread.current[:http_user_agent] = 'Mozilla/5.0 Test Agent'
           end

           after do
             Thread.current[:http_user_agent] = nil
           end

           it 'includes http_user_agent in the headers' do
             headers = @authenticator.build_headers
             expect(headers).to include('http_user_agent' => 'Mozilla/5.0 Test Agent')
           end
         end

         context 'when http_user_agent is nil in Thread.current' do
           before do
             Thread.current[:http_user_agent] = nil
           end

           it 'includes empty string for http_user_agent in the headers' do
             headers = @authenticator.build_headers
             expect(headers).to include('http_user_agent' => '')
           end
         end
       end

       describe '#payload' do
         before do
           allow(AuthHelper).to receive(:token_expiry_time).and_return(900)
           allow(Time).to receive(:now).and_return(Time.zone.at(1234567890))
           allow(Time.zone).to receive(:now).and_return(Time.zone.at(1234567890))
           allow(@authenticator).to receive(:construct_privileges).and_return([])
         end

         it 'returns the correct payload hash' do
           payload = @authenticator.send(:payload)
           expect(payload).to be_a(Hash)
           expect(payload[:iss]).to eq('fs-iam-service')
           expect(payload[:exp]).to eq(1234567890 + 900)
         end

         context 'when current_user is an agent' do
           let(:agent) { add_agent(@account, { user_roles_attributes: [role_id: @account.roles.agent_role.id], reporting_manager_id: 123, time_zone: 'America/New_York' }) }
           let(:reporting_manager) { add_agent(@account, { user_roles_attributes: [role_id: @account.roles.agent_role.id] }) }

           before do
             agent.make_current
             allow(agent).to receive(:reporting_manager_id).and_return(reporting_manager.id)
             allow(agent).to receive(:is_reporting_manager?).and_return(true)
             allow(agent).to receive(:time_zone).and_return('America/New_York')
             @authenticator = described_class.new('/api/_/time-tracking/', 'GET')
             allow(@authenticator).to receive(:construct_privileges).and_return([])
           end

           it 'includes user key with agent_additional_fields in payload' do
             payload = @authenticator.send(:payload)
             expect(payload).to have_key(:user)
             expect(payload[:user]).to be_a(Hash)
           end

           it 'includes reporting_manager_id in agent_additional_fields' do
             payload = @authenticator.send(:payload)
             expect(payload[:user][:reporting_manager_id]).to eq(reporting_manager.id)
           end

           it 'includes is_reporting_manager in agent_additional_fields' do
             payload = @authenticator.send(:payload)
             expect(payload[:user][:is_reporting_manager]).to be true
           end

           it 'includes agent_timezone in agent_additional_fields' do
             payload = @authenticator.send(:payload)
             expect(payload[:user][:agent_timezone]).to eq('America/New_York')
           end

           context 'when agent has no reporting manager' do
             before do
               allow(agent).to receive(:reporting_manager_id).and_return(nil)
             end

             it 'includes nil reporting_manager_id in agent_additional_fields' do
               payload = @authenticator.send(:payload)
               expect(payload[:user][:reporting_manager_id]).to be_nil
             end
           end

           context 'when agent is not a reporting manager' do
             before do
               allow(agent).to receive(:is_reporting_manager?).and_return(false)
             end

             it 'includes false is_reporting_manager in agent_additional_fields' do
               payload = @authenticator.send(:payload)
               expect(payload[:user][:is_reporting_manager]).to be false
             end
           end
         end

         context 'when current_user is not an agent' do
           before do
             requester = add_new_user(@account)
             requester.make_current
             @authenticator = described_class.new('/api/_/time-tracking/', 'GET')
             allow(@authenticator).to receive(:construct_privileges).and_return([])
           end

           it 'does not include user key in payload' do
             payload = @authenticator.send(:payload)
             expect(payload).not_to have_key(:user)
           end
         end
       end

       describe '#build_iam_jwt' do
         it 'encodes JWT with payload and secret' do
           allow(@authenticator).to receive(:payload).and_return({test: 'data'})
           allow(AuthHelper).to receive(:get_iam_service_secret).with('time_tracking_service').and_return('secret')
           allow(JWT).to receive(:encode).with({test: 'data'}, 'secret').and_return('jwt_token')

           result = @authenticator.send(:build_iam_jwt)
           expect(result).to eq('jwt_token')
         end
       end

       describe '#construct_privileges' do
         it 'calls TimeTracking::Privileges.for with user' do
           result = @authenticator.send(:construct_privileges, @user)
           expect(result).to eq([{workspace_id: 1, privileges: '1'}])
         end
       end
     end
  end
end
