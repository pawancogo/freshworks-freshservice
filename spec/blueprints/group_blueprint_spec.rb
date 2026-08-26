# frozen_string_literal: true

require 'spec_helper'

RSpec.describe GroupBlueprint, type: :blueprint do
  describe 'view :private_api' do
    let(:group) { Account.current.groups.first }

    it 'includes members_count from cache when include param contains members_count' do
      allow(group).to receive(:members_count_from_cache).and_return(7)

      result = described_class.render_as_hash(group, view: :private_api, include: ['members_count'])

      expect(result[:members_count]).to eq(7)
      expect(group).to have_received(:members_count_from_cache)
    end

    it 'does not include members_count when include param is absent' do
      result = described_class.render_as_hash(group, view: :private_api)

      expect(result).not_to have_key(:members_count)
    end
  end
end
