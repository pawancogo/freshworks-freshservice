# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FreshserviceSdk::Msp::Model::Validations, type: :unit do
  include WorkspacesHelper
  let(:sample) { sample_validator.new }

  describe '#validations for account' do
    let(:sample_validator) do
      Class.new do
        include ActiveModel::Validations
        include FreshserviceSdk::Msp::Model::Validations

        attr_accessor :name

        validates_for_account :name, format: { with: /\Aitsm\z/ }, mode: :itsm
        validates_for_account :name, format: { with: /\Amsp\z/ }, mode: :msp
      end
    end

    context 'when mode is itsm' do
      it 'validates successfully' do
        sample.name = 'itsm'
        expect(sample).to be_valid
      end

      it 'does not validate successfully' do
        sample.name = 'msp'
        expect(sample).to be_invalid
      end
    end

    context 'when mode is msp', account_mode: :msp do
      it 'validates successfully' do
        sample.name = 'msp'
        expect(sample).to be_valid
      end

      it 'does not validate successfully' do
        sample.name = 'itsm'
        expect(sample).to be_invalid
      end
    end
  end

  describe '#validations for workspace' do
    let(:workspace) do
      create_workspace
    end

    let(:sample_validator) do
      Class.new do
        include ActiveModel::Validations
        include FreshserviceSdk::Msp::Model::Validations

        attr_accessor :name

        validates_for_workspace :name, format: { with: /\Aworkspace\z/ }, strategy: :workspace
        validates_for_workspace :name, format: { with: /\Aclient\z/ }, strategy: :client
      end
    end

    context 'when strategy is not set' do
      it 'validates successfully' do
        sample.name = 'random'
        expect(sample).to be_valid
      end
    end

    context 'when strategy is workspace' do
      before do
        workspace.create_workspace_strategy(strategy_type: :workspace, meta_data: {})
      end

      it 'validates successfully' do
        sample.name = 'workspace'
        expect(sample).to be_valid
      end

      it 'does not validate successfully' do
        sample.name = 'client'
        expect(sample).to be_invalid
      end
    end

    context 'when strategy is client' do
      before do
        workspace.create_workspace_strategy(strategy_type: :client, meta_data: {})
      end

      it 'validates successfully' do
        sample.name = 'client'
        expect(sample).to be_valid
      end

      it 'does not validate successfully' do
        sample.name = 'workspace'
        expect(sample).to be_invalid
      end
    end
  end

  describe '#additional options' do
    context 'when if condition is set' do
      let(:sample_validator) do
        Class.new do
          include ActiveModel::Validations
          include FreshserviceSdk::Msp::Model::Validations

          attr_accessor :name, :active

          validates_for_account :name, format: { with: /\Aitsm\z/ }, mode: :itsm, if: :active?

          def active?
            active
          end
        end
      end

      it 'skips validation' do
        sample.name = 'random'
        sample.active = false
        expect(sample).to be_valid
      end

      it 'validates' do
        sample.name = 'itsm'
        sample.active = true
        expect(sample).to be_valid
      end

      it 'does not validate' do
        sample.name = 'random'
        sample.active = true
        expect(sample).to be_invalid
      end
    end

    context 'when unless condition is set' do
      let(:sample_validator) do
        Class.new do
          include ActiveModel::Validations
          include FreshserviceSdk::Msp::Model::Validations

          attr_accessor :name, :active

          validates_for_account :name, format: { with: /\Aitsm\z/ }, mode: :itsm, unless: :active?

          def active?
            active
          end
        end
      end

      it 'skips validation' do
        sample.name = 'random'
        sample.active = true
        expect(sample).to be_valid
      end

      it 'validates' do
        sample.name = 'itsm'
        sample.active = false
        expect(sample).to be_valid
      end

      it 'does not validate' do
        sample.name = 'random'
        sample.active = false
        expect(sample).to be_invalid
      end
    end
  end
end
