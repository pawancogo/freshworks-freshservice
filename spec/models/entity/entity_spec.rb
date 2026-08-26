# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Entity::Entity, type: :model do
  let(:entity_name) { "#{Faker::Device.model_name.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(12)}" }
  subject(:entity) do
    described_class.create!(
      name: entity_name,
      status: :draft,
      created_by: @agent.id
    )
  end

  describe 'display_id' do
    before { @account.make_current }

    it 'assigns display_id when omitted on insert (Redis sequence)', testID: 'TC-61821944' do
      expect(entity.display_id).to be_present
      expect(entity.display_id).to be >= Entity::Constants::PRIMARY_ENTITY_DISPLAY_ID
    end
  end
end
