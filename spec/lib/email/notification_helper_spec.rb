# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Email::NotificationHelper, type: :helper do
  include Email::NotificationHelper

  describe '#agent_ignore_notifications' do
    let(:notifications) { [] }

    before do
      # Create test notifications using direct object creation
      @task_ola_notification = Itil::EmailNotification.new(notification_type: Itil::EmailNotificationConstants::TASK_RESOLUTION_TIME_OLA_VIOLATION)
      @change_sla_notification = Itil::EmailNotification.new(notification_type: Itil::EmailNotificationConstants::CHANGE_COMPLETION_SLA_VIOLATION)
      @problem_sla_notification = Itil::EmailNotification.new(notification_type: Itil::EmailNotificationConstants::PROBLEM_COMPLETION_SLA_VIOLATION)
      @pir_approval_notification = Itil::EmailNotification.new(notification_type: Itil::EmailNotificationConstants::PIR_APPROVAL)

      notifications.concat([@task_ola_notification, @change_sla_notification, @problem_sla_notification, @pir_approval_notification])
    end

    it 'always filters TASK_RESOLUTION_TIME_OLA_VIOLATION' do
      agent_ignore_notifications(notifications)
      expect(notifications).not_to include(@task_ola_notification)
    end

    context 'when change SLA policy is disabled' do
      before { allow(Account.current).to receive(:change_sla_policy_enabled?).and_return(false) }

      it 'filters CHANGE_COMPLETION_SLA_VIOLATION' do
        agent_ignore_notifications(notifications)
        expect(notifications).not_to include(@change_sla_notification)
      end
    end

    context 'when problem SLA policy is disabled' do
      before { allow(Account.current).to receive(:problem_sla_policy_enabled?).and_return(false) }

      it 'filters PROBLEM_COMPLETION_SLA_VIOLATION' do
        agent_ignore_notifications(notifications)
        expect(notifications).not_to include(@problem_sla_notification)
      end
    end

    context 'PIR approval notification filtering' do
      context 'when only major_incident feature is true' do
        before do
          allow(Account.current).to receive(:features_included?).with(:major_incident).and_return(true)
          allow(Workspace.current).to receive(:non_global_it_like_template?).and_return(false)
        end

        it 'filters PIR_APPROVAL notification' do
          agent_ignore_notifications(notifications)
          expect(notifications).not_to include(@pir_approval_notification)
        end
      end

      context 'when major_incident are true but non_global_it_like_template is false' do
        before do
          allow(Account.current).to receive(:features_included?).with(:major_incident).and_return(true)
          allow(Workspace.current).to receive(:non_global_it_like_template?).and_return(false)
        end

        it 'filters PIR_APPROVAL notification' do
          agent_ignore_notifications(notifications)
          expect(notifications).not_to include(@pir_approval_notification)
        end
      end

      context 'when non_global_it_like_template are true but major_incident is false' do
        before do
          allow(Account.current).to receive(:features_included?).with(:major_incident).and_return(false)
          allow(Workspace.current).to receive(:non_global_it_like_template?).and_return(true)
        end

        it 'filters PIR_APPROVAL notification' do
          agent_ignore_notifications(notifications)
          expect(notifications).not_to include(@pir_approval_notification)
        end
      end

      context 'when PIR approval conditions are met' do
        before do
          allow(Account.current).to receive(:features_included?).with(:major_incident).and_return(true)
          allow(Workspace.current).to receive(:non_global_it_like_template?).and_return(true)
        end

        it 'does not filter PIR_APPROVAL notification' do
          agent_ignore_notifications(notifications)
          expect(notifications).to include(@pir_approval_notification)
        end
      end
    end
  end

  describe '#ignore_cc_notifications' do
    let(:cc_notifications) { [] }

    before do
      @pir_shared_notification = Itil::EmailNotification.new(notification_type: Itil::EmailNotificationConstants::PIR_SHARED)
      @other_cc_notification = Itil::EmailNotification.new(notification_type: Itil::EmailNotificationConstants::ADDED_AS_WATCHER)
    end

    context 'when notifications are blank' do
      it 'returns the notifications unchanged' do
        result = ignore_cc_notifications([])
        expect(result).to eq([])
      end

      it 'returns nil when nil is passed' do
        result = ignore_cc_notifications(nil)
        expect(result).to be_nil
      end
    end

    context 'PIR shared notification filtering' do
      context 'when all conditions are met (major_incident, and IT workspace)' do
        before do
          allow(Account.current).to receive(:features_included?).with(:major_incident).and_return(true)
          allow(Workspace.current).to receive(:non_global_it_like_template?).and_return(true)
          cc_notifications.concat([@pir_shared_notification, @other_cc_notification])
        end

        it 'does not filter PIR_SHARED notification' do
          result = ignore_cc_notifications(cc_notifications)
          expect(result).to include(@pir_shared_notification)
          expect(result).to include(@other_cc_notification)
          expect(result.length).to eq(2)
        end
      end

      context 'when major_incident feature is disabled' do
        before do
          allow(Account.current).to receive(:features_included?).with(:major_incident).and_return(false)
          allow(Workspace.current).to receive(:non_global_it_like_template?).and_return(true)
          cc_notifications.concat([@pir_shared_notification, @other_cc_notification])
        end

        it 'filters PIR_SHARED notification' do
          result = ignore_cc_notifications(cc_notifications)
          expect(result).not_to include(@pir_shared_notification)
          expect(result).to include(@other_cc_notification)
          expect(result.length).to eq(1)
        end
      end

      context 'when workspace is not IT-like template' do
        before do
          allow(Account.current).to receive(:features_included?).with(:major_incident).and_return(true)
          allow(Workspace.current).to receive(:non_global_it_like_template?).and_return(false)
          cc_notifications.concat([@pir_shared_notification, @other_cc_notification])
        end

        it 'filters PIR_SHARED notification' do
          result = ignore_cc_notifications(cc_notifications)
          expect(result).not_to include(@pir_shared_notification)
          expect(result).to include(@other_cc_notification)
          expect(result.length).to eq(1)
        end
      end

      context 'when major_incident is false' do
        before do
          allow(Account.current).to receive(:features_included?).with(:major_incident).and_return(false)
          allow(Workspace.current).to receive(:non_global_it_like_template?).and_return(false)
          cc_notifications.concat([@pir_shared_notification, @other_cc_notification])
        end

        it 'filters PIR_SHARED notification' do
          result = ignore_cc_notifications(cc_notifications)
          expect(result).not_to include(@pir_shared_notification)
          expect(result).to include(@other_cc_notification)
          expect(result.length).to eq(1)
        end
      end

      context 'when only non-PIR_SHARED notifications are present' do
        before do
          allow(Account.current).to receive(:features_included?).with(:major_incident).and_return(true)
          allow(Workspace.current).to receive(:non_global_it_like_template?).and_return(true)
          cc_notifications << @other_cc_notification
        end

        it 'does not filter other notifications' do
          result = ignore_cc_notifications(cc_notifications)
          expect(result).to include(@other_cc_notification)
          expect(result.length).to eq(1)
        end
      end
    end
  end

  # +lib/email/notification_helper.rb+ line 21 (+TICKET_XLA_SCORE_BREACHED+ + +itsm_ticket_xla_policy?+).
  # Nested under the main helper describe so filters / coverage runs that target this file still execute these examples.
  describe 'TICKET_XLA_SCORE_BREACHED agent_ignore_notifications (itsm_ticket_xla_policy?)' do
    let(:account) do
      instance_double(
        Account,
        id: 1,
        change_sla_policy_enabled?: true,
        problem_sla_policy_enabled?: true
      )
    end
    let(:workspace) { instance_double(Workspace, non_global_it_like_template?: true) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(account).to receive(:features_included?).with(:major_incident).and_return(true)
    end

    it 'removes TICKET_XLA_SCORE_BREACHED when itsm_ticket_xla_policy? is false' do
      xla = Itil::EmailNotification.new(notification_type: EmailNotification::TICKET_XLA_SCORE_BREACHED)
      list = [xla]
      allow(account).to receive(:itsm_ticket_xla_policy?).and_return(false)
      agent_ignore_notifications(list)
      expect(list).to be_empty
    end

    it 'keeps TICKET_XLA_SCORE_BREACHED when itsm_ticket_xla_policy? is true' do
      xla = Itil::EmailNotification.new(notification_type: EmailNotification::TICKET_XLA_SCORE_BREACHED)
      list = [xla]
      allow(account).to receive(:itsm_ticket_xla_policy?).and_return(true)
      agent_ignore_notifications(list)
      expect(list).to eq([xla])
    end
  end
end
