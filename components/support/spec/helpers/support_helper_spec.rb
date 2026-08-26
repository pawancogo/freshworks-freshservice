# frozen_string_literal: true
require Rails.root.join('spec/spec_helper.rb')
RSpec.describe SupportHelper do
  include(Ticket::TicketsTestHelper)
  include described_class
  context 'support helper spec' do

    before_all do
      user = add_test_agent(Account.current)
      @user = user.make_current
      @portal = Account.current.portals.first
    end

    it 'should return signed value for cloud file' do
      allow_any_instance_of(Rails.env.class).to receive(:development?).and_return(true)
      helpdesk_cloud_file_drop = Helpdesk::CloudFileDrop.new(id: 6, url: 'https://www.onedrive.com/scl/fi/3yxv9ks1iat67sodvns', account_id: Account.current.id, droppable_id: Account.current.tickets.first.id, droppable_type: 'Helpdesk::Ticket', application_id: 42, filename: 'Existing installed machines.jpg', provider: 'one_drive')
      allow_any_instance_of(Helpdesk::CloudFileDrop).to receive(:provider).and_return(helpdesk_cloud_file_drop.source[:provider])
      allow_any_instance_of(Helpdesk::CloudFileDrop).to receive(:url).and_return(helpdesk_cloud_file_drop.source[:url])
      allow_any_instance_of(Helpdesk::CloudFileDrop).to receive(:filename).and_return(helpdesk_cloud_file_drop.source[:filename])
      result = cloud_file_item(helpdesk_cloud_file_drop)
      expect(result).to include(helpdesk_cloud_file_drop.source[:filename])
    end

    it 'should return unsigned value for cloud file' do
      allow_any_instance_of(Rails.env.class).to receive(:development?).and_return(false)
      helpdesk_cloud_file_drop = Helpdesk::CloudFileDrop.new(id: 6, url: 'https://www.onedrive.com/scl/fi/3yxv9ks1iat67sodvns', account_id: Account.current.id, droppable_id: Account.current.tickets.first.id, droppable_type: 'Helpdesk::Ticket', application_id: 42, filename: 'Existing installed machines.jpg', provider: 'one_drive')
      allow_any_instance_of(Helpdesk::CloudFileDrop).to receive(:provider).and_return(helpdesk_cloud_file_drop.source[:provider])
      allow_any_instance_of(Helpdesk::CloudFileDrop).to receive(:url).and_return(helpdesk_cloud_file_drop.source[:url])
      allow_any_instance_of(Helpdesk::CloudFileDrop).to receive(:filename).and_return(helpdesk_cloud_file_drop.source[:filename])
      result = cloud_file_item(helpdesk_cloud_file_drop)
      expect(result).to include(helpdesk_cloud_file_drop.source[:filename])
    end
  end

  describe '#support_portal_v2' do
    before do
      allow(Account.current).to receive(:support_v2_enabled?).and_return(true)
    end

    context 'when user has journeys feature' do
      before do
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
        allow(User).to receive(:current).and_return(@user)
      end

      it 'includes iris_notifications_for_requesters and encludes agent-only notifications' do
        allow(@user).to receive(:access_new_gen_pm?).and_return(false)
        allow(@user).to receive(:business_agent?).and_return(false)
        result = user_notification_prefs

        # Verify journey-specific notifications are included
        requester_notification_texts = Journeys::Util.iris_notifications_for_requesters.map(&:to_s)
        result_texts = result.map { |h| h[:text] }

        requester_notification_texts.each do |notification_type|
          expect(result_texts).to include(notification_type)
        end

        # Verify that agent-only notifications are excluded
        expect(result_texts).not_to include('journey_request_assigned')
        expect(result_texts).not_to include('journey_request_unassigned')
      end
    end
  end

  def build_attachment(ticket)
    attachment = @account.attachments.build(content: ActionDispatch::Http::UploadedFile.new(filename: 'image.gif'.dup, tempfile: File.new(Rails.root.join('spec/fixtures/files/image.gif'))), attachable_id: ticket.id)
    attachment.save
    attachment
  end
end
