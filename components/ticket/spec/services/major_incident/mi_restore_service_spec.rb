# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe MajorIncident::MiRestoreService, type: :worker do
  include TicketHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerHelper
  include Import::CustomField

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

  before do
    @account = Account.includes(:features, :workspaces).find(@account.id)
    allow(SeedFu::PopulateSeed).to receive(:populate)
  end

  before_all do
    setup

  end

  describe '#enqueue_restore_worker' do
    it '#restore_mi_tickets restores major incident tickets' do
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
      allow_any_instance_of(Workspace).to receive(:ticket_fields_from_cache).and_return(@account.ticket_fields)
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
        @account.features.major_incident.create
      end
      @current_version = DataVersion::Account.version_for(account_id: @account.id, entity: Helpdesk::TicketField.name)
      Current::MajorIncident.mim_event!
      mi_ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
      mi_ticket.deleted = false && mi_ticket.save!
      MajorIncident::MiDowngradeService.call
      mi_tickets_post_restore = Account.current.tickets.where(ticket_type: TicketConstants::MAJOR_INCIDENT, deleted: false)
      expect(mi_tickets_post_restore.count).to be_zero

      described_class.new.call
      expect(BaseRedis.get_key(Redis::RedisKeys.key(:major_incident_retention_ticket_ids, @account.id))).to be_nil
      mi_tickets_post_restore = Account.current.tickets.where(ticket_type: TicketConstants::MAJOR_INCIDENT, deleted: false)
      expect(mi_tickets_post_restore.count).to_not be_zero
    end

    it '#retrieve_retention_ticket_ids does not restore when retention ticket IDs are blank' do
      BaseRedis.remove_key(Redis::RedisKeys.key(:major_incident_retention_ticket_ids, account.id))
      # Expect no restoration when retention ticket IDs are blank
      expect_any_instance_of(MajorIncident::MiRestoreService).not_to receive(:restore_mi_tickets)

      # Perform the worker's job with empty retention ticket IDs
      described_class.new.call
    end
  end
end
