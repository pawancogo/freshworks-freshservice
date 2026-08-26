# frozen_string_literal: true

require 'spec_helper'

RSpec.describe JourneyRequestActivity, type: :model do
  before_all do
    @account = create_test_account
  end

  before do
    @account.make_current
  end

  let(:journey_request_id) { 100 }
  let(:requester_double) { double('User', name: 'Requester Name') }
  let(:journey_double) do
    double('Journey', workspace_id: Workspace.primary_workspace&.display_id || 1, requester: requester_double)
  end

  describe '#name' do
    it 'returns title' do
      activity = described_class.new(title: 'My Activity')
      expect(activity.name).to eq('My Activity')
    end
  end

  describe '#human_display_id' do
    it 'returns human_display_id when present' do
      activity = described_class.new(display_id: 1, human_display_id: 'J-1001')
      expect(activity.human_display_id).to eq('J-1001')
    end

    it 'returns nil for human_display_id when attribute is nil (no fallback to display_id)' do
      activity = described_class.new(display_id: 999, human_display_id: nil)
      expect(activity.human_display_id).to be_nil
    end
  end

  describe '#subject' do
    it 'returns title as string' do
      activity = described_class.new(title: 'Approval Task')
      expect(activity.subject).to eq('Approval Task')
    end
  end

  describe '#requester_name' do
    it 'returns journey.requester.name' do
      activity = described_class.new(journey_request_id: journey_request_id)
      allow(Journey).to receive(:build_by_display_id).with(journey_request_id).and_return([journey_double])
      expect(activity.requester_name).to eq('Requester Name')
    end

    it 'returns nil when journey is nil' do
      activity = described_class.new(journey_request_id: journey_request_id)
      allow(Journey).to receive(:build_by_display_id).with(journey_request_id).and_return([])
      expect(activity.requester_name).to be_nil
    end

    it 'returns nil when journey is present but requester is nil' do
      activity = described_class.new(journey_request_id: journey_request_id)
      journey_without_requester = double('Journey', workspace_id: 1, requester: nil)
      allow(Journey).to receive(:build_by_display_id).with(journey_request_id).and_return([journey_without_requester])
      expect(activity.requester_name).to be_nil
    end
  end

  describe '#requester' do
    it 'returns journey.requester' do
      activity = described_class.new(journey_request_id: journey_request_id)
      allow(Journey).to receive(:build_by_display_id).with(journey_request_id).and_return([journey_double])
      expect(activity.requester).to eq(requester_double)
    end

    it 'returns nil when journey is nil' do
      activity = described_class.new(journey_request_id: journey_request_id)
      allow(Journey).to receive(:build_by_display_id).with(journey_request_id).and_return([])
      expect(activity.requester).to be_nil
    end
  end

  describe '#description' do
    it 'returns title as string' do
      activity = described_class.new(title: 'Activity Desc')
      expect(activity.description).to eq('Activity Desc')
    end
  end

  describe '#description_html' do
    it 'returns HTML-escaped description' do
      activity = described_class.new(title: '<script>')
      expect(activity.description_html).to eq('&lt;script&gt;')
    end
  end

  describe '#all_attachments' do
    it 'returns empty array' do
      activity = described_class.new
      expect(activity.all_attachments).to eq([])
    end
  end

  describe '#attachments' do
    it 'returns empty array' do
      activity = described_class.new
      expect(activity.attachments).to eq([])
    end
  end

  describe '#cloud_files' do
    it 'returns empty array' do
      activity = described_class.new
      expect(activity.cloud_files).to eq([])
    end
  end

  describe '.build' do
    it 'calls JourneyService journey_request_activity_objects_response' do
      service = instance_double(Journeys::JourneyService, journey_request_activity_objects_response: [])
      allow(Journeys::JourneyService).to receive(:new).and_return(service)
      expect(service).to receive(:journey_request_activity_objects_response).with([1, 2], latest: false).and_return([])
      described_class.build([1, 2])
    end
  end

  describe '.build_journey_request_activity' do
    it 'delegates to build' do
      allow(described_class).to receive(:build).with([5]).and_return([])
      described_class.build_journey_request_activity([5])
      expect(described_class).to have_received(:build).with([5])
    end
  end

  describe '#approval_status=' do
    it 'sets value in data and write_attribute' do
      activity = described_class.new
      activity.approval_status = 1
      expect(activity.data).to eq({ 'source' => { 'approval_chain' => { 'status' => 1 } } })
      expect(activity.read_attribute(:approval_status)).to eq(1)
    end
  end

  describe '#approval_status' do
    it 'returns value from data when present' do
      activity = described_class.new(data: { 'source' => { 'approval_chain' => { 'status' => 2 } } })
      expect(activity.approval_status).to eq(2)
    end

    it 'returns read_attribute when data has no chain status' do
      activity = described_class.new
      activity.write_attribute(:approval_status, 0)
      expect(activity.approval_status).to eq(0)
    end
  end

  describe '#notifiable?' do
    it 'returns true when approval_status is REQUESTED_STATUS' do
      activity = described_class.new(data: { 'source' => { 'approval_chain' => { 'status' => JourneyRequestActivity::REQUESTED_STATUS } } })
      expect(activity.notifiable?).to be true
    end

    it 'returns false when approval_status is not REQUESTED_STATUS' do
      activity = described_class.new(data: { 'source' => { 'approval_chain' => { 'status' => 1 } } })
      expect(activity.notifiable?).to be false
    end
  end

  describe '#workspace_id' do
    it 'returns own workspace_id when it is set' do
      activity = described_class.new(workspace_id: 42, journey_request_id: journey_request_id)
      allow(Journey).to receive(:build_by_display_id).with(journey_request_id).and_return([journey_double])
      expect(activity.workspace_id).to eq(42)
    end

    it 'returns nil when own workspace_id is nil and journey is nil' do
      activity = described_class.new(workspace_id: nil, journey_request_id: journey_request_id)
      allow(Journey).to receive(:build_by_display_id).with(journey_request_id).and_return([])
      expect(activity.workspace_id).to be_nil
    end

    it 'returns nil when own workspace_id is nil and journey has nil workspace_id' do
      activity = described_class.new(workspace_id: nil, journey_request_id: journey_request_id)
      journey_nil_workspace = double('Journey', workspace_id: nil, requester: nil)
      allow(Journey).to receive(:build_by_display_id).with(journey_request_id).and_return([journey_nil_workspace])
      expect(activity.workspace_id).to be_nil
    end

    it 'returns journey.workspace_id when own workspace_id is nil and journey has workspace_id set' do
      activity = described_class.new(workspace_id: nil, journey_request_id: journey_request_id)
      journey_with_workspace = double('Journey', workspace_id: 5, requester: nil)
      allow(Journey).to receive(:build_by_display_id).with(journey_request_id).and_return([journey_with_workspace])
      expect(activity.workspace_id).to eq(5)
    end
  end

  describe '#workspace' do
    it 'returns Workspace.current_workspace with workspace_id from journey' do
      activity = described_class.new(journey_request_id: journey_request_id)
      allow(Journey).to receive(:build_by_display_id).with(journey_request_id).and_return([journey_double])
      ws = double('Workspace')
      allow(Workspace).to receive(:current_workspace).with(journey_double.workspace_id).and_return(ws)
      expect(activity.workspace).to eq(ws)
    end
  end

  describe '#notification_workspace' do
    it 'returns Account.current.global_workspace_from_cache' do
      activity = described_class.new
      global_ws = double('Workspace')
      allow(Account.current).to receive(:global_workspace_from_cache).and_return(global_ws)
      expect(activity.notification_workspace).to eq(global_ws)
    end
  end

  describe '#portal_host' do
    it 'returns Account.current.host' do
      activity = described_class.new
      allow(Account.current).to receive(:host).and_return('support.example.com')
      expect(activity.portal_host).to eq('support.example.com')
    end
  end

  describe '#reply_email_config' do
    it 'returns Account.current.primary_email_config when multi-portal ITSM is disabled' do
      activity = described_class.new
      config = double('EmailConfig')
      allow(Account.current).to receive(:primary_email_config).and_return(config)
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
      expect(activity.reply_email_config).to eq(config)
    end

    it 'returns workspace primary_email_config when multi-portal ITSM is enabled and present' do
      activity = described_class.new
      primary = double('PrimaryEmailConfig')
      workspace_config = double('WorkspaceEmailConfig')
      ws = double('Workspace', primary_email_config: workspace_config)

      allow(Account.current).to receive(:primary_email_config).and_return(primary)
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(activity).to receive(:workspace).and_return(ws)

      expect(activity.reply_email_config).to eq(workspace_config)
    end

    it 'falls back to Account.current.primary_email_config when multi-portal ITSM is enabled and workspace has no primary config' do
      activity = described_class.new
      primary = double('PrimaryEmailConfig')
      ws = double('Workspace', primary_email_config: nil)

      allow(Account.current).to receive(:primary_email_config).and_return(primary)
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(activity).to receive(:workspace).and_return(ws)

      expect(activity.reply_email_config).to eq(primary)
    end
  end

  describe '#update_columns' do
    it 'returns true' do
      activity = described_class.new
      expect(activity.update_columns(foo: 1)).to be true
    end
  end

  describe '#set_approval_status' do
    it 'does not change status when previous equals new status' do
      activity = described_class.new(
        id: 1,
        account_id: @account.id,
        human_display_id: 'J-1',
        data: { 'source' => { 'approval_chain' => { 'status' => 2 } } }
      )
      allow(activity).to receive(:check_approval_reminders)
      expect(activity).not_to receive(:approval_status=)
      activity.set_approval_status(2, nil)
    end

    it 'sets approval_status and calls check_approval_reminders when previous differs' do
      activity = described_class.new(
        id: 1,
        account_id: @account.id,
        human_display_id: 'J-1',
        data: { 'source' => { 'approval_chain' => { 'status' => 0 } } }
      )
      expect(activity).to receive(:check_approval_reminders)
      activity.set_approval_status(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], nil)
      expect(activity.approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
    end
  end

  describe '#to_liquid' do
    it 'returns JourneyRequestActivityDrop for self' do
      activity = described_class.new(title: 'Task', journey_request_id: 1)
      result = activity.to_liquid
      expect(result).to be_a(Itil::JourneyRequestActivityDrop)
      expect(result.instance_variable_get(:@source)).to eq(activity)
    end

    it 'memoizes the drop' do
      activity = described_class.new(title: 'Task')
      expect(activity.to_liquid).to equal(activity.to_liquid)
    end
  end

  describe '.find_by' do
    it 'returns nil when id is blank' do
      expect(described_class.find_by(id: nil)).to be_nil
      expect(described_class.find_by(id: '')).to be_nil
    end

    it 'calls build with array of id and returns first' do
      found = described_class.new(id: 5, title: 'Found')
      allow(described_class).to receive(:build).with([5]).and_return([found])
      expect(described_class.find_by(id: 5)).to eq(found)
    end
  end

  describe '#blueprint' do
    it 'returns Journeys::JourneyRequestBlueprint' do
      activity = described_class.new
      expect(activity.blueprint).to eq(Journeys::JourneyRequestBlueprint)
    end
  end

  describe '#journey' do
    it 'returns first journey from Journey.build_by_display_id' do
      activity = described_class.new(journey_request_id: journey_request_id)
      allow(Journey).to receive(:build_by_display_id).with(journey_request_id).and_return([journey_double])
      expect(activity.journey).to eq(journey_double)
    end

    it 'memoizes journey' do
      activity = described_class.new(journey_request_id: journey_request_id)
      allow(Journey).to receive(:build_by_display_id).with(journey_request_id).and_return([journey_double])
      activity.journey
      activity.journey
      expect(Journey).to have_received(:build_by_display_id).once
    end
  end
end
