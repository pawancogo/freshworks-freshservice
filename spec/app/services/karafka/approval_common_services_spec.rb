# frozen_string_literal: true

RSpec.describe Karafka::Approval::ApprovalCommonServices do
  let(:approval) { double('Approval', id: 123, approvable_type: 'Itil::Change', approval_requested?: true, approval_peer_responded?: false, reminder: false, not_default_template?: false, delegatee_id: nil, email_content: nil, from: nil, description: nil, subject: nil, default_template: nil) }
  let(:model_changes) { { 'status' => 'changed', 'approval_type' => 'Itil::Change', 'created_at' => '2023-10-10' } }
  let(:service_class) { Class.new { include Karafka::Approval::ApprovalCommonServices } }
  let(:service) { service_class.new }
  let(:user) { double('User', id: 1, has_email?: true) }

  before do
    service.instance_variable_set(:@approval, approval)
    service.instance_variable_set(:@model_changes, model_changes)
  end

  describe '#trigger_mail_notifications' do
    context 'when approval uses default template' do
      before do
        allow(approval).to receive(:not_default_template?).and_return(false)
        allow(service).to receive(:notify_watchers)
        allow(service).to receive(:notifying_approval_members)
      end

      it 'calls notify_watchers' do
        service.trigger_mail_notifications
        expect(service).to have_received(:notify_watchers)
        expect(service).not_to have_received(:notifying_approval_members)
      end
    end

    context 'when approval does not use default template' do
      before do
        allow(approval).to receive(:not_default_template?).and_return(true)
        allow(service).to receive(:notify_watchers)
        allow(service).to receive(:notifying_approval_members)
      end

      it 'calls notifying_approval_members' do
        service.trigger_mail_notifications
        expect(service).not_to have_received(:notify_watchers)
        expect(service).to have_received(:notifying_approval_members)
      end
    end
  end

  describe '#notify_watchers' do
    context 'when approval_requested and status has changed' do
      before do
        allow(approval).to receive(:approval_requested?).and_return(true)
        allow(service).to receive(:is_status_changed?).and_return(true)
        allow(approval).to receive(:delegatee_id).and_return(nil)
      end

      it 'sends notification', testID: %w(61642272 61641358 61682719) do
        expect(Itil::Notifier).to receive(:send_with_sidekiq).with(
          :notify_approval_member,
          EmailNotification::CAB_MEMBER_NOTIFICATION, approval, approval.try(:email_content), nil, approval.try(:from)
        )
        service.notify_watchers
      end
    end

    context 'when approval is cancelled and status has changed' do
      let(:cancelled_approval) { double('Approval', id: 123, approvable_type: 'Itil::Change', approval_requested?: false, approval_peer_responded?: false, reminder: false, not_default_template?: false, delegatee_id: nil, email_content: nil, from: nil, description: nil, subject: nil, default_template: nil) }

      before do
        service.instance_variable_set(:@approval, cancelled_approval)
        allow(cancelled_approval).to receive(:approval_requested?).and_return(false)
        allow(service).to receive(:is_status_changed?).and_return(true)
        allow(cancelled_approval).to receive(:delegatee_id).and_return(nil)
      end

      it 'does not send notification', testID: %w(61641358 61682719) do
        expect(Itil::Notifier).to_not receive(:send_with_sidekiq).with(
          :notify_approval_member,
          EmailNotification::CAB_MEMBER_NOTIFICATION, cancelled_approval, cancelled_approval.try(:email_content), nil, cancelled_approval.try(:from)
        )
        service.notify_watchers
      end
    end

    context 'when approval_peer_responded and created_at has changed' do
      before do
        allow(approval).to receive(:approval_requested?).and_return(false)
        allow(approval).to receive(:approval_peer_responded?).and_return(true)
        allow(service).to receive(:is_created_at_changed?).and_return(true)
      end

      it 'sends notification' do
        expect(Itil::Notifier).to receive(:send_with_sidekiq).with(
          :notify_approval_member,
          EmailNotification::CAB_MEMBER_NOTIFICATION, approval, approval.try(:email_content), nil, approval.try(:from)
        )
        service.notify_watchers
      end
    end

    context 'when reminder is true' do
      before do
        allow(approval).to receive(:reminder).and_return(true)
        allow(service).to receive(:is_status_changed?).and_return(false)
      end

      it 'sends notification' do
        expect(Itil::Notifier).to receive(:send_with_sidekiq).with(
          :notify_approval_member,
          EmailNotification::CAB_MEMBER_NOTIFICATION, approval, approval.try(:email_content), nil, approval.try(:from)
        )
        service.notify_watchers
      end
    end

    context 'when delegatee_id is present' do
      before do
        allow(approval).to receive(:delegatee_id).and_return(1)
        allow(approval).to receive(:approval_requested?).and_return(true)
        allow(service).to receive(:is_status_changed?).and_return(true)
      end

      it 'sends delegatee notification' do
        expect(Itil::Notifier).to receive(:send_with_sidekiq).with(
          :notify_approval_member,
          EmailNotification::CAB_MEMBER_NOTIFICATION, approval, approval.try(:email_content), nil, approval.try(:from)
        )
        expect(Itil::Notifier).to receive(:send_with_sidekiq).with(
          :notify_approval_member_delegatee, approval, approval.try(:from),
          approval.try(:email_content), approval.try(:default_template)
        )
        service.notify_watchers
      end
    end
  end

  describe '#notifying_approval_members' do
    before do
      allow(approval).to receive(:not_default_template?).and_return(true)
    end

    context 'when delegatee_id is present' do
      before do
        allow(approval).to receive(:delegatee_id).and_return(1)
        allow(approval).to receive(:from).and_return('from@example.com')
        allow(approval).to receive(:email_subject).and_return('Subject')
        allow(approval).to receive(:default_template).and_return('default_template')
      end

      it 'sends delegatee notification', testID: '61652930' do
        expect(Itil::Notifier).to receive(:send_with_sidekiq).with(
          :notify_approval_member_for_non_default_template, approval,
          EmailNotification::CAB_MEMBER_NOTIFICATION, approval.try(:from), approval.try(:description), approval.try(:email_subject), approval.try(:default_template)
        )
        expect(Itil::Notifier).to receive(:send_with_sidekiq).with(
          :notify_approval_member_delegatee, approval, approval.try(:from),
          approval.try(:email_subject), approval.try(:default_template)
        )
        service.notifying_approval_members
      end
    end

    context 'when delegatee_id is absent' do
      before do
        allow(approval).to receive(:delegatee_id).and_return(nil)
      end

      it 'does not send delegatee notification', testID: '61652931' do
        expect(Itil::Notifier).not_to receive(:send_with_sidekiq).with(
          :notify_approval_member_delegatee, approval, approval.try(:from),
          approval.try(:subject), approval.try(:default_template)
        )
        service.notifying_approval_members
      end
    end
  end

  describe '#is_status_changed?' do
    it 'returns true if status is changed' do
      expect(service.is_status_changed?).to be true
    end
  end

  describe '#is_approval_type_changed?' do
    it 'returns true if approval_type is changed' do
      expect(service.is_approval_type_changed?).to be true
    end
  end

  describe '#is_created_at_changed?' do
    it 'returns true if created_at is changed' do
      expect(service.is_created_at_changed?).to be true
    end
  end

  describe '#supported_approvables' do
    it 'returns true if the approvable type is supported' do
      expect(service.supported_approvables).to be true
    end

    it 'returns false if the approvable type is not in ITIL_APPROVABLES' do
      allow(approval).to receive(:approvable_type).and_return('Some::UnsupportedType')
      expect(service.supported_approvables).to be false
    end
  end

  describe '#transform_approval_model' do
    let(:model) { { 'approval_status' => { 'id' => 1 }, 'approvable_id' => nil } }
    let(:associations) { { 'approvable' => { 'id' => 123 } } }

    it 'transforms the approval model' do
      result = service.transform_approval_model(model, associations)
      expect(result['approval_status']).to eq(1)
      expect(result['approvable_id']).to eq(123)
    end

    context 'when approvable association is missing' do
      let(:associations) { {} }

      it 'does not update approvable_id' do
        result = service.transform_approval_model(model, associations)
        expect(result['approvable_id']).to be_nil
      end
    end
  end

  describe 'all true false cases for sending notification' do
    context 'when none of the conditions are met' do

      it 'does not call notify_watchers or notifying_approval_members' do
        allow(approval).to receive(:approval_requested?).and_return(false)
        allow(service).to receive(:is_status_changed?).and_return(false)
        allow(approval).to receive(:approval_peer_responded?).and_return(false)
        allow(service).to receive(:is_created_at_changed?).and_return(false)
        allow(approval).to receive(:reminder).and_return(false)
        expect(Itil::Notifier).not_to receive(:send_with_sidekiq)
        service.notify_watchers
      end
    end
  end

  describe '#parallel_approvals_for_approvable_type?' do
    let(:account) { double('Account', parallel_approvals?: false) }

    before do
      allow(Account).to receive(:current).and_return(account)
    end

    it 'returns Account.current.parallel_approvals? when approvable_type is blank' do
      allow(account).to receive(:parallel_approvals?).and_return(true)
      expect(service.parallel_approvals_enabled?(nil)).to be true
      expect(service.parallel_approvals_enabled?('')).to be true
    end

    it 'returns false when approvable_type is blank and account has parallel_approvals disabled' do
      allow(account).to receive(:parallel_approvals?).and_return(false)
      expect(service.parallel_approvals_enabled?(nil)).to be false
    end

    it 'returns true when Account.current.parallel_approvals? is true regardless of approvable_type' do
      allow(account).to receive(:parallel_approvals?).and_return(true)
      expect(service.parallel_approvals_enabled?('Helpdesk::Ticket')).to be true
    end

    it 'returns true when approvable_type is in APPROVABLES_WITH_PARALLEL_APPROVALS even if account parallel_approvals is false' do
      allow(account).to receive(:parallel_approvals?).and_return(false)
      expect(service.parallel_approvals_enabled?('JourneyRequestActivity')).to be true
    end

    it 'returns false when approvable_type is not in APPROVABLES_WITH_PARALLEL_APPROVALS and account parallel_approvals is false' do
      allow(account).to receive(:parallel_approvals?).and_return(false)
      expect(service.parallel_approvals_enabled?('Helpdesk::Ticket')).to be false
    end
  end

  describe '#notify_channels' do

    it 'notify when member is not a valid approver' do
      allow(approval).to receive(:member).and_return(nil)
      allow(approval).to receive(:delegatee).and_return(user)
      allow(service).to receive(:notify_channels?).and_return(true)
      expect(service).to receive(:run_through_channels).with(
          config_name: :change_approval,
          notify_to: user,
          options: { type: :approval_notification }
      )
      service.notify_channels
    end

    it 'notify when delegatee is not a valid approver' do
      allow(approval).to receive(:member).and_return(user)
      allow(approval).to receive(:delegatee).and_return(nil)
      allow(service).to receive(:notify_channels?).and_return(true)
      expect(service).to receive(:run_through_channels).with(
          config_name: :change_approval,
          notify_to: user,
          options: { type: :approval_notification }
      )
      service.notify_channels
    end

    it 'should returns a hash with the approver_id key' do
      result = service.module_options(:change_approval, user)
      expect(result).to eq({ approver_id: user.id })
    end

    it 'should enqueues the ServiceBot notification worker for msteams with the correct parameters' do
      job_input = { notify_to: user, config_name: :change_approval, options: { approver_id: user.id} }
      allow(service).to receive(:msteams_template).and_return(:collaborator_approval)
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::NotificationsWorker,
        {
          notification_type: :collaborator_approval,
          object_id: approval.id,
          options: job_input[:options]
        }
      )
      service.notify_ms_teams_dm(job_input, { type: :approval_notification })
    end

    it 'should enqueues the ServiceBot notification worker for slack with the correct parameters' do
      job_input = { notify_to: user, config_name: :change_approval, options: { approver_id: user.id} }
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::ServiceBotNotificationsWorker,
        {
          config_name: :change_approval,
          object_id: approval.id,
          channel_type: :service_bot_slack,
          options: job_input[:options].merge!({
               doer_id: User.current.try(:id),
               model_changes: model_changes
          })
        }
      )
      service.notify(job_input, :service_bot_slack)
    end
  end
end
