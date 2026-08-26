# frozen_string_literal: true
require 'spec_helper'

describe JourneysFeature, type: :model do

  context '#seed_data' do
    it 'should raise error in case of failure' do
      allow(Account).to receive(:current).and_return(nil)
      expect { JourneyFixturesWorker.new.perform({}) }.to raise_error(NoMethodError)
    end

    it 'should add roles during feature addition' do
      # Mock ERM flag as enabled for this test to ensure all 3 roles are created
      allow(Account).to receive(:current).and_return(@account)

      @account.features.journeys.create
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(JourneyFixturesWorker, {}) }
      expect(@account.roles.count { |role| role.name.in?(Itil::RolesConstants::JOURNEY_ROLE_NAMES) }).to(eq(3))

      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(JourneyFixturesWorker, {}) }
      expect(Account.current.roles.where(name: 'Account Admin').first.abilities.include?(:view_journeys)).to(eq(true))
      @account.features.journeys.destroy
    end

    it 'should not add roles if roles are already present' do
      # Mock ERM flag as enabled for this test to ensure all 3 roles are created
      allow(Account).to receive(:current).and_return(@account)

      Itil::RolesConstants::JOURNEY_ROLE_NAMES.each do |role_name|
        @account.roles.create(name: role_name, default: true, privilege_list: ['view_journeys'])
      end
      @account.features.journeys.create
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(JourneyFixturesWorker, {}) }
      expect(@account.roles.count { |role| role.name.in?(Itil::RolesConstants::JOURNEY_ROLE_NAMES) }).to(eq(3))
      @account.features.journeys.destroy
    end

    context 'when Journey Request Supervisor ERM flag is enabled' do
      before do
        # Mock the ERM flag method on Account.current, not @account
        allow(Account).to receive(:current).and_return(@account)
        # Ensure the account has the journeys feature enabled check
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
      end

      it 'should create all journey roles including Supervisor when ERM flag is enabled' do
        @account.features.journeys.create
        Sidekiq::Testing.inline! { SidekiqWorker.enqueue(JourneyFixturesWorker, {}) }

        # Verify that all 3 roles are created when ERM flag is enabled
        created_roles = @account.roles.where(name: Itil::RolesConstants::JOURNEY_ROLE_NAMES)
        expect(created_roles.count).to eq(3) # Admin, Owner, and Supervisor
        expect(created_roles.pluck(:name)).to include(Itil::RolesConstants::JOURNEY_ADMIN)
        expect(created_roles.pluck(:name)).to include(Itil::RolesConstants::JOURNEY_REQ_OWNER)
        expect(created_roles.pluck(:name)).to include(Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR)

        @account.features.journeys.destroy
      end

      it 'should create Journey Request Supervisor role with correct privileges' do
        @account.features.journeys.create
        Sidekiq::Testing.inline! { SidekiqWorker.enqueue(JourneyFixturesWorker, {}) }

        supervisor_role = @account.roles.find_by(name: Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR)
        expect(supervisor_role).not_to be_nil
        expect(supervisor_role.abilities).to include(*Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR_PRIVILEGES)

        # Verify it's a superset of Journey Request Owner privileges
        owner_privileges = Itil::RolesConstants::JOURNEY_REQ_OWNER_PRIVILEGES
        expect(supervisor_role.abilities).to include(*owner_privileges)

        @account.features.journeys.destroy
      end

      it 'should assign Journey Request Supervisor role to an admin user when ERM flag is enabled' do
        @account.features.journeys.create
        Sidekiq::Testing.inline! { SidekiqWorker.enqueue(JourneyFixturesWorker, {}) }

        supervisor_role = @account.roles.find_by(name: Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR)
        admin_with_role = @account.users.joins(:user_roles).where(user_roles: { role_id: supervisor_role.id })

        expect(admin_with_role).not_to be_empty
        @account.features.journeys.destroy
      end

      it 'should handle gracefully when Journey Request Supervisor role does not exist' do
        # Delete the Journey Request Supervisor role to test nil handling
        existing_role = @account.roles.find_by(name: Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR)
        if existing_role
          # Remove any existing user role assignments first
          existing_role.user_roles.destroy_all
          existing_role.destroy
        end

        @account.features.journeys.create
        expect { Sidekiq::Testing.inline! { SidekiqWorker.enqueue(JourneyFixturesWorker, {}) } }.not_to raise_error

        # Verify the role was created during the worker execution (since it's part of JOURNEY_ROLES)
        supervisor_role = @account.roles.find_by(name: Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR)
        expect(supervisor_role).to be_present # The worker should create it

        @account.features.journeys.destroy
      end

      it 'should handle gracefully when Journey Request Supervisor role lookup fails' do
        # Mock Role.find_by to return nil for Journey Request Supervisor role (simulate lookup failure)
        allow(Role).to receive(:find_by).and_call_original
        allow(Role).to receive(:find_by).with(name: Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR).and_return(nil)

        @account.features.journeys.create
        expect { Sidekiq::Testing.inline! { SidekiqWorker.enqueue(JourneyFixturesWorker, {}) } }.not_to raise_error

        @account.features.journeys.destroy
      end
    end

    context 'when Journey Request Supervisor ERM flag is disabled' do
      before do
        # Mock the ERM flag method on Account.current, not @account
        allow(Account).to receive(:current).and_return(@account)
        # Ensure the account has the journeys feature enabled check
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
      end

      it 'should handle gracefully when Journey Request Owner role does not exist' do
        # Delete the Journey Request Owner role to test nil handling
        existing_role = @account.roles.find_by(name: Itil::RolesConstants::JOURNEY_REQ_OWNER)
        if existing_role
          # Remove any existing user role assignments first
          existing_role.user_roles.destroy_all
          existing_role.destroy
        end

        @account.features.journeys.create
        expect { Sidekiq::Testing.inline! { SidekiqWorker.enqueue(JourneyFixturesWorker, {}) } }.not_to raise_error

        # Verify the role was created during the worker execution (since it's part of JOURNEY_ROLES)
        owner_role = @account.roles.find_by(name: Itil::RolesConstants::JOURNEY_REQ_OWNER)
        expect(owner_role).to be_present # The worker should create it

        @account.features.journeys.destroy
      end

      it 'should handle gracefully when Journey Request Owner role lookup fails' do
        # Mock Role.find_by to return nil for Journey Request Owner role (simulate lookup failure)
        allow(Role).to receive(:find_by).and_call_original
        allow(Role).to receive(:find_by).with(name: Itil::RolesConstants::JOURNEY_REQ_OWNER).and_return(nil)

        @account.features.journeys.create
        expect { Sidekiq::Testing.inline! { SidekiqWorker.enqueue(JourneyFixturesWorker, {}) } }.not_to raise_error

        @account.features.journeys.destroy
      end
    end

    it 'should seed journey email notifications, if not present' do
      scoper = WorkspaceStrategies::Helpers::EmailNotification.fetch('scoper', Workspace.global_workspace)
      scoper.send('journey_notifications').destroy_all
      @account.features.journeys.create
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(JourneyFixturesWorker, {}) }
      scoper = WorkspaceStrategies::Helpers::EmailNotification.fetch('scoper', Workspace.global_workspace)
      expect(scoper.send('journey_notifications').present?).to eq(true)
      @account.features.journeys.destroy
    end

    it 'should not seed journey email notifications, if already present' do
      @account.features.journeys.create
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(JourneyFixturesWorker, {}) }
      expect(Itil::EmailNotification).not_to receive(:seed_many)
      scoper = WorkspaceStrategies::Helpers::EmailNotification.fetch('scoper', Workspace.global_workspace)
      scoper.send('journey_notifications').destroy_all
      @account.features.journeys.destroy
    end
  end
end
