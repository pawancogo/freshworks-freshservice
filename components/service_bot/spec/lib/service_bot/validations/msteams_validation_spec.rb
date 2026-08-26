# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::Validators::MsteamsValidation do
  describe '#validations' do

    context 'when notificaiton is updated' do
      context 'when notification field value is boolean' do
        it 'sends the validation passed' do
          allow_any_instance_of(ServiceBot::Validators::MsteamsValidation).to receive(:installed_app).and_return(double(present?: true))
          response = described_class.new({agent_updated: true})
          expect(response).to be_valid
        end
      end

      context 'when notification type is not boolean' do
        it 'sends the validation failed' do
          response = described_class.new({agent_updated: rand(1..100)})
          expect(response).not_to be_valid
          expect(response.errors).to be_of_kind(:agent_updated, :datatype_mismatch)
        end
      end
    end

    context 'when channel whitelist group is updated' do
      context 'when whtelist group filed value is in array' do
        it 'sends the validation passed' do
          allow_any_instance_of(ServiceBot::Validators::MsteamsValidation).to receive(:installed_app).and_return(double(present?: true))
          response = described_class.new({existing_whitelist_groups: [rand(1..100)], new_whitelist_groups: [rand(1..100), rand(1..100)]})
          expect(response).to be_valid
        end
      end

      context 'when whtelist group filed value is not in array' do
        it 'sends the validation failed' do
          response = described_class.new({existing_whitelist_groups: nil, new_whitelist_groups: true})
          expect(response).not_to be_valid
          expect(response.errors).to be_of_kind(:existing_whitelist_groups, :datatype_mismatch)
          expect(response.errors).to be_of_kind(:new_whitelist_groups, :datatype_mismatch)
        end
      end
    end

    context 'when validating testing group user limit' do
      it 'is valid when users count is within limit' do
        validator = described_class.new(
          testing_group: ActiveSupport::HashWithIndifferentAccess.new('users' => Array.new(20, 'user'))
        )
        allow_any_instance_of(ServiceBot::Validators::MsteamsValidation).to receive(:installed_app).and_return(double(present?: true))
        expect(validator).to be_valid
        expect(validator.errors[:testing_group_users]).to be_empty
      end

      it 'adds an error when users exceed MAX_TESTING_GROUP_USERS using symbol key' do
        allow_any_instance_of(ServiceBot::Validators::MsteamsValidation).to receive(:installed_app).and_return(double(present?: true))
        validator = described_class.new(
          testing_group: ActiveSupport::HashWithIndifferentAccess.new('users' => Array.new(21, 'user'))
        )
        expect(validator).not_to be_valid
        expect(validator.errors[:testing_group_users]).not_to be_empty
      end
    end
  end
end
