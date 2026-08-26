# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Catalog::ItemBlueprint, type: :blueprint do

  describe 'view :channel_api_fields' do
    it 'renders custom_fields using all_agent_fields' do
      result = described_class.render_as_hash(Account.current.catalog_items.active.visible.first, view: :channel_api_fields)
      expect(result[:custom_fields].as_json).to eq(Account.current.catalog_items.active.visible.first.all_agent_fields.as_json)
    end
  end
end
