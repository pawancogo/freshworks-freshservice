# frozen_string_literal: true

require 'spec_helper'

describe Ocs::Worker::UpdateEmailTemplate do
  include GroupHelper

  it { is_expected.to be_processed_in :ocs_sync }
  it { is_expected.to be_retryable 3 }

  let(:account) { @account.make_current }
  let(:workspace) { Account.current.workspaces.primary_workspace }
  let(:notification_type) { Itil::EmailNotificationConstants::OCS_EP_NOTIFICATION }

  let(:email_template) { workspace.email_notifications.find_by(notification_type: notification_type) }

  let(:args) do
    {
      workspace_id: workspace.display_id,
      notification_type: notification_type
    }
  end

  before_all do
    @account.features.oncall_scheduling.create
  end

  before do
    allow(Oncall::Api::EmailTemplate).to receive(:update)
    allow(account.workspaces).to receive(:find_by).with(display_id: workspace.display_id).and_return(workspace)
    allow(workspace.email_notifications).to receive(:find_by).with(notification_type: notification_type).and_return(email_template)
  end

  it 'updates the email template using the provided workspace_id and notification_type' do
    allow(EmailNotificationBlueprint).to receive(:render).with(email_template, view: :ocs_template_export)
    expect(Oncall::Api::EmailTemplate).to receive(:update).with(
      @account.id,
      workspace.display_id,
      notification_type,
      anything
    )
    described_class.new.perform(args)
  end

  it 'enqueues the update email template job' do
    expect(SidekiqWorker).to receive(:enqueue).with(described_class, workspace_id: workspace.display_id, notification_type: notification_type)
    described_class.enqueue(workspace.display_id, notification_type)
  end

  it 'renders the email template using EmailNotificationBlueprint' do
    expect(EmailNotificationBlueprint).to receive(:render).with(email_template, view: :ocs_template_export)
    described_class.new.perform(args)
  end
end
