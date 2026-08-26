# frozen_string_literal: true
require 'rails_helper'

RSpec.describe 'public/approvals/_enhance_approval_content.html.erb', type: :view do
  let(:item) do
    double(
      'Item',
      icon_url: nil,
      icon_name: 'default_icon',
      name: 'Test Item',
      is_quantity_visible?: true,
      is_cost_visible?: true,
      approver_fields: %w[field1 field2],
      requester_fields: %w[field3 field4]
    )
  end

  let(:requested_item) do
    double(
      'RequestedItem',
      item: item,
      quantity: 2,
      requested_item_cost: 123.45,
      stage: 'stage_key',
      loaned?: false,
      from_date: nil,
      from_date?: false,
      to_date: nil
    )
  end

  let(:requested_items) { [requested_item] }

  let(:current_account) do
    double(
      'Account',
      currency_symbol: '$'
    )
  end

  let(:parent) do
    double(
      'Parent',
      description_html: 'Parent description',
      config_items: [],
      config_service_items: []
    )
  end

  before do
    assign(:parent, parent)
    allow(view).to receive(:current_account).and_return(current_account)
  end

  context 'when shared fields are enabled' do
    before do
      expect(item).to receive(:approver_fields)
      render partial: 'public/approvals/enhance_approval_content', locals: { requested_items: requested_items }
    end
  end

end
