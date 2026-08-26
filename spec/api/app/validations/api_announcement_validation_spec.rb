# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ApiAnnouncementValidation do
  shared_examples 'when visibility is grouped_visibility' do
    let(:params) do
      { title: Faker::Lorem.word, visible_from: (Time.now.utc + 5.minutes).iso8601,
      visible_till: (Time.now.utc + 1.day).iso8601, visibility: 'grouped_visibility', body_html: Faker::Lorem.paragraph }
    end

    context 'when private_api is true' do
      before do
        allow(Current).to receive(:private_api?).and_return(true)
      end

      it 'accepts agent_groups_ids' do
        valid_params = params.merge(agent_group_ids: [Faker::Number.number.to_i])
        validator = ApiAnnouncementValidation.new(valid_params, nil, false)
        expect(validator).to be_valid
      end

      it 'accepts groups_ids' do
        valid_params = params.merge(group_ids: [Faker::Number.number.to_i])
        validator = ApiAnnouncementValidation.new(valid_params, nil, false)
        expect(validator).to be_valid
      end
    end

    context 'when private_api is false' do
      before do
        allow(Current).to receive(:private_api?).and_return(false)
      end

      it 'accepts agent_groups' do
        valid_params = params.merge(agent_groups: [Faker::Number.number.to_i])
        validator = ApiAnnouncementValidation.new(valid_params, nil, false)
        expect(validator).to be_valid
      end

      it 'accepts groups' do
        valid_params = params.merge(groups: [Faker::Number.number.to_i])
        validator = ApiAnnouncementValidation.new(valid_params, nil, false)
        expect(validator).to be_valid
      end
    end
  end

  describe '#validates' do
    let(:params) do
      { title: Faker::Lorem.word, visible_from: (Time.now.utc + 5.minutes).iso8601,
      visible_till: (Time.now.utc + 1.day).iso8601, visibility: 'grouped_visibility', body_html: Faker::Lorem.paragraph }
    end

    context 'when account is itsm' do
      include_examples 'when visibility is grouped_visibility'

      context 'when private_api is true' do
        before do
          allow(Current).to receive(:private_api?).and_return(true)
        end

        it 'accepts department_ids' do
          valid_params = params.merge(department_ids: [Faker::Number.number.to_i])
          validator = ApiAnnouncementValidation.new(valid_params, nil, false)
          expect(validator).to be_valid
        end

        it 'does not accepts visible_to_workspace_ids' do
          invalid_params = params.merge(visible_to_workspace_ids: [Faker::Number.number.to_i])
          validator = ApiAnnouncementValidation.new(invalid_params, nil, false)
          expect(validator).to be_invalid
        end

        context 'when grouped visibility params not provided' do
          it 'returns error' do
            validator = ApiAnnouncementValidation.new(params, nil, false)
            expect(validator).to be_invalid
            expect(validator.errors).to be_of_kind(:groups_or_departments, :element_must_be_present)
          end
        end

        context 'when slack workspace_id is provided' do
          before do
            params.tap do |hsh|
              hsh['visibility'] = 'everyone'
              hsh['additional_config'] = {
                'slack' => {
                  'workspace_id' => Faker::Number.number.to_s,
                  'channel_ids' => [Faker::Number.number.to_s],
                  'enabled' => true
                }
              }
            end
          end

          it 'is valid' do
            validator = ApiAnnouncementValidation.new(params, nil, false)
            expect(validator).to be_valid
          end
        end
      end

      context 'when private_api is false' do
        before do
          allow(Current).to receive(:private_api?).and_return(false)
        end

        it 'accepts departments' do
          valid_params = params.merge(departments: [Faker::Number.number.to_i])
          validator = ApiAnnouncementValidation.new(valid_params, nil, false)
          expect(validator).to be_valid
        end

        it 'does not accepts visible_to_workspace_ids' do
          invalid_params = params.merge(visible_to_workspace_ids: [Faker::Number.number.to_i])
          validator = ApiAnnouncementValidation.new(invalid_params, nil, false)
          expect(validator).to be_invalid
        end
      end
    end

    context 'when account is msp', account_mode: :msp do
      include_examples 'when visibility is grouped_visibility'

      context 'when private_api is true' do
        before do
          allow(Current).to receive(:private_api?).and_return(true)
        end

        it 'does not accepts department_ids' do
          invalid_params = params.merge(department_ids: [Faker::Number.number.to_i])
          validator = ApiAnnouncementValidation.new(invalid_params, nil, false)
          expect(validator).to be_invalid
        end

        it 'accepts visible_to_workspace_ids' do
          valid_params = params.merge(visible_to_workspace_ids: [Faker::Number.number.to_i])
          validator = ApiAnnouncementValidation.new(valid_params, nil, false)
          expect(validator).to be_valid
        end

        context 'when grouped visibility params not provided' do
          it 'returns error' do
            validator = ApiAnnouncementValidation.new(params, nil, false)
            expect(validator).to be_invalid
            expect(validator.errors).to be_of_kind(:groups_or_visible_to_workspace_ids, :group_or_workspace_ids_must_be_present)
          end
        end
      end

      context 'when private_api is false' do
        before do
          allow(Current).to receive(:private_api?).and_return(false)
        end

        it 'does not accepts departments' do
          invalid_params = params.merge(departments: [Faker::Number.number.to_i])
          validator = ApiAnnouncementValidation.new(invalid_params, nil, false)
          expect(validator).to be_invalid
        end

        it 'accepts visible_to_workspace_ids' do
          valid_params = params.merge(visible_to_workspace_ids: [Faker::Number.number.to_i])
          validator = ApiAnnouncementValidation.new(valid_params, nil, false)
          expect(validator).to be_valid
        end
      end
    end
  end
end
