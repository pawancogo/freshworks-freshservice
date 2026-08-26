# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::BaseFixture, type: :model do
  before_all do
    Object.const_set('TestFixture', Class.new(Seeds::BaseFixture) do
      def seed
        Rails.logger.info "Seeding data for #{self.class.name}"
      end
    end)

    Object.const_set('TestFixtureWithoutSeed', Class.new(Seeds::BaseFixture))
  end

  after(:all) do
    Object.send(:remove_const, :TestFixture)
    Object.send(:remove_const, :TestFixtureWithoutSeed)
  end

  describe '.call' do
    it 'calls the seed method of subclass' do
      expect_any_instance_of(TestFixture).to receive(:seed).once
      TestFixture.call
    end

    it 'logs a message indicating no fixtures to seed if not overridden' do
      expect(Rails.logger).to receive(:info).with("No fixtures to seed for TestFixtureWithoutSeed")
      TestFixtureWithoutSeed.call
    end
  end

  describe '#seed' do
    it 'logs a message indicating no fixtures to seed if not overridden' do
      expect(Rails.logger).to receive(:info).with("No fixtures to seed for Seeds::BaseFixture")
      Seeds::BaseFixture.new.send(:seed)
    end

    it 'logs a custom message when overridden' do
      expect(Rails.logger).to receive(:info).with("Seeding data for TestFixture")
      TestFixture.new.send(:seed)
    end
  end

  describe '#current_account' do
    it 'returns the current account' do
      expect(TestFixture.new.send(:current_account)).to eq(@account)
    end
  end

  describe '#current_workspace' do
    it 'returns the current workspace' do
      workspace = @account.workspaces.first.make_current
      expect(TestFixture.new.send(:current_workspace)).to eq(workspace)
    end
  end

  describe '#current_user' do
    it 'returns the current user' do
      current_user = @account.users.first.make_current
      expect(TestFixture.new.send(:current_user)).to eq(current_user)
    end
  end
end
