# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Helpdesk::AttachmentDownload::Helper, type: :helper do
  include Helpdesk::AttachmentDownload::Helper
  let(:current_user) { double('User', id: 123) }
  let(:journey_request) { double('Journey', id: 1210, owner_id: nil, requester_id: 456, group_id: nil) }
  let(:itil_task) { double('Itil::ItTask', id: 1342, owner_id: 123, group_id: nil, taskable_type: 'Journey') }
  let(:account) { double('Account') }

  before do
    allow(self).to receive(:current_user).and_return(current_user)
    allow(User).to receive(:current).and_return(current_user)
    allow(Account).to receive(:current).and_return(account)
    allow(Rails.logger).to receive(:info)
  end

  describe '#can_download_journey_attachment?' do
    let(:attachment) { double('Attachment', attachable_id: 1210) }

    context 'when journey request permission check returns true' do
      before do
        allow(self).to receive(:journey_request_view_permission?)
          .with(1210)
          .and_return(true)
      end

      it 'grants access' do
        expect(can_download_journey_attachment?(attachment)).to be true
      end

      it 'calls journey_request_view_permission? with correct parameters' do
        expect(self).to receive(:journey_request_view_permission?).with(1210)
        can_download_journey_attachment?(attachment)
      end
    end

    context 'when journey request permission check returns false' do
      before do
        allow(self).to receive(:journey_request_view_permission?)
          .with(1210)
          .and_return(false)
      end

      it 'denies access' do
        expect(can_download_journey_attachment?(attachment)).to be false
      end

      it 'calls journey_request_view_permission? with correct parameters' do
        expect(self).to receive(:journey_request_view_permission?).with(1210)
        can_download_journey_attachment?(attachment)
      end
    end

    context 'when attachment has nil attachable_id' do
      let(:attachment) { double('Attachment', attachable_id: nil) }

      before do
        allow(self).to receive(:journey_request_view_permission?)
          .with(nil)
          .and_return(false)
      end

      it 'handles nil attachable_id gracefully' do
        expect(can_download_journey_attachment?(attachment)).to be false
      end

      it 'calls journey_request_view_permission? with nil' do
        expect(self).to receive(:journey_request_view_permission?).with(nil)
        can_download_journey_attachment?(attachment)
      end
    end

    context 'when journey_request_view_permission? raises an exception' do
      let(:attachment) { double('Attachment', attachable_id: 1210) }

      before do
        allow(self).to receive(:journey_request_view_permission?)
          .and_raise(StandardError.new('Permission API Error'))
      end

      it 'propagates the exception' do
        expect { can_download_journey_attachment?(attachment) }
          .to raise_error(StandardError, 'Permission API Error')
      end
    end
  end

  describe '#can_download_journey_config_activity?' do
    it 'returns true when user has view_journeys privilege' do
      allow(self).to receive(:privilege?).with(:view_journeys).and_return(true)
      expect(can_download_journey_config_activity?).to be true
    end

    it 'returns false when user lacks view_journeys privilege' do
      allow(self).to receive(:privilege?).with(:view_journeys).and_return(false)
      expect(can_download_journey_config_activity?).to be false
    end

    it 'calls privilege? with :view_journeys' do
      expect(self).to receive(:privilege?).with(:view_journeys).and_return(true)
      can_download_journey_config_activity?
    end
  end

  describe '#can_download_task_attachment?' do
    let(:attachment) { double('Attachment', attachable_id: 1342) }
    let(:itil_tasks_relation) { double('ActiveRecord::Relation') }

    before do
      allow(account).to receive(:itil_tasks).and_return(itil_tasks_relation)
      allow(itil_tasks_relation).to receive(:includes).with(:owner, :group, :task_state).and_return(itil_tasks_relation)
    end

    context 'when task is not found' do
      before do
        allow(itil_tasks_relation).to receive(:find_by).with(id: 1342).and_return(nil)
        allow(self).to receive(:check_journey_task_view_permission).with(nil, current_user).and_return(false)
      end

      it 'denies access' do
        expect(can_download_task_attachment?(attachment)).to be false
      end

      it 'calls check_journey_task_view_permission with nil and current_user' do
        expect(self).to receive(:check_journey_task_view_permission).with(nil, current_user)
        can_download_task_attachment?(attachment)
      end
    end

    context 'when task is found' do
      before do
        allow(itil_tasks_relation).to receive(:find_by).with(id: 1342).and_return(itil_task)
      end

      context 'when task is not a journey task' do
        let(:itil_task) { double('Itil::ItTask', id: 1342, taskable_type: 'Ticket', owner_id: 456, group_id: 789) }

        before do
          allow(self).to receive(:check_journey_task_view_permission).with(itil_task, current_user).and_return(true)
        end

        it 'returns true (delegates to permission module)' do
          expect(can_download_task_attachment?(attachment)).to be true
        end

        it 'calls check_journey_task_view_permission with the task and current_user' do
          expect(self).to receive(:check_journey_task_view_permission).with(itil_task, current_user)
          can_download_task_attachment?(attachment)
        end
      end

      context 'when task is a journey task' do
        let(:itil_task) { double('Itil::ItTask', id: 1342, taskable_type: 'Journey', owner_id: 456, group_id: 789) }

        context 'when journey task permission check returns true' do
          before do
            allow(self).to receive(:check_journey_task_view_permission)
              .with(itil_task, current_user)
              .and_return(true)
          end

          it 'grants access' do
            expect(can_download_task_attachment?(attachment)).to be true
          end

          it 'calls check_journey_task_view_permission with the task and current_user' do
            expect(self).to receive(:check_journey_task_view_permission).with(itil_task, current_user)
            can_download_task_attachment?(attachment)
          end
        end

        context 'when journey task permission check returns false' do
          before do
            allow(self).to receive(:check_journey_task_view_permission)
              .with(itil_task, current_user)
              .and_return(false)
          end

          it 'denies access' do
            expect(can_download_task_attachment?(attachment)).to be false
          end

          it 'calls check_journey_task_view_permission with the task and current_user' do
            expect(self).to receive(:check_journey_task_view_permission).with(itil_task, current_user)
            can_download_task_attachment?(attachment)
          end
        end
      end
    end
  end

  describe '#can_download?' do
    let(:attachment) { double('Attachment', attachable_type: 'Journey', attachable_id: 1210) }

    context 'when attachment type is POST' do
      let(:attachment) { double('Attachment', attachable_type: 'Post', attachable: true) }

      it 'returns attachable value' do
        expect(can_download?(attachment, {})).to be true
      end
    end

    context 'when attachment type is SHARED_ATTACHMENT_TYPE' do
      let(:attachment) { double('Attachment', attachable_type: 'Account') }

      it 'returns true' do
        expect(can_download?(attachment, {})).to be true
      end
    end

    context 'when attachment type is in special types list' do
      ['OnboardingData', 'Offboarding::OffboardingData', 'MultiLingual::MasterDownload'].each do |type|
        let(:attachment) { double('Attachment', attachable_type: type) }

        it "returns true for #{type}" do
          expect(can_download?(attachment, {})).to be true
        end
      end
    end

    context 'when attachment type needs permission checks' do
      let(:attachment) { double('Attachment', attachable_type: 'Journey') }

      before do
        allow(self).to receive(:can_download_attachment?).with(attachment, {}).and_return(true)
      end

      it 'calls can_download_attachment?' do
        expect(self).to receive(:can_download_attachment?).with(attachment, {})
        can_download?(attachment, {})
      end
    end
  end

  describe '#can_download_attachment?' do
    let(:params) { {} }

    context 'when attachable_type is Journey' do
      let(:attachment) { double('Attachment', attachable_type: 'Journey', attachable_id: 1210) }

      before do
        allow(self).to receive(:can_download_journey_attachment?).with(attachment).and_return(true)
      end

      it 'calls can_download_journey_attachment?' do
        expect(self).to receive(:can_download_journey_attachment?).with(attachment)
        can_download_attachment?(attachment, params)
      end
    end

    context 'when attachable_type is Itil::ItTask' do
      let(:attachment) { double('Attachment', attachable_type: 'Itil::ItTask', attachable_id: 1342) }

      before do
        allow(self).to receive(:can_download_task_attachment?).with(attachment).and_return(true)
      end

      it 'calls can_download_task_attachment?' do
        expect(self).to receive(:can_download_task_attachment?).with(attachment)
        can_download_attachment?(attachment, params)
      end
    end

    context 'when attachable_type is JourneyConfigActivity' do
      let(:attachment) { double('Attachment', attachable_type: 'JourneyConfigActivity') }

      it 'calls can_download_journey_config_activity?' do
        expect(self).to receive(:can_download_journey_config_activity?)
        can_download_attachment?(attachment, params)
      end

      it 'returns the result of can_download_journey_config_activity? (view_journeys)' do
        allow(self).to receive(:privilege?).with(:view_journeys).and_return(true)
        expect(can_download_attachment?(attachment, params)).to be true
      end

      it 'returns false when user lacks view_journeys privilege' do
        allow(self).to receive(:privilege?).with(:view_journeys).and_return(false)
        expect(can_download_attachment?(attachment, params)).to be false
      end
    end

    context 'when attachable_type is Helpdesk::Ticket' do
      let(:attachment) { double('Attachment', attachable_type: 'Helpdesk::Ticket') }

      before do
        allow(self).to receive(:can_download_tickets?).with(attachment, params).and_return(true)
      end

      it 'calls can_download_tickets?' do
        expect(self).to receive(:can_download_tickets?).with(attachment, params)
        can_download_attachment?(attachment, params)
      end
    end

    context 'when attachable_type is unknown' do
      let(:attachment) { double('Attachment', attachable_type: 'UnknownType') }

      it 'returns nil' do
        expect(can_download_attachment?(attachment, params)).to be_nil
      end
    end
  end

  describe 'Integration Tests' do
    describe 'Journey attachment access flow' do
      let(:attachment) { double('Attachment', attachable_type: 'Journey', attachable_id: 1210) }

      context 'when user has permission' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_journey_request_permission)
            .with(1210, check_view_access: true, check_edit_access: false)
            .and_return(true)
        end

        it 'allows download through API permission check' do
          expect(can_download?(attachment, {})).to be true
        end
      end

      context 'when user has no permission' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_journey_request_permission)
            .with(1210, check_view_access: true, check_edit_access: false)
            .and_return(false)
        end

        it 'denies download' do
          expect(can_download?(attachment, {})).to be false
        end
      end
    end

    describe 'Task attachment access flow' do
      let(:attachment) { double('Attachment', attachable_type: 'Itil::ItTask', attachable_id: 1342) }
      let(:itil_tasks_relation) { double('ActiveRecord::Relation') }

      before do
        allow(account).to receive(:itil_tasks).and_return(itil_tasks_relation)
        allow(itil_tasks_relation).to receive(:includes).with(:owner, :group, :task_state).and_return(itil_tasks_relation)
        allow(itil_tasks_relation).to receive(:find_by).with(id: 1342).and_return(itil_task)
      end

      context 'when task is a journey task and user has permission' do
        before do
          allow(self).to receive(:check_journey_task_view_permission)
            .with(itil_task, current_user)
            .and_return(true)
        end

        it 'allows download through permission check' do
          expect(can_download?(attachment, {})).to be true
        end
      end

      context 'when task is a journey task and user has no permission' do
        before do
          allow(self).to receive(:check_journey_task_view_permission)
            .with(itil_task, current_user)
            .and_return(false)
        end

        it 'denies download' do
          expect(can_download?(attachment, {})).to be false
        end
      end

      context 'when task is not a journey task' do
        let(:itil_task) { double('Itil::ItTask', id: 1342, taskable_type: 'Ticket', owner_id: 456, group_id: 789) }

        before do
          allow(self).to receive(:check_journey_task_view_permission)
            .with(itil_task, current_user)
            .and_return(true)
        end

        it 'allows download through permission check' do
          expect(can_download?(attachment, {})).to be true
        end
      end
    end
  end

  describe 'Additional Edge Cases' do
    describe '#can_download_task_attachment?' do
      let(:attachment) { double('Attachment', attachable_id: 1342) }
      let(:itil_tasks_relation) { double('ActiveRecord::Relation') }

      before do
        allow(account).to receive(:itil_tasks).and_return(itil_tasks_relation)
        allow(itil_tasks_relation).to receive(:includes).with(:owner, :group, :task_state).and_return(itil_tasks_relation)
      end

      context 'when attachment has nil attachable_id' do
        let(:attachment) { double('Attachment', attachable_id: nil) }

        before do
          allow(itil_tasks_relation).to receive(:find_by).with(id: nil).and_return(nil)
          allow(self).to receive(:check_journey_task_view_permission).with(nil, current_user).and_return(false)
        end

        it 'handles nil attachable_id gracefully' do
          expect(can_download_task_attachment?(attachment)).to be false
        end

        it 'calls check_journey_task_view_permission with nil and current_user' do
          expect(self).to receive(:check_journey_task_view_permission).with(nil, current_user)
          can_download_task_attachment?(attachment)
        end
      end

      context 'when task has nil taskable_type' do
        let(:itil_task) { double('Itil::ItTask', id: 1342, taskable_type: nil) }

        before do
          allow(itil_tasks_relation).to receive(:find_by).with(id: 1342).and_return(itil_task)
          allow(self).to receive(:check_journey_task_view_permission).with(itil_task, current_user).and_return(true)
        end

        it 'returns true (delegates to permission module)' do
          expect(can_download_task_attachment?(attachment)).to be true
        end

        it 'calls check_journey_task_view_permission with the task and current_user' do
          expect(self).to receive(:check_journey_task_view_permission).with(itil_task, current_user)
          can_download_task_attachment?(attachment)
        end
      end

      context 'when database query raises error' do
        before do
          allow(itil_tasks_relation).to receive(:find_by).with(id: 1342).and_raise(ActiveRecord::RecordNotFound, 'Task not found')
        end

        it 'raises the error' do
          expect { can_download_task_attachment?(attachment) }.to raise_error(ActiveRecord::RecordNotFound, 'Task not found')
        end
      end
    end
  end

  describe '#can_download_communication_attachment?' do
    let(:params) { {} }
    let(:ticket) do
      double('Helpdesk::Ticket',
        requester_id: 999,
        department: nil,
        access_token: nil,
        workspace_id: 2)
    end
    let(:message) { instance_double(Communication::CommunicationMessage, messagable: ticket) }
    let(:item) { double('Attachment', attachable: message) }

    before do
      allow(account).to receive(:old_sandbox?).and_return(false)
    end

    context 'when messagable is not a ticket' do
      let(:message) { instance_double(Communication::CommunicationMessage, messagable: nil) }

      # Classification: Medium | Type: Edge Case | Scenario: communication attachment with nil messagable is rejected
      # Impact: verifies the guard clause prevents further processing when no ticket exists
      it 'denies download' do
        expect(can_download_communication_attachment?(item, params)).to be false
      end
    end

    context 'when agent has ticket permission for the parent ticket' do
      before do
        allow(current_user).to receive(:agent?).and_return(true)
        allow(current_user).to receive(:has_ticket_permission?).with(ticket).and_return(true)
      end

      # Classification: High | Type: Happy Path | Scenario: agent with ticket permission downloads a communication attachment
      # Impact: confirms the IDOR fix routes through ticket_permission? and grants access correctly
      it 'allows download' do
        expect(can_download_communication_attachment?(item, params)).to be true
      end
    end

    context 'when agent lacks ticket permission and has no other ticket access' do
      before do
        allow(current_user).to receive(:agent?).and_return(true)
        allow(current_user).to receive(:has_ticket_permission?).with(ticket).and_return(false)
        allow(current_user).to receive(:customer?).and_return(false)
        allow(current_user).to receive(:email).and_return('agent@example.com')
        allow(ticket).to receive(:included_in_cc?).with('agent@example.com').and_return(false)
        allow(current_user).to receive(:shared_ticket?).with(ticket).and_return(false)
        allow(self).to receive(:privilege?).with(:department_head).and_return(false)
        allow(self).to receive(:access_through_token?).with(ticket, item, false).and_return(false)
        allow(self).to receive(:public_approvals_page?).with(item, params).and_return(false)
      end

      # Classification: High | Type: Edge Case | Scenario: agent without any ticket access is blocked from downloading a communication attachment
      # Impact: prevents IDOR by ensuring workspace-scoped agents cannot access attachments on tickets they have no permission for
      it 'denies download' do
        expect(can_download_communication_attachment?(item, params)).to be false
      end
    end

    # CommunicationMessage#messagable normally returns Helpdesk::Ticket; this exercises the helper’s defensive
    # ArchivedDB branch (e.g. alternate loaders) and keeps line coverage for get_sudo_archived_object.
    context 'when resolved messagable is Helpdesk::ArchivedDB::Ticket' do
      let(:archived_ticket) { instance_double(Helpdesk::ArchivedDB::Ticket) }
      let(:message) { instance_double(Communication::CommunicationMessage, messagable: archived_ticket) }

      before do
        allow(archived_ticket).to receive(:is_a?).with(Helpdesk::ArchivedDB::Ticket).and_return(true)
        allow(Helpdesk::Archived::Ticket).to receive(:get_sudo_archived_object)
          .with(archived_ticket)
          .and_return(ticket)
        allow(current_user).to receive(:agent?).and_return(true)
        allow(current_user).to receive(:has_ticket_permission?).with(ticket).and_return(true)
      end

      # Classification: Medium | Type: Edge Case | Scenario: parent resolves as ArchivedDB::Ticket and is normalized before permission
      # Impact: documents get_sudo_archived_object so ticket_permission? runs against the live ticket interface
      it 'calls get_sudo_archived_object and allows download when agent has permission on the live ticket' do
        expect(can_download_communication_attachment?(item, params)).to be true
        expect(Helpdesk::Archived::Ticket).to have_received(:get_sudo_archived_object).with(archived_ticket)
      end
    end
  end
end
