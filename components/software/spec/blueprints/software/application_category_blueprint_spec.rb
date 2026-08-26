# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Software::ApplicationCategoryBlueprint do

  let(:app_category) { Cmdb::ApplicationCategory.create!(name: Faker::Lorem.characters(number: 15)) }

  it 'associated_skeleton' do
    response = described_class.render_as_hash(app_category, view: :associated_skeleton)
    expect(response.keys.sort).to eq([:id, :created_at, :updated_at, :name].sort)
  end
end
