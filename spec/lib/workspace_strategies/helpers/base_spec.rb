# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FreshserviceSdk::WorkspaceStrategies::Helpers::Base, type: :unit do

  describe '#fetch' do
    context 'when allowed_keys is defined - ' do
      let(:sample_module) do
        Module.new do
          extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
          extend self

          private

          def allowed_keys
            %i[sample_method].freeze
          end

          def msp_sample_method
            'msp'
          end

          def itsm_sample_method
            'itsm'
          end
        end
      end

      context 'when the key is invalid' do
        it 'raises an error' do
          expect { sample_module.fetch(Faker::Name.name) }.to raise_error('Invalid key')
        end
      end

      context 'when the key is valid' do
        context 'when account current is present' do
          it 'should call defined itsm method' do
            expect(sample_module.fetch('sample_method')).to eq('itsm')
          end

          it 'should call defined msp method', account_mode: :msp do
            expect(sample_module.fetch('sample_method')).to eq('msp')
          end
        end

        context 'when account_mode is passed' do
          it 'should call defined itsm method' do
            expect(sample_module.fetch('sample_method', account_mode: 'itsm')).to eq('itsm')
          end

          it 'should call defined msp method', account_mode: :msp do
            expect(sample_module.fetch('sample_method', account_mode: 'msp')).to eq('msp')
          end
        end

        context 'when account_mode is nil' do
          before do
            allow(Account).to receive(:current).and_return(nil)
          end

          it 'should return error' do
            expect { sample_module.fetch('sample_method') }.to raise_error(NoMethodError)
          end
        end
      end
    end

    context 'when allowed_keys is not defined' do
      let(:sample_module) do
        Module.new do
          extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
          extend self
        end
      end

      it 'raises an error' do
        expect { sample_module.fetch(Faker::Name.name) }.to raise_error(NotImplementedError)
      end
    end
  end
end
