# frozen_string_literal: true
require 'rails_helper'

RSpec.describe AccountSignup::FixturesHelper do
  include WorkspaceHelper
  let(:helper) { Object.new.extend(described_class) }

  describe '#trigger_post_signup_callbacks' do

    it 'triggers post signup callbacks for each custom form type' do
      workspace = create_workspaces({ name: Faker::Name.name, template_type: 1, primary: 1, display_id: 2 })
      workspace.make_current
      AccountSignup::FixturesHelper::MODEL_CLASSES.each do |model_class|
        expect(model_class.constantize).to receive(:trigger_post_signup_callbacks)
      end
      AccountSignup::FixturesCallbackWorker.new.perform({account_id: @account.id})
    end

    it 'log exception when data not pushed to central' do
      error = StandardError.new('Something went wrong')
      allow(described_class).to receive(:push_to_central).and_raise(StandardError)
      expect(Rails.logger).to receive(:info).at_least(:once)
      described_class.log_push_error('type', 'field', error)
    end
  end

  it 'calls push_to_central_v2' do
    field = Account.current.ticket_fields.first
    expect(field).to receive(:push_to_central_v2).once
    described_class.push_to_central(:ticket_fields, field)
  end

  it 'log an error when push_fields_to_central raises an exception' do
    field = instance_double('Helpdesk::TicketField', is_default_field?: true)
    allow(field).to receive(:collect_properties_v2).and_return({})
    allow(field).to receive(:push_to_central_v2).and_raise(StandardError, 'Test error')
    allow(Helpdesk::TicketField).to receive(:ticket_fields).and_return([field])
    allow(Rails.logger).to receive(:info).and_call_original
    Helpdesk::TicketField.trigger_post_signup_callbacks
  end

  it 'log an error when push_fields_to_central raises an exception - ticket status' do
    field = instance_double('Helpdesk::TicketStatus', is_default: true)
    allow(field).to receive(:collect_properties_v2).and_return({})
    allow(field).to receive(:push_to_central_v2).and_raise(StandardError, 'Test error')
    allow(Helpdesk::TicketStatus).to receive(:ticket_statuses).and_return([field])
    expect(AccountSignup::FixturesHelper).to receive(:log_push_error).with(:ticket_status, field, an_instance_of(StandardError)).once
    Helpdesk::TicketStatus.push_fields_to_central
  end
end
