# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe MajorIncident::MiCleanupService do
  include TicketHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerHelper
  include Import::CustomField

  describe '#call' do
    def setup
      @account.features.major_incident.destroy
      @account.ticket_fields.where('name LIKE ?', '%major_incident_type%').destroy_all
      @account.ticket_fields.where('name LIKE ?', '%business_impact%').destroy_all
      @account.ticket_fields.where('name LIKE ?', '%impacted_locations%').destroy_all
      @account.ticket_fields.where('name LIKE ?', '%no_of_customers_impacted%').destroy_all
      @account.sections.where(label: ['Major incident fields', 'Major incident default fields']).destroy_all

      ticket_type_field = @account.ticket_fields.find_by(field_type: 'default_ticket_type')
      mi_picklist_value = ticket_type_field.picklist_values.find_by(value: TicketConstants::MAJOR_INCIDENT)
      mi_picklist_value.destroy if mi_picklist_value
      ticket_type_field.save
    end

    # Clearing MI fields seeded already from other specs
    before_all do
      setup

    end

    before do
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
        @account.features.major_incident.create
      end
    end

    context 'when MI feature is available' do
      it 'should not receive section and ticket cleanup' do
        subject.call
        allow_any_instance_of(described_class).to receive(:delete_mi_section_and_fields).and_return(false)
        allow_any_instance_of(described_class).to receive(:hard_delete_mi_tickets_from_account).and_return(false)
        @account.features.major_incident.destroy
      end
    end

    context 'when MI feature is unavailable' do
      before { @account.features.major_incident.destroy }

      it 'should receive section and ticket cleanup if feature is not available' do
        allow_any_instance_of(described_class).to receive(:delete_mi_section_and_fields).and_return(true)
        allow_any_instance_of(described_class).to receive(:hard_delete_mi_tickets_from_account).and_return(true)
        subject.call
      end
    end

  end
end
