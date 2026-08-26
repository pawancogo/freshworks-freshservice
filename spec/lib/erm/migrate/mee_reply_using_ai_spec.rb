# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Erm::Migrate::MeeReplyUsingAi, type: :unit do
  let(:template_with_spaces) { Itil::EmailNotificationConstants::DEFAULT_AGENT_REPLY_TEMPLATES[0] }
  let(:template_without_spaces) { Itil::EmailNotificationConstants::DEFAULT_AGENT_REPLY_TEMPLATES[1] }
  let(:new_template) { Itil::EmailNotificationConstants::TEMPLATE_WITH_CURSOR }

  before(:each) do
    @email_notification = @account.email_notifications.find_by(notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE)
  end

  it 'migrates default reply template with spaces to include cursor' do
    @email_notification.assign_attributes(
      created_at: 1.hour.ago,
      updated_at: 1.hour.ago,
      requester_template: template_with_spaces
    )
    @email_notification.save!(validate: false, touch: false)
    expect(described_class.post_execute!).to be true
    @email_notification.reload
    expect(@email_notification.requester_template).to include('img id="cursor"')
    expect(@email_notification.requester_template).to include('style="display: none;"')
  end

  it 'migrates default reply template without spaces to include cursor' do
    @email_notification.assign_attributes(
      created_at: 1.hour.ago,
      updated_at: 1.hour.ago,
      requester_template: template_without_spaces
    )
    @email_notification.save!(validate: false, touch: false)
    expect(described_class.post_execute!).to be true
    @email_notification.reload
    expect(@email_notification.requester_template).to include('img id="cursor"')
    expect(@email_notification.requester_template).to include('style="display: none;"')
  end

  it 'does not update template when it does not match pattern' do
    custom_template = '<p>Custom template with {{ticket.requester.name}} and {{ticket.url}}</p>'
    @email_notification.assign_attributes(
      created_at: 1.hour.ago,
      updated_at: 1.hour.ago,
      requester_template: custom_template
    )
    @email_notification.save!(validate: false, touch: false)
    expect(described_class.post_execute!).to be true
    @email_notification.reload
    expect(@email_notification.requester_template).to eq(custom_template)
    expect(@email_notification.requester_template).not_to include('img id="cursor"')
  end

  it 'handles migration errors gracefully and logs them' do
    @email_notification.assign_attributes(
      created_at: 1.hour.ago,
      updated_at: 1.hour.ago,
      requester_template: template_with_spaces
    )
    @email_notification.save!(validate: false, touch: false)
    allow_any_instance_of(ActiveRecord::Relation).to receive(:each).and_raise(StandardError.new("Database error"))
    expect(Rails.logger).to receive(:error).with(/Mee Reply Using Ai cursor position migration failed for account/)
    expect(described_class.post_execute!).to be false
  end

  it 'only processes unmodified templates (created_at equals updated_at)' do
    @email_notification.assign_attributes(
      created_at: 2.hours.ago,
      updated_at: 1.hour.ago,
      requester_template: template_with_spaces
    )
    @email_notification.save!(validate: false, touch: false)
    actual_saved_template = @email_notification.reload.requester_template
    expect(described_class.post_execute!).to be true
    @email_notification.reload
    expect(@email_notification.requester_template).to eq(actual_saved_template)
    expect(@email_notification.requester_template).not_to include('img id="cursor"')
  end

  it 'preserves custom templates that have been modified' do
    @email_notification.assign_attributes(created_at: 2.hours.ago, updated_at: 1.hour.ago)
    @email_notification.save!(validate: false, touch: false)
    original_template = @email_notification.requester_template
    expect(described_class.post_execute!).to be true
    @email_notification.reload
    expect(@email_notification.requester_template).to eq(original_template)
  end

  context 'when multiple default reply templates exist with different variations' do
    it 'migrates all matching template variations to include cursor in single run' do
      @email_notification.assign_attributes(
        created_at: 1.hour.ago,
        updated_at: 1.hour.ago,
        requester_template: template_with_spaces
      )
      @email_notification.save!(validate: false, touch: false)
      expect(described_class.post_execute!).to be true
      @email_notification.reload
      expect(@email_notification.requester_template).to include('img id="cursor"')
      expect(@email_notification.requester_template).to include('style="display: none;"')
      @email_notification.assign_attributes(
        created_at: 1.hour.ago,
        updated_at: 1.hour.ago,
        requester_template: template_without_spaces
      )
      @email_notification.save!(validate: false, touch: false)
      expect(described_class.post_execute!).to be true
      @email_notification.reload
      expect(@email_notification.requester_template).to include('img id="cursor"')
      expect(@email_notification.requester_template).to include('style="display: none;"')
    end
  end
end
