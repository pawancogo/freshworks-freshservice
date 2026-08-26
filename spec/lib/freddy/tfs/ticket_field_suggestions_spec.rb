# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::Tfs::TicketFieldSuggestions, type: :unit do
  let(:account) { instance_double(Account, id: 99) }
  let(:schema_less) { instance_double(Helpdesk::SchemaLessTicket) }
  let(:ticket) do
    instance_double(
      Helpdesk::Ticket,
      ml_tfs_attributes: ml_attrs,
      schema_less_ticket: schema_less
    )
  end
  let(:ml_attrs) { { 'fields' => { 'priority' => '1' }, 'show_predicted' => true } }.deep_dup

  subject(:result) { described_class.new(ticket: ticket, account: account).call }

  before do
    allow(schema_less).to receive(:update_columns)
  end

  describe '#enabled_field_names' do
    let(:service) { described_class.new(ticket: ticket, account: account) }

    it 'returns string field names from account config' do
      allow(Config).to receive(:ml_tfs_config).and_return(fields: %i[priority urgency])

      expect(service.send(:enabled_field_names)).to eq(%w[priority urgency])
    end

    it 'returns an empty array when config fields are nil' do
      allow(Config).to receive(:ml_tfs_config).and_return(fields: nil)

      expect(service.send(:enabled_field_names)).to eq([])
    end

    it 'returns an empty array when ml_tfs_config is nil' do
      allow(Config).to receive(:ml_tfs_config).and_return(nil)

      expect(service.send(:enabled_field_names)).to eq([])
    end

    it 'memoizes the result on subsequent calls' do
      allow(Config).to receive(:ml_tfs_config).and_return(fields: %w[priority])

      first = service.send(:enabled_field_names)
      second = service.send(:enabled_field_names)

      expect(first).to eq(%w[priority])
      expect(second).to equal(first)
    end

    it 'is evaluated through #call when filtering cached fields' do
      allow(Config).to receive(:ml_tfs_config).and_return(fields: %w[priority impact])

      attrs = {
        'fields' => { 'priority' => '1', 'impact' => '2', 'group_id' => '99' },
        'show_predicted' => true
      }
      ticket_d = instance_double(Helpdesk::Ticket, ml_tfs_attributes: attrs, schema_less_ticket: schema_less)

      out = described_class.new(ticket: ticket_d, account: account).call

      expect(out[:fields]).to eq('priority' => '1', 'impact' => '2')
    end
  end

  describe '#predictions_present?' do
    it 'returns true when cache contains every enabled field' do
      allow(Config).to receive(:ml_tfs_config).and_return(fields: %w[priority urgency])

      attrs = { 'fields' => { 'priority' => '1', 'urgency' => '2' }, 'show_predicted' => true }
      ticket_d = instance_double(Helpdesk::Ticket, ml_tfs_attributes: attrs, schema_less_ticket: schema_less)
      service = described_class.new(ticket: ticket_d, account: account)

      expect(service.send(:predictions_present?)).to be(true)
    end

    it 'returns false when cache is missing an enabled field' do
      allow(Config).to receive(:ml_tfs_config).and_return(fields: %w[priority urgency])

      attrs = { 'fields' => { 'priority' => '1' }, 'show_predicted' => true }
      ticket_d = instance_double(Helpdesk::Ticket, ml_tfs_attributes: attrs, schema_less_ticket: schema_less)
      service = described_class.new(ticket: ticket_d, account: account)

      expect(service.send(:predictions_present?)).to be(false)
    end
  end

  describe '#fetch_and_update_predictions!' do
    it 'persists predictions to schema_less_ticket and returns merged attrs' do
      allow(Config).to receive(:ml_tfs_config).and_return(fields: %w[priority])

      predict_double = instance_double(Freddy::Tfs::Predict, call: { 'priority' => '2' })
      allow(Freddy::Tfs::Predict).to receive(:new).with(ticket: ticket, account: account).and_return(predict_double)

      service = described_class.new(ticket: ticket, account: account)
      fetched = service.send(:fetch_and_update_predictions!)

      expect(fetched[:fields]).to eq('priority' => '2')
      expect(fetched[:show_predicted]).to be(true)
      expect(schema_less).to have_received(:update_columns).with(
        text_tc04: hash_including(
          'fields' => { 'priority' => '2' },
          'show_predicted' => true
        )
      )
    end
  end

  describe '#call' do
    it 'returns empty fields when toggle_prediction is set' do
      attrs = ml_attrs.merge('toggle_prediction' => true, 'fields' => { 'priority' => '1' })
      ticket_d = instance_double(Helpdesk::Ticket, ml_tfs_attributes: attrs, schema_less_ticket: schema_less)
      out = described_class.new(ticket: ticket_d, account: account).call
      expect(out[:fields]).to eq({})
    end

    it 'returns empty fields when enabled fields are blank' do
      allow(Config).to receive(:ml_tfs_config).and_return({ fields: [], trained_data: [] })
      expect(result[:fields]).to eq({})
    end

    it 'returns empty fields when show_predicted is false' do
      attrs = ml_attrs.merge('show_predicted' => false, 'fields' => { 'priority' => '1' })
      ticket_d = instance_double(Helpdesk::Ticket, ml_tfs_attributes: attrs, schema_less_ticket: schema_less)
      out = described_class.new(ticket: ticket_d, account: account).call
      expect(out[:fields]).to eq({})
    end

    it 'does not call Predict when trained_data has no model_trained rows' do
      allow(Config).to receive(:ml_tfs_config).and_return(
        {
          fields: %w[priority],
          trained_data: [
            { 'name' => 'priority', 'model_trained' => false }
          ]
        }
      )

      expect(Freddy::Tfs::Predict).not_to receive(:new)

      expect(result[:fields]).to eq('priority' => '1')
    end

    it 'fetches predict when enabled fields are missing from cache' do
      allow(Config).to receive(:ml_tfs_config).and_return(
        {
          fields: %w[priority urgency],
          trained_data: [
            { 'name' => 'priority', 'model_trained' => true },
            { 'name' => 'urgency', 'model_trained' => true }
          ]
        }
      )

      predict_double = instance_double(
        Freddy::Tfs::Predict,
        call: { 'priority' => '9' }
      )

      expect(Freddy::Tfs::Predict)
        .to receive(:new)
        .with(ticket: ticket, account: account)
        .and_return(predict_double)

      expect(schema_less).to receive(:update_columns)

      expect(result[:fields]['priority']).to eq('9')
    end

    it 'returns all enabled fields from predict' do
      allow(Config).to receive(:ml_tfs_config).and_return(
        {
          fields: %w[priority urgency impact],
          trained_data: [{ 'name' => 'urgency', 'model_trained' => true }]
        }
      )

      attrs = { 'fields' => {}, 'show_predicted' => true }
      ticket_d = instance_double(
        Helpdesk::Ticket,
        ml_tfs_attributes: attrs,
        schema_less_ticket: schema_less
      )

      predict_double = instance_double(
        Freddy::Tfs::Predict,
        call: { 'priority' => '3', 'urgency' => '2', 'impact' => '1' }
      )

      expect(Freddy::Tfs::Predict)
        .to receive(:new)
        .with(ticket: ticket_d, account: account)
        .and_return(predict_double)

      out = described_class.new(ticket: ticket_d, account: account).call

      expect(out[:fields]).to eq('priority' => '3', 'urgency' => '2', 'impact' => '1')
    end

    it 'calls Predict and persists when cache is incomplete' do
      allow(Config).to receive(:ml_tfs_config).and_return(
        {
          fields: %w[priority urgency],
          trained_data: [
            { 'name' => 'priority', 'model_trained' => true },
            { 'name' => 'urgency', 'model_trained' => true }
          ]
        }
      )

      predict_double = instance_double(
        Freddy::Tfs::Predict,
        call: { 'priority' => '3', 'urgency' => '2' }
      )

      expect(Freddy::Tfs::Predict)
        .to receive(:new)
        .with(ticket: ticket, account: account)
        .and_return(predict_double)

      expect(schema_less).to receive(:update_columns).with(
        text_tc04: hash_including(
          'fields' => { 'priority' => '3', 'urgency' => '2' },
          'show_predicted' => true
        )
      )

      expect(result[:fields]).to eq('priority' => '3', 'urgency' => '2')
    end

    it 'returns all enabled cached fields after toggle is turned back on' do
      allow(Config).to receive(:ml_tfs_config).and_return(
        {
          fields: %w[priority urgency impact group_id category sub_category item_category],
          trained_data: [{ 'name' => 'urgency', 'model_trained' => true }]
        }
      )

      cached_fields = {
        'priority' => '2',
        'urgency' => '3',
        'impact' => '3',
        'group_id' => '26819',
        'category' => 'IT Services',
        'sub_category' => 'Partner Onboarding',
        'item_category' => 'Partner Application Access'
      }

      attrs = { 'fields' => cached_fields, 'show_predicted' => true }
      ticket_d = instance_double(
        Helpdesk::Ticket,
        ml_tfs_attributes: attrs,
        schema_less_ticket: schema_less
      )

      expect(Freddy::Tfs::Predict).not_to receive(:new)

      out = described_class.new(ticket: ticket_d, account: account).call

      expect(out[:fields]).to eq(cached_fields)
    end

    it 'returns enabled cached category fields when cache is complete' do
      allow(Config).to receive(:ml_tfs_config).and_return(
        {
          fields: %w[category sub_category item_category],
          trained_data: [
            { 'name' => 'category', 'model_trained' => true }
          ]
        }
      )

      nested_cache = {
        'fields' => {
          'category' => 'Hardware',
          'sub_category' => 'Computer',
          'item_category' => 'Laptop'
        },
        'show_predicted' => true
      }

      ticket_d = instance_double(
        Helpdesk::Ticket,
        ml_tfs_attributes: nested_cache,
        schema_less_ticket: schema_less
      )

      expect(Freddy::Tfs::Predict).not_to receive(:new)

      out = described_class.new(ticket: ticket_d, account: account).call

      expect(out[:fields]).to eq(
        'category' => 'Hardware',
        'sub_category' => 'Computer',
        'item_category' => 'Laptop'
      )
    end
  end
end
