# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Msp::Validation::WorkspaceValidation do
  include WorkspaceTestHelper

  describe '.validate_workspace_id' do
    let(:sample) { sample_validator.new }
    let!(:new_workspace) { create_workspace({}) }

    context 'for ITSM mode' do
      context 'when module is local and global' do
        let(:sample_validator) do
          Class.new do
            include ActiveModel::Validations
            include Msp::Validation::WorkspaceValidation

            attr_accessor :workspace_id

            validate_workspace_id mod: :sla_policies, message: :workspace_not_allowed
          end
        end

        context 'when global workspace id is given' do
          it 'is valid' do
            sample.workspace_id = Account.current.global_workspace_from_cache.display_id
            expect(sample).to be_valid
          end
        end

        context 'when local workspace id is given' do
          it 'is valid' do
            sample.workspace_id = new_workspace.display_id
            expect(sample).to be_valid
          end
        end
      end

      context 'when module is global' do
        let(:sample_validator) do
          Class.new do
            include ActiveModel::Validations
            include Msp::Validation::WorkspaceValidation

            attr_accessor :workspace_id

            validate_workspace_id mod: :requester_groups, message: :workspace_not_allowed
          end
        end

        context 'when global workspace id is given' do
          it 'is valid' do
            sample.workspace_id = Account.current.global_workspace_from_cache.display_id
            expect(sample).to be_valid
          end
        end

        context 'when local workspace id is given' do
          it 'is invalid' do
            sample.workspace_id = new_workspace.display_id
            expect(sample).to be_invalid
            expect(sample.errors).to be_of_kind(:workspace_id, :invalid)
          end
        end
      end

      context 'when module is local' do
        let(:sample_validator) do
          Class.new do
            include ActiveModel::Validations
            include Msp::Validation::WorkspaceValidation

            attr_accessor :workspace_id

            validate_workspace_id mod: :groups, message: :workspace_not_allowed
          end
        end

        context 'when global workspace id is given' do
          it 'is invalid' do
            sample.workspace_id = Account.current.global_workspace_from_cache.display_id
            expect(sample).to be_invalid
            expect(sample.errors).to be_of_kind(:workspace_id, :invalid)
          end
        end

        context 'when local workspace id is given' do
          it 'is valid' do
            sample.workspace_id = new_workspace.display_id
            expect(sample).to be_valid
          end
        end
      end
    end

    context 'for MSP mode', account_mode: :msp do
      context 'when module is local and global' do
        let(:sample_validator) do
          Class.new do
            include ActiveModel::Validations
            include Msp::Validation::WorkspaceValidation

            attr_accessor :workspace_id

            validate_workspace_id mod: :requester_groups, message: :workspace_not_allowed
          end
        end

        context 'when global workspace id is given' do
          it 'is valid' do
            sample.workspace_id = Account.current.global_workspace_from_cache.display_id
            expect(sample).to be_valid
          end
        end

        context 'when local workspace id is given' do
          it 'is valid' do
            sample.workspace_id = new_workspace.display_id
            expect(sample).to be_valid
          end
        end
      end

      context 'when module is global' do
        let(:sample_validator) do
          Class.new do
            include ActiveModel::Validations
            include Msp::Validation::WorkspaceValidation

            attr_accessor :workspace_id

            validate_workspace_id mod: :groups, message: :workspace_not_allowed
          end
        end

        context 'when global workspace id is given' do
          it 'is valid' do
            sample.workspace_id = Account.current.global_workspace_from_cache.display_id
            expect(sample).to be_valid
          end
        end

        context 'when local workspace id is given' do
          it 'is invalid' do
            sample.workspace_id = new_workspace.display_id
            expect(sample).to be_invalid
            expect(sample.errors).to be_of_kind(:workspace_id, :invalid)
          end
        end
      end

      context 'when module is local' do
        let(:sample_validator) do
          Class.new do
            include ActiveModel::Validations
            include Msp::Validation::WorkspaceValidation

            attr_accessor :workspace_id

            validate_workspace_id mod: :departments, message: :workspace_not_allowed
          end
        end

        context 'when global workspace id is given' do
          it 'is invalid' do
            sample.workspace_id = Account.current.global_workspace_from_cache.display_id
            expect(sample).to be_invalid
            expect(sample.errors).to be_of_kind(:workspace_id, :invalid)
          end
        end

        context 'when local workspace id is given' do
          it 'is valid' do
            sample.workspace_id = new_workspace.display_id
            expect(sample).to be_valid
          end
        end
      end
    end
  end
end
