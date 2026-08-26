# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Ticket::TicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include JsonPattern
  include TicketHelper
  include TestCaseMethods
  include ControllerTestHelper
  include Ticket::TicketsTestHelper
  include Ticket::TicketFieldsTestHelper
  include Ticket::TicketFieldsSpecHelper
  include Ticket::TicketsPrivateApiHelper

  describe '#Ticket actions' do
    context 'tfs category related cases' do
      # Unit-level coverage for the cached-suggestion validation logic. We exercise the
      # private methods directly to avoid the shard/connection ordering issues that the
      # surrounding controller-style TFS specs are sensitive to (see other tests in this
      # context that hit the field_suggestion endpoint via `get`).
      describe '#validate_suggested_category_fields' do
        let(:mock_category_choices) do
          {
            'Hardware' => {
              'Computer' => %w(Laptop Desktop),
              'Phone' => [],
              'Printer' => %w(Inkjet Laser)
            },
            'Software' => {
              'Office' => ['Word']
            }
          }
        end

        let(:cached_suggestion) do
          { 'category' => 'Hardware', 'sub_category' => 'Computer', 'item_category' => 'Laptop' }
        end

        before do
          # Memoised inside category_choices so setting the ivar bypasses the picklist DB lookup.
          controller.instance_variable_set(:@category_choices, mock_category_choices)
        end

        def stub_ticket_state(category: nil, sub_category: nil)
          ticket_double = double('Helpdesk::Ticket', category: category, sub_category: sub_category)
          controller.instance_variable_set(:@item, ticket_double)
        end

        context 'when the suggested category is not in the picklist' do
          it 'drops category, sub_category and item_category' do
            stub_ticket_state(category: 'Hardware', sub_category: 'Computer')
            result = controller.send(:validate_suggested_category_fields,
                                     { 'category' => 'NoSuchCategory', 'sub_category' => 'Computer', 'item_category' => 'Laptop' })
            expect(result.key?('category')).to be_falsey
            expect(result.key?('sub_category')).to be_falsey
            expect(result.key?('item_category')).to be_falsey
          end
        end

        context 'sub_category validation against the ticket current category' do
          it 'drops sub_category and item_category when the ticket current category does not contain the suggested sub_category' do
            # Ticket has been moved to Software; Software does not contain a 'Computer' sub_category.
            stub_ticket_state(category: 'Software', sub_category: 'Office')
            result = controller.send(:validate_suggested_category_fields, cached_suggestion.dup)
            expect(result['category']).to eq('Hardware')
            expect(result.key?('sub_category')).to be_falsey
            expect(result.key?('item_category')).to be_falsey
          end

          it 'keeps sub_category when the ticket current category branch contains the suggested sub_category' do
            stub_ticket_state(category: 'Hardware', sub_category: 'Computer')
            result = controller.send(:validate_suggested_category_fields, cached_suggestion.dup)
            expect(result['sub_category']).to eq('Computer')
            expect(result['item_category']).to eq('Laptop')
          end

          it 'falls back to the suggested category branch when the ticket current category is blank' do
            stub_ticket_state(category: nil, sub_category: nil)
            result = controller.send(:validate_suggested_category_fields, cached_suggestion.dup)
            expect(result['category']).to eq('Hardware')
            expect(result['sub_category']).to eq('Computer')
            expect(result['item_category']).to eq('Laptop')
          end

          it 'falls back to the suggested category branch when the ticket current category is not in the picklist' do
            stub_ticket_state(category: 'NotInPicklist', sub_category: 'Computer')
            result = controller.send(:validate_suggested_category_fields, cached_suggestion.dup)
            expect(result['sub_category']).to eq('Computer')
            expect(result['item_category']).to eq('Laptop')
          end

          it 'drops sub_category and item_category when the suggested sub_category is missing from both current and suggested category branches' do
            stub_ticket_state(category: 'Hardware', sub_category: nil)
            result = controller.send(:validate_suggested_category_fields,
                                     { 'category' => 'Hardware', 'sub_category' => 'NoSuchSub', 'item_category' => 'Laptop' })
            expect(result['category']).to eq('Hardware')
            expect(result.key?('sub_category')).to be_falsey
            expect(result.key?('item_category')).to be_falsey
          end
        end

        context 'item_category validation against the ticket current sub_category' do
          it 'drops item_category when the ticket current sub_category has no item categories' do
            stub_ticket_state(category: 'Hardware', sub_category: 'Phone')
            result = controller.send(:validate_suggested_category_fields, cached_suggestion.dup)
            expect(result.key?('category')).to be_truthy
            expect(result.key?('sub_category')).to be_truthy
            expect(result.key?('item_category')).to be_falsey
          end

          it 'drops item_category when the ticket current sub_category has different item categories than the suggestion' do
            stub_ticket_state(category: 'Hardware', sub_category: 'Printer')
            result = controller.send(:validate_suggested_category_fields, cached_suggestion.dup)
            expect(result.key?('category')).to be_truthy
            expect(result.key?('sub_category')).to be_truthy
            expect(result.key?('item_category')).to be_falsey
          end

          it 'keeps item_category when the ticket current sub_category matches the suggestion' do
            stub_ticket_state(category: 'Hardware', sub_category: 'Computer')
            result = controller.send(:validate_suggested_category_fields, cached_suggestion.dup)
            expect(result['item_category']).to eq('Laptop')
          end

          it 'falls back to the suggested sub_category branch when the ticket current sub_category is blank' do
            stub_ticket_state(category: 'Hardware', sub_category: nil)
            result = controller.send(:validate_suggested_category_fields, cached_suggestion.dup)
            expect(result['item_category']).to eq('Laptop')
          end
        end
      end

      describe '#current_category_data' do
        let(:mock_category_choices) do
          {
            'Hardware' => { 'Computer' => %w(Laptop Desktop), 'Phone' => [] },
            'Software' => { 'Office' => ['Word'] }
          }
        end

        before do
          controller.instance_variable_set(:@category_choices, mock_category_choices)
        end

        def stub_ticket_category(value)
          ticket_double = double('Helpdesk::Ticket', category: value)
          controller.instance_variable_set(:@item, ticket_double)
        end

        it 'returns nil when @item.category is blank' do
          stub_ticket_category(nil)
          expect(controller.send(:current_category_data)).to be_nil
        end

        it 'returns the sub_category map for the ticket current category when present in the picklist' do
          stub_ticket_category('Hardware')
          expect(controller.send(:current_category_data)).to eq(mock_category_choices['Hardware'])
        end

        it 'returns nil when the ticket current category is not in the picklist' do
          stub_ticket_category('NotInPicklist')
          expect(controller.send(:current_category_data)).to be_nil
        end
      end

      describe '#current_subcategory_data' do
        let(:category_data) do
          { 'Computer' => %w(Laptop Desktop), 'Phone' => [], 'Printer' => %w(Inkjet Laser) }
        end

        def stub_ticket_sub_category(value)
          ticket_double = double('Helpdesk::Ticket', sub_category: value)
          controller.instance_variable_set(:@item, ticket_double)
        end

        it 'returns nil when @item.sub_category is blank' do
          stub_ticket_sub_category(nil)
          expect(controller.send(:current_subcategory_data, category_data)).to be_nil
        end

        it 'returns the item categories for the ticket current sub_category when present' do
          stub_ticket_sub_category('Computer')
          expect(controller.send(:current_subcategory_data, category_data)).to eq(%w(Laptop Desktop))
        end

        it 'returns nil when the ticket current sub_category is not under the supplied category_data' do
          stub_ticket_sub_category('Office')
          expect(controller.send(:current_subcategory_data, category_data)).to be_nil
        end

        it 'returns an empty array when the sub_category exists but has no item categories' do
          stub_ticket_sub_category('Phone')
          expect(controller.send(:current_subcategory_data, category_data)).to eq([])
        end
      end
    end
  end
end
