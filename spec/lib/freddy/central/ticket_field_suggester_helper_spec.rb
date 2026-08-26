# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::Central::TicketFieldSuggesterHelper, type: :unit do
  let(:push_to_central) { instance_double(Freddy::Central::PushToCentral) }

  describe '#map_tfs_field_name' do
    let(:helper) { described_class.new }

    it 'maps group_id to :group for ticket_field type' do
      expect(helper.send(:map_tfs_field_name, 'group_id', type: :ticket_field)).to eq(:group)
    end

    it 'maps group to group_id for config type' do
      expect(helper.send(:map_tfs_field_name, 'group', type: :config)).to eq('group_id')
    end

    it 'raises for invalid type' do
      expect do
        helper.send(:map_tfs_field_name, 'x', type: :invalid)
      end.to raise_error(ArgumentError, /Invalid type/)
    end
  end

  describe '#push_tfs_field_update_event' do
    let(:account) { instance_double(Account, id: 1) }
    let(:user) { instance_double(User, id: 2) }
    let(:helper) { described_class.new }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
      allow(Freddy::Central::PushToCentral).to receive(:new).with(account: account, user: user).and_return(push_to_central)
      allow(push_to_central).to receive(:dispatch_tfs_field_event)
    end

    it 'returns early when id is blank' do
      helper.push_tfs_field_update_event(id: nil, name: 'priority', field_type: 'default_priority', enabled: true)

      expect(push_to_central).not_to have_received(:dispatch_tfs_field_event)
    end

    it 'delegates to PushToCentral#dispatch_tfs_field_event' do
      helper.push_tfs_field_update_event(
        id: 10,
        name: 'priority',
        field_type: 'default_priority',
        enabled: true,
        nested_fields: nil
      )

      expect(push_to_central).to have_received(:dispatch_tfs_field_event).with(
        action: :update,
        model_properties: hash_including(id: 10, name: 'priority', field_type: 'default_priority', enabled: true)
      )
    end
  end

  describe '#push_tfs_field_destroy_events' do
    let(:account) { instance_double(Account) }
    let(:relation) { instance_double(ActiveRecord::Relation) }
    let(:helper) { described_class.new }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:ticket_fields).and_return(relation)
      allow(relation).to receive(:where).and_return(relation)
      allow(Freddy::Central::PushToCentral).to receive(:new).with(account: account).and_return(push_to_central)
      allow(push_to_central).to receive(:dispatch_tfs_field_event)
    end

    it 'returns early when removed_fields is blank' do
      expect(account).not_to receive(:ticket_fields)

      helper.push_tfs_field_destroy_events(removed_fields: [])
    end

    it 'dispatches destroy for each matching ticket field id' do
      allow(relation).to receive(:ids).and_return([101, 102])

      helper.push_tfs_field_destroy_events(removed_fields: %w[priority])

      expect(push_to_central).to have_received(:dispatch_tfs_field_event).twice
      expect(push_to_central).to have_received(:dispatch_tfs_field_event).with(
        action: :destroy,
        model_properties: { id: 101 }
      )
      expect(push_to_central).to have_received(:dispatch_tfs_field_event).with(
        action: :destroy,
        model_properties: { id: 102 }
      )
    end
  end

  describe '#cleanup_ml_tfs_after_freddy_copilot_removed' do
    let(:helper) { described_class.new }

    it 'reads eligible_fields from Config.ml_tfs_config, pushes destroys, then clears cache and destroys ml_tfs' do
      allow(Config).to receive(:ml_tfs_config).and_return({ 'eligible_fields' => %w[priority group_id] })
      allow(Config).to receive(:clear_cache_for).with(:ml_tfs)
      ml_tfs_row = instance_double(Config)
      allow(Config).to receive(:ml_tfs).and_return(ml_tfs_row)
      allow(ml_tfs_row).to receive(:destroy!)
      allow(helper).to receive(:push_tfs_field_destroy_events)

      helper.cleanup_ml_tfs_after_freddy_copilot_removed

      expect(helper).to have_received(:push_tfs_field_destroy_events).with(
        removed_fields: %w[priority group_id]
      )
      expect(ml_tfs_row).to have_received(:destroy!)
    end

    it 'still destroys ml_tfs when eligible_fields is empty' do
      allow(Config).to receive(:ml_tfs_config).and_return({ 'eligible_fields' => [] })
      allow(Config).to receive(:clear_cache_for).with(:ml_tfs)
      ml_tfs_row = instance_double(Config)
      allow(Config).to receive(:ml_tfs).and_return(ml_tfs_row)
      allow(ml_tfs_row).to receive(:destroy!)
      allow(helper).to receive(:push_tfs_field_destroy_events)

      helper.cleanup_ml_tfs_after_freddy_copilot_removed

      expect(helper).to have_received(:push_tfs_field_destroy_events).with(removed_fields: [])
      expect(ml_tfs_row).to have_received(:destroy!)
    end
  end

  describe '#allowed_fields' do
    let(:helper) { described_class.new }
    let(:account) { instance_double(Account) }
    let(:subscription) { instance_double(Subscription) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:subscription).and_return(subscription)
    end

    it 'returns pro + forest fields when forest plan' do
      allow(subscription).to receive(:valid_predictive_intelligence_forest_plan?).and_return(true)

      names = helper.send(:allowed_fields)

      expect(names).to eq(
        Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_PRO_PLAN +
          Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_FOREST_PLAN
      )
    end

    it 'returns only pro plan fields when not forest plan' do
      allow(subscription).to receive(:valid_predictive_intelligence_forest_plan?).and_return(false)

      names = helper.send(:allowed_fields)

      expect(names).to eq(Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_PRO_PLAN)
    end
  end

  describe '#sync_tfs_fields' do
    let(:helper) { described_class.new }
    let(:subscription) { instance_double(Subscription) }
    let(:account) { instance_double(Account, subscription: subscription) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(Config).to receive(:ml_tfs=)
      allow(Freddy::Central::PushToCentral).to receive(:new).with(account: account).and_return(push_to_central)
      allow(push_to_central).to receive(:dispatch_tfs_field_event)
    end

    it 'expands eligible_fields and emits field-create(disabled) for Forest fields on Pro → Ent upgrade' do
      allow(Config).to receive(:ml_tfs_config).and_return(
        { 'enabled' => false, 'fields' => %w[group_id], 'eligible_fields' => %w[group_id category], 'threshold' => 'high' }
      )
      allow(helper).to receive(:allowed_fields_with_nested).and_return(%w[group_id category priority impact urgency])
      allow(helper).to receive(:build_tfs_field_create_model_properties).and_return([{ id: 20 }])

      helper.sync_tfs_fields

      expect(Config).to have_received(:ml_tfs=).with(
        hash_including(
          'eligible_fields' => %w[group_id category priority impact urgency],
          'fields'          => %w[group_id],
          'threshold'       => 'high'
        )
      )
      expect(helper).to have_received(:build_tfs_field_create_model_properties).with(
        Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_FOREST_PLAN,
        enabled: false
      )
      expect(push_to_central).to have_received(:dispatch_tfs_field_event).with(
        action: :create,
        model_properties: { id: 20 }
      )
    end

    it 'returns early without saving config when account has no subscription' do
      allow(account).to receive(:subscription).and_return(nil)

      helper.sync_tfs_fields

      expect(Config).not_to have_received(:ml_tfs=)
      expect(push_to_central).not_to have_received(:dispatch_tfs_field_event)
    end
  end

  describe '#sync_tfs_fields (nil account guard)' do
    it 'returns early when Account.current is nil' do
      allow(Account).to receive(:current).and_return(nil)
      allow(Config).to receive(:ml_tfs=)

      described_class.new.sync_tfs_fields

      expect(Config).not_to have_received(:ml_tfs=)
    end
  end

  describe '#activate_tfs_fields (nil account guard)' do
    it 'returns early when Account.current is nil' do
      allow(Account).to receive(:current).and_return(nil)
      allow(Config).to receive(:ml_tfs=)

      described_class.new.activate_tfs_fields

      expect(Config).not_to have_received(:ml_tfs=)
    end
  end

  describe '#activate_tfs_fields' do
    let(:helper) { described_class.new }
    let(:subscription) { instance_double(Subscription) }
    let(:account) { instance_double(Account, subscription: subscription) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(Config).to receive(:ml_tfs=)
      allow(Freddy::Central::PushToCentral).to receive(:new).with(account: account).and_return(push_to_central)
      allow(push_to_central).to receive(:dispatch_tfs_field_event)
    end

    it 'sets enabled true, fills fields, and creates delta fields as enabled true' do
      allow(Config).to receive(:ml_tfs_config).and_return(
        { 'enabled' => false, 'fields' => %w[group_id], 'eligible_fields' => %w[group_id category], 'threshold' => 'high' }
      )
      allow(helper).to receive(:allowed_fields_with_nested).and_return(%w[group_id category])
      allow(helper).to receive(:allowed_fields).and_return(%w[group_id category])
      allow(helper).to receive(:build_tfs_field_create_model_properties).and_return([{ id: 11 }])

      helper.activate_tfs_fields

      expect(Config).to have_received(:ml_tfs=).with(
        hash_including(
          'enabled' => true,
          'eligible_fields' => %w[group_id category],
          'fields' => %w[group_id category],
          'threshold' => 'high'
        )
      )
      expect(helper).to have_received(:build_tfs_field_create_model_properties).with(%w[category], enabled: true)
      expect(push_to_central).to have_received(:dispatch_tfs_field_event).with(
        action: :create,
        model_properties: { id: 11 }
      )
    end
  end

  describe '#map_tfs_field_name config type non-group' do
    let(:helper) { described_class.new }

    it 'returns the field name unchanged for non-group config fields' do
      expect(helper.send(:map_tfs_field_name, 'priority', type: :config)).to eq('priority')
      expect(helper.send(:map_tfs_field_name, 'category', type: :config)).to eq('category')
    end
  end

  describe '#merge_nested_field_names' do
    let(:helper) { described_class.new }
    let(:account) { instance_double(Account) }
    let(:ticket_fields_relation) { instance_double(ActiveRecord::Relation) }
    let(:nested1) { instance_double('NestedTicketField', name: 'sub_category') }
    let(:tf) { instance_double('TicketField', name: :category, nested_ticket_fields: [nested1]) }

    before { allow(Account).to receive(:current).and_return(account) }

    it 'returns field config names plus nested field names' do
      allow(account).to receive(:ticket_fields).and_return(ticket_fields_relation)
      allow(ticket_fields_relation).to receive(:where).and_return(ticket_fields_relation)
      allow(ticket_fields_relation).to receive(:includes).and_return([tf])

      result = helper.send(:merge_nested_field_names, %w[category])

      expect(result).to include('category', 'sub_category')
    end

    it 'maps group to group_id in config type' do
      group_tf = instance_double('TicketField', name: :group, nested_ticket_fields: [])
      allow(account).to receive(:ticket_fields).and_return(ticket_fields_relation)
      allow(ticket_fields_relation).to receive(:where).and_return(ticket_fields_relation)
      allow(ticket_fields_relation).to receive(:includes).and_return([group_tf])

      result = helper.send(:merge_nested_field_names, %w[group_id])

      expect(result).to include('group_id')
    end
  end

  describe '#build_tfs_field_create_model_properties' do
    let(:helper) { described_class.new }
    let(:account) { instance_double(Account) }
    let(:relation) { instance_double(ActiveRecord::Relation) }

    before { allow(Account).to receive(:current).and_return(account) }

    it 'returns [] when fields is blank' do
      expect(helper.send(:build_tfs_field_create_model_properties, [])).to eq([])
      expect(helper.send(:build_tfs_field_create_model_properties, nil)).to eq([])
    end

    it 'builds model properties for each matching ticket field' do
      tf = instance_double('TicketField',
        id: 7, name: :priority, field_type: 'default_priority',
        nested_ticket_fields: []
      )
      allow(account).to receive(:ticket_fields).and_return(relation)
      allow(relation).to receive(:where).and_return(relation)
      allow(relation).to receive(:includes).and_return([tf])

      result = helper.send(:build_tfs_field_create_model_properties, %w[priority], enabled: true)

      expect(result).to eq([{ id: 7, name: 'priority', field_type: 'default_priority', enabled: true }])
    end
  end

  describe '#allowed_fields_with_nested' do
    let(:helper) { described_class.new }
    let(:account) { instance_double(Account) }
    let(:subscription) { instance_double(Subscription) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:subscription).and_return(subscription)
      allow(subscription).to receive(:valid_predictive_intelligence_forest_plan?).and_return(false)
    end

    it 'delegates to merge_nested_field_names with allowed_fields' do
      allow(helper).to receive(:merge_nested_field_names).and_return(%w[group_id category])

      result = helper.send(:allowed_fields_with_nested)

      expect(helper).to have_received(:merge_nested_field_names).with(
        Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_PRO_PLAN
      )
      expect(result).to eq(%w[group_id category])
    end
  end

  describe '#current_eligible_fields' do
    let(:helper) { described_class.new }

    before { allow(Account).to receive(:current).and_return(nil) }

    it 'returns empty array when config has no eligible_fields' do
      allow(Config).to receive(:ml_tfs_config).and_return(nil)

      expect(helper.send(:current_eligible_fields)).to eq([])
    end

    it 'returns the eligible_fields from config as strings' do
      allow(Config).to receive(:ml_tfs_config).and_return({ 'eligible_fields' => %w[group_id priority] })

      expect(helper.send(:current_eligible_fields)).to eq(%w[group_id priority])
    end
  end

  describe '#dispatch_tfs_field_create_events' do
    let(:helper) { described_class.new }

    before do
      allow(Account).to receive(:current).and_return(nil)
      allow(Freddy::Central::PushToCentral).to receive(:new).and_return(push_to_central)
      allow(push_to_central).to receive(:dispatch_tfs_field_event)
    end

    it 'returns early without dispatching when fields is blank' do
      helper.send(:dispatch_tfs_field_create_events, [], enabled: true)

      expect(push_to_central).not_to have_received(:dispatch_tfs_field_event)
    end
  end

  describe '#build_model_properties with nested fields' do
    let(:helper) { described_class.new }

    it 'includes nested_fields in props when nested_fields are present' do
      nested = instance_double('NestedTicketField', id: 55, name: 'sub_category', level: 2, ticket_field_id: 10)

      result = helper.send(:build_model_properties,
        id: 10, name: 'category', field_type: 'default_category',
        enabled: true, nested_fields: [nested]
      )

      expect(result[:nested_fields]).to eq([
        { id: 55, name: 'sub_category', level: 2, ticket_field_id: 10 }
      ])
    end

    it 'omits nested_fields key when nested_fields is nil' do
      result = helper.send(:build_model_properties,
        id: 10, name: 'category', field_type: 'default_category',
        enabled: true, nested_fields: nil
      )

      expect(result).not_to have_key(:nested_fields)
    end
  end
end
