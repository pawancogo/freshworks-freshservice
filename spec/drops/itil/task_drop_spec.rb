# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Itil::TaskDrop do
  before_all do
    @account = create_test_account
    @user = @account.agents.first.user
  end

  before(:each) do
    @account.make_current
    @user.make_current

    @guest_user = User.find_by(email: 'guest_user_test@example.com', account_id: @account.id)
    unless @guest_user
      @guest_user = User.create!(
        name: 'Guest User Test',
        email: 'guest_user_test@example.com',
        account_id: @account.id,
        user_role: User::USER_TYPE_CODE[:guest_user]
      )
      UserRole.create!(user_id: @guest_user.id, role_id: User::USER_TYPE_CODE[:guest_user])
    end
    @guest_user.reload

    # Stub the push_to_central_v2 callback to avoid UnimplementedCacheKey errors in tests
    allow_any_instance_of(Itil::ItTask).to receive(:push_to_central_v2).and_return(true)
  end

  let(:source) { Itil::ItTask.new(status: 3, taskable_type: 'Itil::Problem') }
  let(:task_drop_record) { described_class.new(source) }

  describe '#journey_status' do
    it 'returns nil when the task is not a journey task' do
      expect(task_drop_record.journey_status).to eq(nil)
    end

    it 'returns status when the task is a journey task' do
      source.taskable_type = 'Journey'
      expect(task_drop_record.journey_status).to eq('Completed')
    end
  end

  describe '#status' do
    it 'matches journey_status for journey tasks (delegates portal label)' do
      source.taskable_type = 'Journey'
      source.status = 3

      expect(task_drop_record.status).to eq(task_drop_record.journey_status)
      expect(task_drop_record.status).to eq('Completed')
    end

    it 'returns journey_status when task_form is missing (journey tasks ignore task_form)' do
      source.taskable_type = 'Journey'
      allow(source).to receive(:task_form).and_return(nil)

      expect(task_drop_record.status).to eq(task_drop_record.journey_status)
    end

    it 'returns journey_status when task_form has no service_form_id (journey tasks ignore task_form)' do
      source.taskable_type = 'Journey'
      task_form = instance_double(TaskForm, service_form_id: nil, active_fields: [])
      allow(source).to receive(:task_form).and_return(task_form)

      expect(task_drop_record.status).to eq(task_drop_record.journey_status)
    end

    it 'delegates to Task::Status for non-journey tasks' do
      expected = Task::Status.fetch_status_name_by_key('problem', source.status)
      expect(task_drop_record.status).to eq(expected)
    end
  end

  describe '#journey' do
    it 'returns nil when task is not a journey task' do
      expect(task_drop_record.journey).to(eq(nil))
    end

    it 'returns journey object when task is journey task' do
      journey_object = Journey.new(id: 1, title: 'JR title', account_id: @account.id)
      expect(::Journeys::ApiHelper).not_to receive(:fetch_journey_requests)
      source.taskable_type = 'Journey'
      source.taskable_id = 1
      source.user_id = @user.id
      source.taskable = journey_object
      expect(task_drop_record.journey).to eq(journey_object)
    end
  end

  describe '#journey_task_url (via #url)' do
    let(:journey_task) do
      FactoryBot.create(:itil_task,
        taskable_type: 'Journey',
        taskable_id: 77,
        taskable_display_id: 74,
        display_id: 100,
        owner: @user,
        account: @account
      )
    end
    let(:journey_task_drop) { described_class.new(journey_task) }

    context 'when feature flag is enabled' do

      context 'without activity_id in additional_data' do
        it 'returns standard journey URL for normal user' do
          url = journey_task_drop.url
          expect(url).to include('/support/journeys/requests/74/tasks/100')
          expect(url).not_to include('activities')
        end

        it 'returns standard journey URL for guest user' do
          guest_task = FactoryBot.create(:itil_task,
            taskable_type: 'Journey',
            taskable_id: 77,
            taskable_display_id: 74,
            display_id: 102,
            owner: @guest_user,
            account: @account
          )
          guest_task_drop = described_class.new(guest_task)
          url = guest_task_drop.url

          expect(url).to include('/support/guests/journeys/requests/74/tasks/102')
          expect(url).to include('token=')
          expect(url).not_to include('activities')
        end
      end

      context 'with activity_id in additional_data' do
        before do
          allow(journey_task).to receive(:additional_data).and_return({ 'activity_display_id' => 717 })
        end

        it 'returns journey URL with activity route for normal user' do
          url = journey_task_drop.url

          expect(url).to include('/support/journeys/requests/74/activities/717/tasks/100')
          expect(url).to include('source=action_items')
          expect(url).not_to include('token=')
        end

        it 'returns journey URL with activity route for guest user' do
          guest_task = FactoryBot.create(:itil_task,
            taskable_type: 'Journey',
            taskable_id: 77,
            taskable_display_id: 74,
            display_id: 103,
            owner: @guest_user,
            account: @account
          )
          allow(guest_task).to receive(:additional_data).and_return({ 'activity_display_id' => 717 })
          guest_task_drop = described_class.new(guest_task)
          url = guest_task_drop.url

          expect(url).to include('/support/guests/journeys/requests/74/activities/717/tasks/103')
          expect(url).to include('source=action_items')
          expect(url).to include('token=')
        end
      end

      context 'with additional_data but no activity_display_id' do
        before do
          allow(journey_task).to receive(:additional_data).and_return({ 'other_key' => 'value' })
        end

        it 'returns standard journey URL when activity_display_id is missing' do
          url = journey_task_drop.url

          expect(url).to include('/support/journeys/requests/74/tasks/100')
          expect(url).not_to include('activities')
        end
      end
    end
  end

  describe 'private methods' do
    let(:journey_task) do
      FactoryBot.create(:itil_task,
        taskable_type: 'Journey',
        taskable_id: 77,
        taskable_display_id: 74,
        display_id: 100,
        owner: @user,
        account: @account
      )
    end
    let(:journey_task_drop) { described_class.new(journey_task) }

    describe '#resolve_journey_portal_host' do
      it 'returns account host when esm_multiple_portals_itsm is disabled' do
        workspace = instance_double('Workspace')
        journey_obj = instance_double('Journey', requester: @user, workspace: workspace)

        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
        expect(Email::PortalResolver).not_to receive(:resolve)

        expect(journey_task_drop.send(:resolve_journey_portal_host, journey_obj)).to eq(@account.host)
      end

      it 'returns account host when Account.current is nil (safe navigation on flag)' do
        task = journey_task # persist task while Account.current is set (factory callbacks need it)
        workspace = instance_double('Workspace')
        journey_obj = instance_double('Journey', requester: @user, workspace: workspace)
        drop = described_class.new(task)

        allow(Account).to receive(:current).and_return(nil)
        expect(Email::PortalResolver).not_to receive(:resolve)

        expect(drop.send(:resolve_journey_portal_host, journey_obj)).to eq(@account.host)
      end

      it 'returns host from PortalResolver when esm_multiple_portals_itsm is enabled' do
        workspace = instance_double('Workspace')
        journey_obj = instance_double('Journey', requester: @user, workspace: workspace)
        resolved_portal = instance_double('Portal', host: 'journey-support.example.test')

        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        expect(Email::PortalResolver).to receive(:resolve).with(
          resolution_type: :task_fulfiller,
          recipient: journey_task.owner,
          workspace: journey_obj.workspace,
          requester: journey_obj.requester
        ).and_return(resolved_portal)

        expect(journey_task_drop.send(:resolve_journey_portal_host, journey_obj)).to eq('journey-support.example.test')
      end

      it 'passes nil initiator and workspace when journey omits requester and workspace' do
        journey_obj = instance_double('Journey', requester: nil, workspace: nil)
        resolved_portal = instance_double('Portal', host: 'minimal-journey.example.test')

        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        expect(Email::PortalResolver).to receive(:resolve).with(
          resolution_type: :task_fulfiller,
          recipient: journey_task.owner,
          workspace: nil,
          requester: nil
        ).and_return(resolved_portal)

        expect(journey_task_drop.send(:resolve_journey_portal_host, journey_obj)).to eq('minimal-journey.example.test')
      end

      it 'passes workspace but nil requester when journey omits requester only' do
        workspace = instance_double('Workspace')
        journey_obj = instance_double('Journey', requester: nil, workspace: workspace)
        resolved_portal = instance_double('Portal', host: 'workspace-only.example.test')

        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        expect(Email::PortalResolver).to receive(:resolve).with(
          resolution_type: :task_fulfiller,
          recipient: journey_task.owner,
          workspace: workspace,
          requester: nil
        ).and_return(resolved_portal)

        expect(journey_task_drop.send(:resolve_journey_portal_host, journey_obj)).to eq('workspace-only.example.test')
      end

      it 'passes requester but nil workspace when journey omits workspace only' do
        journey_obj = instance_double('Journey', requester: @user, workspace: nil)
        resolved_portal = instance_double('Portal', host: 'requester-only.example.test')

        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        expect(Email::PortalResolver).to receive(:resolve).with(
          resolution_type: :task_fulfiller,
          recipient: journey_task.owner,
          workspace: nil,
          requester: @user
        ).and_return(resolved_portal)

        expect(journey_task_drop.send(:resolve_journey_portal_host, journey_obj)).to eq('requester-only.example.test')
      end

      it 'uses task_fulfiller when owner is nil and feature flag is on' do
        nil_owner_task = FactoryBot.create(:itil_task,
          taskable_type: 'Journey',
          taskable_id: 77,
          taskable_display_id: 74,
          display_id: 110,
          owner: nil,
          account: @account
        )
        nil_owner_drop = described_class.new(nil_owner_task)
        workspace = instance_double('Workspace')
        journey_obj = instance_double('Journey', requester: @user, workspace: workspace)
        resolved_portal = instance_double('Portal', host: 'nil-owner.example.test')

        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        expect(Email::PortalResolver).to receive(:resolve).with(
          resolution_type: :task_fulfiller,
          recipient: nil,
          workspace: workspace,
          requester: @user
        ).and_return(resolved_portal)

        expect(nil_owner_drop.send(:resolve_journey_portal_host, journey_obj)).to eq('nil-owner.example.test')
      end

      it 'returns nil when PortalResolver returns nil' do
        workspace = instance_double('Workspace')
        journey_obj = instance_double('Journey', requester: @user, workspace: workspace)

        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(Email::PortalResolver).to receive(:resolve).and_return(nil)

        expect(journey_task_drop.send(:resolve_journey_portal_host, journey_obj)).to be_nil
      end

      it 'returns nil when portal has no host' do
        workspace = instance_double('Workspace')
        journey_obj = instance_double('Journey', requester: @user, workspace: workspace)
        portal_without_host = instance_double('Portal', host: nil)

        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(Email::PortalResolver).to receive(:resolve).and_return(portal_without_host)

        expect(journey_task_drop.send(:resolve_journey_portal_host, journey_obj)).to be_nil
      end

      it 'uses :requester resolution_type for guest owner when esm_multiple_portals_itsm is enabled' do
        guest_task = FactoryBot.create(:itil_task,
          taskable_type: 'Journey',
          taskable_id: 77,
          taskable_display_id: 74,
          display_id: 109,
          owner: @guest_user,
          account: @account
        )
        guest_task_drop = described_class.new(guest_task)

        resolved_portal = instance_double('Portal', host: 'guest-support.example.test')
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        expect(Email::PortalResolver).to receive(:resolve).with(
          resolution_type: :requester,
          recipient: @guest_user,
          workspace: nil,
          requester: nil
        ).and_return(resolved_portal)

        expect(guest_task_drop.send(:resolve_journey_portal_host, nil)).to eq('guest-support.example.test')
      end
    end

    describe '#build_base_payload' do
      it 'builds base payload without token for regular user' do
        payload = journey_task_drop.send(:build_base_payload)

        expect(payload[:id]).to eq(100)
        expect(payload[:journey_id]).to eq(74)
        expect(payload[:type]).to be_present
        expect(payload[:host]).to eq(@account.host)
        expect(payload[:protocol]).to eq(@account.url_protocol)
        expect(payload[:token]).to be_nil
      end

      it 'uses resolved portal host in payload when esm_multiple_portals_itsm is enabled' do
        workspace = instance_double('Workspace')
        journey_obj = instance_double('Journey', requester: @user, workspace: workspace)
        resolved_portal = instance_double('Portal', host: 'journey-support.example.test')

        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(journey_task).to receive(:taskable).and_return(journey_obj)
        allow(Email::PortalResolver).to receive(:resolve).and_return(resolved_portal)

        payload = journey_task_drop.send(:build_base_payload)
        expect(payload[:host]).to eq('journey-support.example.test')
        expect(payload[:token]).to be_nil
      end

      it 'includes token for guest user' do
        guest_task = FactoryBot.create(:itil_task,
          taskable_type: 'Journey',
          taskable_id: 77,
          taskable_display_id: 74,
          display_id: 104,
          owner: @guest_user,
          account: @account
        )
        guest_task_drop = described_class.new(guest_task)
        payload = guest_task_drop.send(:build_base_payload)

        expect(payload[:token]).to be_present
        expect(payload[:token]).to be_a(String)
      end

      it 'handles nil owner gracefully' do
        nil_owner_task = FactoryBot.create(:itil_task,
          taskable_type: 'Journey',
          taskable_id: 77,
          taskable_display_id: 74,
          display_id: 105,
          owner: nil,
          account: @account
        )
        nil_owner_task_drop = described_class.new(nil_owner_task)
        payload = nil_owner_task_drop.send(:build_base_payload)

        expect(payload[:token]).to be_nil
      end
    end

    describe '#guest_user?' do
      it 'returns false for regular user' do
        expect(journey_task_drop.send(:guest_user?)).to be false
      end

      it 'returns true for guest user' do
        guest_task = FactoryBot.create(:itil_task,
          taskable_type: 'Journey',
          taskable_id: 77,
          taskable_display_id: 74,
          display_id: 106,
          owner: @guest_user,
          account: @account
        )
        guest_task_drop = described_class.new(guest_task)
        expect(guest_task_drop.send(:guest_user?)).to be true
      end

      it 'returns nil when owner is nil' do
        nil_owner_task = FactoryBot.create(:itil_task,
          taskable_type: 'Journey',
          taskable_id: 77,
          taskable_display_id: 74,
          display_id: 107,
          owner: nil,
          account: @account
        )
        nil_owner_task_drop = described_class.new(nil_owner_task)
        expect(nil_owner_task_drop.send(:guest_user?)).to be_nil
      end
    end

    describe '#fetch_activity_id_from_meta' do
      it 'returns nil when additional_data is blank' do
        allow(journey_task).to receive(:additional_data).and_return(nil)
        result = journey_task_drop.send(:fetch_activity_id_from_meta)
        expect(result).to be_nil
      end

      it 'returns activity_display_id when present' do
        allow(journey_task).to receive(:additional_data).and_return({ 'activity_display_id' => 999 })
        result = journey_task_drop.send(:fetch_activity_id_from_meta)
        expect(result).to eq(999)
      end

      it 'returns nil when activity_display_id is not present' do
        allow(journey_task).to receive(:additional_data).and_return({ 'other_key' => 'value' })
        result = journey_task_drop.send(:fetch_activity_id_from_meta)
        expect(result).to be_nil
      end
    end

    describe '#generate_guest_token' do
      it 'generates JWT token with account_id and user_id' do
        guest_task = FactoryBot.create(:itil_task,
          taskable_type: 'Journey',
          taskable_id: 77,
          taskable_display_id: 74,
          display_id: 108,
          owner: @guest_user,
          account: @account
        )
        guest_task_drop = described_class.new(guest_task)
        token = guest_task_drop.send(:generate_guest_token)

        expect(token).to be_a(String)
        expect(token.split('.').length).to eq(3)
      end
    end
  end
end
