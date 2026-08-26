# frozen_string_literal: true
require 'spec_helper'
RSpec.describe FreddyConfigsValidation do
  describe '#validations' do
    context 'when ticket_field_suggester and similar_incident_suggester is passed with ml_tfs and predicitive intelligence feature enabled' do
      it 'passes validation' do
        params = ActionController::Parameters.new({ ticket_field_suggester: true, similar_incident_suggester: true })
        allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
        validation = FreddyConfigsValidation.new(params)
        expect(validation).to be_valid
      end
    end
    context 'when ticket_field_suggester and similar_incident_suggester is passed with ml_tfs and predicitive intelligence feature disabled' do
      it 'fails validation' do
        params = ActionController::Parameters.new({ ticket_field_suggester: true, similar_incident_suggester: true })
        allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
        validation = FreddyConfigsValidation.new(params)
        expect(validation).not_to be_valid
      end
    end

    it 'returns invalid when writing_assistant is not of boolean format' do
      response = described_class.new({writing_assistant: rand(1..100)}, nil, true)
      expect(response).not_to be_valid
      expect(response.errors).to be_of_kind(:writing_assistant, :datatype_mismatch)
    end

    it 'returns valid when writing_assistant is of boolean format' do
      response = described_class.new({writing_assistant: true}, nil, true)
      expect(response).to be_valid
    end

    it 'returns invalid when freddy_post_incident_report is not of boolean format' do
      response = described_class.new({freddy_post_incident_report: rand(1..100)}, nil, true)
      expect(response).not_to be_valid
      expect(response.errors).to be_of_kind(:freddy_post_incident_report, :datatype_mismatch)
    end

    it 'returns valid when freddy_post_incident_report is of boolean format' do
      response = described_class.new({freddy_post_incident_report: true}, nil, true)
      expect(response).to be_valid
    end

    it 'validates geo_limitation_consent as boolean when predictive_intelligence is enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      expect(described_class.new({ geo_limitation_consent: true }, nil, true)).to be_valid
      expect(described_class.new({ geo_limitation_consent: 'no' }, nil, true)).not_to be_valid
    end

    it 'returns invalid when initiating_change_suggester is not of boolean format' do
      response = described_class.new({initiating_change_suggester: rand(1..100)}, nil, true)
      expect(response).not_to be_valid
      expect(response.errors).to be_of_kind(:initiating_change_suggester, :datatype_mismatch)
    end

    it 'returns valid when initiating_change_suggester is of boolean format' do
      response = described_class.new({initiating_change_suggester: true}, nil, true)
      expect(response).to be_valid
    end
    context 'when validating kbase_insights' do
      it 'is valid with kbase_insights set to true' do
        expect(described_class.new({kbase_insights: true})).to be_valid
      end
      it 'is invalid when kbase_insights is nil' do
        expect(described_class.new({kbase_insights: nil})).not_to be_valid
      end
    end

    context 'when validating agent_skills' do
      it 'is valid with agent_skills set to true' do
        expect(described_class.new({agent_skills: true})).to be_valid
      end
      it 'is invalid when agent_skills is nil' do
        expect(described_class.new({agent_skills: nil})).not_to be_valid
      end
    end

    describe '#skillset' do
      it 'show not throw validation error wwhen skillset key is not present' do
        allow_any_instance_of(Account).to receive(:freddy_skillsets_enabled?).and_return(false)

        validation = described_class.new(agent_skills: true)

        expect(validation).to be_valid
        expect(validation.errors[:skillset]).to be_blank
      end

      it 'show not throw validation error wwhen skillset key and feature is present' do
        allow_any_instance_of(Account).to receive(:freddy_skillsets_enabled?).and_return(true)

        validation = described_class.new(skillset: false)

        expect(validation).to be_valid
        expect(validation.errors[:skillset]).to be_blank
      end

      it 'throws validation error when skillset is not boolean' do
        validation = described_class.new({ skillset: 'invalid' }, nil, true)

        expect(validation).not_to be_valid
        expect(validation.errors).to be_of_kind(:skillset, :datatype_mismatch)
      end

      it 'throws validation error when skillset is true but feature or flag is false' do
        allow_any_instance_of(Account).to receive(:freddy_skillsets_enabled?).and_return(false)

        validation = described_class.new(skillset: true)

        expect(validation).not_to be_valid
        expect(validation.errors[:skillset]).to be_present
        expect(validation.errors[:skillset]).to include('feature_not_available')
      end
    end

    context 'when validating geo_limitation_consent' do
      it 'is valid with geo_limitation_consent set to true' do
        expect(described_class.new({ geo_limitation_consent: true })).to be_valid
      end
      it 'is valid with geo_limitation_consent set to false' do
        expect(described_class.new({ geo_limitation_consent: false })).to be_valid
      end
      it 'returns invalid when geo_limitation_consent is not of boolean format' do
        response = described_class.new({ geo_limitation_consent: 'hello' }, nil, true)
        expect(response).not_to be_valid
        expect(response.errors).to be_of_kind(:geo_limitation_consent, :datatype_mismatch)
      end
      it 'returns invalid when geo_limitation_consent is an integer' do
        response = described_class.new({ geo_limitation_consent: rand(1..100) }, nil, true)
        expect(response).not_to be_valid
        expect(response.errors).to be_of_kind(:geo_limitation_consent, :datatype_mismatch)
      end
    end
  end
end
