# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::FixtureHandler, type: :model do
  let(:account_entity) { :account }
  let(:workspace_entity) { :workspace }
  let(:fixtures) { ['configs'] } # sample fixture
  let(:fixture_class) { double('FixtureClass', call: true) }

  before do
    allow(YAML).to receive(:safe_load).and_return('fixtures' => { account_entity.to_s => fixtures })
  end

  describe '.seed_all' do
    it 'seeds all fixtures for the specified entity' do
      allow(described_class).to receive(:all_fixtures).with(account_entity).and_return(fixtures)
      allow(described_class).to receive(:constantize_fixture_class).with(account_entity, fixtures.first).and_return(fixture_class)

      expect(fixture_class).to receive(:call).once

      described_class.seed_all(account_entity)
    end
  end

  describe '.seed' do
    it 'seeds specific fixtures for the specified entity' do
      allow(described_class).to receive(:constantize_fixture_class).with(account_entity, fixtures.first).and_return(fixture_class)

      expect(fixture_class).to receive(:call).once

      described_class.seed(account_entity, fixtures)
    end
  end

  describe '#all_fixtures' do
    it 'fetches the list of fixtures to seed from the configuration file' do
      result = described_class.send(:all_fixtures, account_entity)
      expect(result).to eq(fixtures)
    end
  end

  describe '.all_fixtures' do
    it 'returns an empty array if no fixtures are found' do
      allow(YAML).to receive(:safe_load).and_return('fixtures' => {})
      result = described_class.send(:all_fixtures, account_entity)
      expect(result).to eq([])
    end
  end

  describe '.constantize_fixture_class' do
    it 'returns the correct fixture class if it exists' do
      result = described_class.send(:constantize_fixture_class, workspace_entity, 'configs')
      expect(result).to eq(Seeds::Workspace::Itsm::Configs)
    end

    it 'returns nil if the fixture class cannot be constantized' do
      allow(described_class).to receive(:current_account).and_return(double('Account', mode: 'InvalidMode'))
      result = described_class.send(:constantize_fixture_class, :account, 'InvalidFixture')
      expect(result).to be_nil
    end
  end

  describe '#load_yaml_file' do
    it 'loads and parses a YAML file' do
      result = described_class.send(:load_yaml_file, 'config/seeds/itsm_fixtures.yml')
      expect(result).to eq('fixtures' => { account_entity.to_s => fixtures })
    end
  end

  describe '.load_yaml_file' do
    it 'raises an error if the YAML file cannot be found' do
      expect { described_class.send(:load_yaml_file, 'non_existent_file.yml') }.to raise_error(Errno::ENOENT)
    end
  end
end
