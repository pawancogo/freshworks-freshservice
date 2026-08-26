# frozen_string_literal: true
require 'rails_helper'
RSpec.describe Erm::Migrate::InstanceManagement, instance_management: true do
  describe '.execute!' do
    let(:prod_instance) { Account.current.current_instance || FactoryBot.create(:cloned_instance) }

    before do
      allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:validate_source_instance_status).and_return(true)
    end

    describe '.execute!' do
      context 'when instance management is already enabled' do
        it 'does not create a default instance' do
          allow_any_instance_of(Account).to receive(:instance_management_enabled?).and_return(true)

          expect(::InstanceManagement::ClonedInstance).not_to receive(:create_default_instance)
          described_class.execute!
          expect(Rails.logger).not_to be_nil
        end
      end

      context 'when instance management is not enabled' do
        it 'creates a default instance' do
          allow_any_instance_of(Account).to receive(:instance_management_enabled?).and_return(false)
          allow(InstanceManagement::ClonedInstance).to receive(:create_default_instance).and_return(prod_instance)
          response = described_class.execute!
          expect(response).not_to be_nil
          expect(response.class.name).to eq('InstanceManagement::ClonedInstance')
        end
      end
    end
  end
end
