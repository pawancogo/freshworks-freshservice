# frozen_string_literal: true

RSpec.describe AccountBlueprint, '.build_feature_names', type: :unit do
  let(:account) { Account.current }

  before do
    account.reset_feature_from_cache_variable
  end

  let(:result) { described_class.build_feature_names(account) }

  it 'returns an array of feature names' do
    expect(result).to be_an(Array)
  end

  it 'always includes non-gated features' do
    expect(result).to include(*AccountFeatures::API_NON_GATED_FEATURES)
  end

  context 'when all required features are enabled' do
    before do
      allow(account).to receive(:feature_from_cache).and_return({ itil_modules: true, custom_roles: true })
    end

    it 'includes gated features' do
      expect(result).to include('problem', 'agent_role')
    end
  end

  context 'when required features are missing' do
    before do
      allow(account).to receive(:feature_from_cache).and_return({})
    end

    it 'excludes gated features' do
      gated = AccountFeatures::API_GATED_FEATURE_MAPPING.keys
      expect(result & gated).to be_empty
    end
  end

  context 'when only partial gates are satisfied' do
    before do
      allow(account).to receive(:feature_from_cache).and_return({ contract: true })
    end

    it 'excludes multi-gate features' do
      expect(result).not_to include('contract')
    end
  end

  context 'when all gates are satisfied' do
    before do
      allow(account).to receive(:feature_from_cache).and_return({ contract: true, cmdb: true })
    end

    it 'includes multi-gate features' do
      expect(result).to include('contract')
    end
  end
end

RSpec.describe AccountFeatures, 'API feature mapping completeness', type: :unit do
  let(:all_features)  { AccountFeatures::ALL_ACCOUNT_FEATURES.map(&:to_sym).uniq }
  let(:gate_symbols)  { AccountFeatures::API_GATED_FEATURE_MAPPING.values.flatten.uniq }
  let(:ignored)       { AccountFeatures::IGNORE_FEATURES }
  let(:non_gated)     { AccountFeatures::API_NON_GATED_FEATURES }
  let(:gated_keys)    { AccountFeatures::API_GATED_FEATURE_MAPPING.keys }

  it 'every feature in ALL_ACCOUNT_FEATURES is in API_GATED_FEATURE_MAPPING gates or IGNORE_FEATURES' do
    accounted = (gate_symbols + ignored).uniq
    unaccounted = all_features - accounted
    expect(unaccounted).to be_empty,
      "Feature(s) #{unaccounted.inspect} are in ALL_ACCOUNT_FEATURES but NOT accounted for.\n" \
      "For each, either:\n" \
      "  - Add to API_GATED_FEATURE_MAPPING values (if it gates a public API endpoint)\n" \
      "  - Add to IGNORE_FEATURES (if no public /api/v2/ endpoint exists)\n" \
      'in lib/account_features.rb'
  end

  it 'IGNORE_FEATURES contains only features that exist in ALL_ACCOUNT_FEATURES' do
    stale = ignored - all_features
    expect(stale).to be_empty,
      "IGNORE_FEATURES contains #{stale.inspect} which are NOT in ALL_ACCOUNT_FEATURES.\n" \
      'Remove them from IGNORE_FEATURES in lib/account_features.rb'
  end

  it 'no feature appears in both API_GATED_FEATURE_MAPPING gates and IGNORE_FEATURES' do
    overlap = gate_symbols & ignored
    expect(overlap).to be_empty,
      "Feature(s) #{overlap.inspect} appear in BOTH API_GATED_FEATURE_MAPPING gates and IGNORE_FEATURES.\n" \
      'A feature cannot both gate an API and be ignored. Remove it from one in lib/account_features.rb'
  end

  it 'a feature does not appear in both API_NON_GATED_FEATURES and API_GATED_FEATURE_MAPPING' do
    overlap = non_gated & gated_keys
    expect(overlap).to be_empty,
      "Feature(s) #{overlap.inspect} appear in BOTH API_NON_GATED_FEATURES and API_GATED_FEATURE_MAPPING.\n" \
      'A feature cannot be both always-available and gated. Remove it from one in lib/account_features.rb'
  end

  it 'every gate symbol in API_GATED_FEATURE_MAPPING exists in ALL_ACCOUNT_FEATURES' do
    invalid = {}
    AccountFeatures::API_GATED_FEATURE_MAPPING.each do |feature, gates|
      bad_gates = gates.reject { |g| all_features.include?(g) }
      invalid[feature] = bad_gates if bad_gates.any?
    end
    expect(invalid).to be_empty,
      "API_GATED_FEATURE_MAPPING contains invalid gate symbols:\n" \
      "#{invalid.map { |f, gs| "  #{f} => #{gs.inspect}" }.join("\n")}\n" \
      'Ensure each gate symbol exists in PLANS_AND_FEATURES or SELECTABLE_FEATURES in lib/account_features.rb'
  end
end
