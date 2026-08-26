# frozen_string_literal: true
# frozen_string_literal

shared_examples 'required_features' do |path, features|
  it "fetches required features for #{path.presence || 'default'} path" do
    expect(described_class.new(path).required_features).to match_array(features)
  end
end
