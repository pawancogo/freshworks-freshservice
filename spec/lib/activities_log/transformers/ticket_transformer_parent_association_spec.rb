# frozen_string_literal: true
# Extracted from ticket_transformer_spec.rb (parent association activity) to keep main file under time threshold.
require 'spec_helper'
require './spec/lib/activities_log/transformers/ticket_activities_helper.rb'

describe ActivitiesLog::Transformers::TicketTransformer, type: :unit do
  include ActivitiesLog::Transformers::TicketActivitiesHelper
  include GroupHelper
  include TicketHelper
  include WorkspaceHelper
  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  # Full transform pipeline tests using id: -1 (empty link) to avoid route helper dependency
  context 'parent association activity (association_direction) via full transform' do
    it 'Minor_Ticket with association_direction uses added_as_parent_from_child message' do
      allow(Account.current).to receive(:itsm_parent_association?).and_return(true)
      content = {
        actor: { id: 230, name: "jony", type: 0 }, timestamp: 1678785891965, object: { type: "ticket", id: 151 }, account_id: "1",
        content: {
          actor_name: "jony",
          changes: {
            attached_association: [{ id: -1, name: "Child subject", type: "Minor_Ticket", association_direction: "parent_added_to_child" }],
            minor_ticket_properties: { id: -1, name: "Child subject" }
          },
          system_changes: []
        },
        action: "ticket_update"
      }.deep_symbolize_keys
      test_instance = ActivitiesLog::Transformers::TicketTransformer.new
      result = test_instance.ticket('create', content)
      expect(result[:content]).to include('as parent from child')
    end

    it 'Major_Ticket with association_direction uses parent_ticket_added message' do
      allow(Account.current).to receive(:itsm_parent_association?).and_return(true)
      content = {
        actor: { id: 230, name: "jony", type: 0 }, timestamp: 1678785891965, object: { type: "ticket", id: 151 }, account_id: "1",
        content: {
          actor_name: "jony",
          changes: {
            attached_association: [{ id: -1, name: "Parent subject", type: "Major_Ticket", association_direction: "parent_added_to_child" }],
            major_ticket_properties: { id: -1, name: "Parent subject" }
          },
          system_changes: []
        },
        action: "ticket_update"
      }.deep_symbolize_keys
      test_instance = ActivitiesLog::Transformers::TicketTransformer.new
      result = test_instance.ticket('create', content)
      expect(result[:content]).to include('added parent')
    end
  end

  context 'get_ticket_associated_activity (id: -1 to bypass generate_link)' do
    it 'Minor_Ticket attached with parent_added_to_child and itsm_parent_association? (line 1294)' do
      allow(Account.current).to receive(:itsm_parent_association?).and_return(true)
      activity_changes = { id: -1, name: "Child", type: "Minor_Ticket", association_direction: "parent_added_to_child" }
      transformer = ActivitiesLog::Transformers::TicketTransformer.new
      result = transformer.send(:get_ticket_associated_activity, activity_changes, :attached_association)
      expect(result).to include('as parent from child')
    end

    it 'Minor_Ticket detached with parent_added_to_child and itsm_parent_association?' do
      allow(Account.current).to receive(:itsm_parent_association?).and_return(true)
      activity_changes = { id: -1, name: "Child", type: "Minor_Ticket", association_direction: "parent_added_to_child" }
      transformer = ActivitiesLog::Transformers::TicketTransformer.new
      result = transformer.send(:get_ticket_associated_activity, activity_changes, :detached)
      expect(result).to include('removed association from child')
    end

    it 'Minor_Ticket without itsm_parent_association? falls back to standard message' do
      allow(Account.current).to receive(:itsm_parent_association?).and_return(false)
      activity_changes = { id: -1, name: "Child", type: "Minor_Ticket", association_direction: "parent_added_to_child" }
      transformer = ActivitiesLog::Transformers::TicketTransformer.new
      result = transformer.send(:get_ticket_associated_activity, activity_changes, :attached_association)
      expect(result).not_to include('as parent from child')
      expect(result).to be_present
    end

    it 'Major_Ticket attached with parent_added_to_child and itsm_parent_association?' do
      allow(Account.current).to receive(:itsm_parent_association?).and_return(true)
      activity_changes = { id: -1, name: "Parent", type: "Major_Ticket", association_direction: "parent_added_to_child" }
      transformer = ActivitiesLog::Transformers::TicketTransformer.new
      result = transformer.send(:get_ticket_associated_activity, activity_changes, :attached_association)
      expect(result).to include('added parent')
    end

    it 'Major_Ticket detached with parent_added_to_child and itsm_parent_association?' do
      allow(Account.current).to receive(:itsm_parent_association?).and_return(true)
      activity_changes = { id: -1, name: "Parent", type: "Major_Ticket", association_direction: "parent_added_to_child" }
      transformer = ActivitiesLog::Transformers::TicketTransformer.new
      result = transformer.send(:get_ticket_associated_activity, activity_changes, :detached)
      expect(result).to include('removed parent')
    end

    it 'Major_Ticket without itsm_parent_association? falls back to standard message' do
      allow(Account.current).to receive(:itsm_parent_association?).and_return(false)
      activity_changes = { id: -1, name: "Parent", type: "Major_Ticket", association_direction: "parent_added_to_child" }
      transformer = ActivitiesLog::Transformers::TicketTransformer.new
      result = transformer.send(:get_ticket_associated_activity, activity_changes, :attached_association)
      expect(result).not_to include('added parent')
      expect(result).to be_present
    end
  end
end
