# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itil::AnalyticReports::UserUpdate do
  include RolesHelper
  include Itil::AnalyticReports::AuthHelper
  let(:worker) { described_class.new }

  describe '#perform' do
    context 'when user update is triggered' do
      it 'JWT token should not raise error' do
        new_role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_problems, :analytics_view_changes])
        @new_user = add_test_agent(@account, role: new_role.id)
        args = { updated_user: @new_user.id, user_id: User.first.id, user_email: User.first.email }
        expect { worker.perform(args) }.not_to raise_error(StandardError)
      end

      it 'should not raise error when user has no roles' do
        args = { updated_user: User.second.id, user_id: User.first.id, user_email: User.first.email }
        expect { worker.perform(args) }.not_to raise_error(StandardError)
      end

      it 'JWT token should have tenantId information' do
        new_role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_problems, :analytics_view_changes])
        @new_user = add_test_agent(@account, role: new_role.id)
        args = { updated_user: @new_user.id, user_id: User.first.id, user_email: User.first.email }
        worker.perform(args)
        token_payload = JWT.decode(worker.send(:get_user_update_token), WorkspaceStrategies::Helpers::Analytics.fetch('client_secret')).first
        expect(token_payload['tenantId']).to eql(@account.id)
        expect(token_payload['userId']).to eql(User.first.id)
        expect(token_payload['email']).to eql(User.first.email)
      end

      it 'JWT token should have tenantId information without current-user context in args' do
        new_role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_problems, :analytics_view_changes])
        @new_user = add_test_agent(@account, role: new_role.id)
        args = { updated_user: @new_user.id }
        worker.perform(args)
        token_payload = JWT.decode(worker.send(:get_user_update_token), WorkspaceStrategies::Helpers::Analytics.fetch('client_secret')).first
        system_user = @account.system_user_from_cache
        expect(token_payload['tenantId']).to eql(@account.id)
        expect(token_payload['userId']).to eql(system_user.id)
        expect(token_payload['email']).to eql(system_user.email)
      end

      it 'JWT token should have proper request body information' do
        new_role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_problems, :analytics_view_changes])
        @new_user = add_test_agent(@account, role: new_role.id)
        args = { updated_user: @new_user.id, user_id: User.first.id, user_email: User.first.email }
        worker.perform(args)
        body = {
          email: @new_user.email,
          tenantId: @new_user.account_id,
          timezone: ActiveSupport::TimeZone::MAPPING[@new_user.time_zone],
          language: @new_user.language,
          firstName: @new_user.first_name,
          lastName: @new_user.last_name,
          parentUserId: @new_user.id,
          timeFormat: @new_user.time_format[0..1].to_i,
          roleConfig: construct_roles_payload(@new_user)
        }
        expect(worker.send(:body)).to eq(body)
      end

      describe 'when user role does not have report privilege' do
        before do
          allow_any_instance_of(User).to receive_message_chain(:roles).and_return([])
        end
        it 'should call the update API without raising any error' do
          new_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets])
          @new_user = add_test_agent(@account, role: new_role.id)
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
          args = { updated_user: @new_user.id, user_id: User.first.id, user_email: User.first.email }
          stub_request(:post, Itil::AnalyticReports::AuthHelper::USER_UPDATE_URL).to_return(status: 200)
          worker.perform(args)
          expect { worker.perform(args) }.not_to raise_error
        end
      end

      it 'JWT token should capture the exception' do
        new_role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_problems, :analytics_view_changes])
        @new_user = add_test_agent(@account, role: new_role.id)
        args = { updated_user: @new_user.id, user_id: User.first.id, user_email: User.first.email }
        stub_request(:post, Itil::AnalyticReports::AuthHelper::USER_UPDATE_URL).to_return(status: 500)
        expect { worker.perform(args) }.to raise_error(StandardError)
      end
    end

    context 'hasAdminAccess flag in roles_payload' do
      it 'includes hasAdminAccess as true when user has manage_account privilege' do
        admin_role = create_role(name: 'Admin Role', privilege_list: Helpdesk::Roles::ESM_ADMIN_PRIVILEGES)
        admin_user = add_test_agent(@account, role: admin_role.id, workspace_info: [
          { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: admin_role.id }] }
        ])
        worker.instance_variable_set(:@user, admin_user)

        payload = worker.send(:roles_payload)

        expect(payload[:hasAdminAccess]).to be true
      end

      it 'includes hasAdminAccess as false when user does not have manage_account privilege' do
        regular_role = create_role(name: 'Regular Role', privilege_list: %w[analytics_view_tickets])
        regular_user = add_test_agent(@account, role: regular_role.id)
        worker.instance_variable_set(:@user, regular_user)

        payload = worker.send(:roles_payload)

        expect(payload[:hasAdminAccess]).to be false
      end
    end
  end
end
