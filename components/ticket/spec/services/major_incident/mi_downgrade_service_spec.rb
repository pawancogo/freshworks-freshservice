# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe MajorIncident::MiDowngradeService do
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

    let!(:it_like_workspaces) { Account.current.workspaces_from_cache.select { |ws| ws.it_like_template? && ws.visible? } }

    before do
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
      allow_any_instance_of(Workspace).to receive(:ticket_fields_from_cache).and_return(@account.ticket_fields)
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
        @account.features.major_incident.create
      end
      allow_any_instance_of(Account).to receive(:ticket_types_from_cache).and_return(@account.ticket_fields.detect { |field| field.field_type.eql?('default_ticket_type') }.picklist_values)
      @current_version = DataVersion::Account.version_for(account_id: @account.id, entity: Helpdesk::TicketField.name)
      Current::MajorIncident.mim_event!
      mi_ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, skip_user_activation_email: true)
      mi_ticket.deleted = false && mi_ticket.save!
      subject.call
    end

    describe '#delete_mi_choice_on_downgrade' do
      it 'should delete MI picklist_value' do
        picklist_values = @account.ticket_fields.find_by(field_type: 'default_ticket_type').picklist_values
        mi_picklist_value = picklist_values.find_by(value: TicketConstants::MAJOR_INCIDENT)
        expect(mi_picklist_value).to be_nil
        expect(picklist_values.detect { |tt| tt.value.eql?(TicketConstants::MAJOR_INCIDENT) }.present?).to eq(false )
      end
    end

    describe '#soft_delete_existing_mi_tickets' do
      it '#soft_delete_existing_mi_tickets' do
        mi_tickets = Account.current.tickets.where(ticket_type: TicketConstants::MAJOR_INCIDENT, deleted: false)
        expect(mi_tickets.count).to be_zero
      end

      it '#store_deleted_ticket_ids_in_redis' do
        value = BaseRedis.get_key(Redis::RedisKeys.key(:major_incident_retention_ticket_ids, @account.id))
        expect(value).to_not be_nil
        expect(JSON.parse(value)).to be_an_instance_of(Array)
        expect(JSON.parse(value)).not_to be_empty
      end
    end

    describe '#remove_seeded_views' do
      context 'when account is ESM' do
        it 'should remove MI seeded views for tickets' do
          expect(@account.ticket_filters.where(
            "data LIKE '%:data_hash: \n- condition: ticket_type\n  operator: is\n  value: Major Incident\n- condition: workspace_id\n  operator: is\n  value: %'
         AND data LIKE '%condition: spam\n  operator: is\n  value: false\n- condition: deleted\n  operator: is\n  value: false\n'")).to be_blank
        end
      end
    end

    describe '#clear_seeded_major_incident_closure_rule' do
      it 'should remove major incident closure rule for tickets' do
        it_like_workspaces.each do |workspace|
          existing_config = ::Config.ws_closure_rules_ticket_config(workspace)
          expect(existing_config[:ticket][:major_incident]).to be_nil
        end
      end
    end
  end
end
