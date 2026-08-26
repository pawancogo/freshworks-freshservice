# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Offboarding::Filter, type: :unit do
  describe '.default_views' do
    before do
      @account.reload
      @account.make_current
      @agent.make_current
    end

    it 'returns default views configs' do
      views = described_class.default_views
      expect(views).to be_an(Array)
      expect(views).not_to be_empty
      expect(views).to all(include(:id, :name, :default))
    end
  end
end
