# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ActivitiesLog::Services::ChangeRiskPolicyActivityService, type: :unit do
  let(:transformer) { ActivitiesLog::Transformers::ChangeTransformer.new(nil, {}) }

  describe '#initialize' do
    it 'stores an indifferent copy of a present hash payload' do
      data = { policy: { id: 1, name: 'P', workspace_id: 1 } }
      svc = described_class.new(data, transformer)
      expect(svc.payload).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(svc.payload[:policy][:id]).to eq(1)
    end

    it 'uses an empty indifferent hash when payload is nil (line 8, fallback)' do
      svc = described_class.new(nil, transformer)
      expect(svc.payload).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(svc.payload).to be_empty
    end

    it 'uses an empty indifferent hash when payload is not a Hash' do
      svc = described_class.new('not a hash', transformer)
      expect(svc.payload).to be_empty
    end

    it 'uses an empty indifferent hash when payload is an empty hash' do
      svc = described_class.new({}, transformer)
      expect(svc.payload).to be_empty
    end
  end

  describe '#change_risk_field_updated_content_line' do
    it 'TC-61821550: Verify that the change risk field update activity entry shows the policy name when a field is updated by a policy', testID: '61821550' do
      svc = described_class.new(
        { policy: { id: 1, name: 'P', workspace_id: 2 } },
        transformer
      )
      expect(svc.change_risk_field_updated_content_line).to include('P')
    end

    it 'does not include delta text in the title line' do
      svc = described_class.new(
        {
          policy: { id: 1, name: 'P', workspace_id: 2 },
          risk: [1, 3]
        },
        transformer
      )
      line = svc.change_risk_field_updated_content_line
      expect(line).to include('P')
      expect(line).not_to include('Risk level changed from')
    end
  end

  describe '#build_risk_delta_lines' do
    it 'is empty when there are no risk / score / profile fields' do
      svc = described_class.new({ policy: { id: 1, name: 'P', workspace_id: 2 } }, transformer)
      expect(svc.build_risk_delta_lines).to eq([])
    end

    it 'TC-61821552: Verify that the change risk field update activity entry shows the risk score, automatic score', testID: '61821552' do
      svc = described_class.new(
        {
          policy: { id: 1, name: 'P', workspace_id: 2, risk_profile: { id: 1, name: 'Prof' } },
          risk: [1, 3],
          risk_score: [nil, 40],
          profile_score: 40
        },
        transformer
      )
      lines = svc.build_risk_delta_lines
      expect(lines.size).to eq(3)
      expect(lines.map(&:downcase).join).to include('risk level', 'risk score', '40', 'automatic')
    end

    it 'skips profile_score when key is absent' do
      svc = described_class.new(
        {
          policy: { id: 1, name: 'P', workspace_id: 2 },
          risk: [1, 3],
          risk_score: [10, 87]
        },
        transformer
      )
      expect(svc.build_risk_delta_lines.join).not_to include('Automatic score')
    end

    it 'TC-61821567: Verify activity log entries when all score values (risk score, automatic score) are zero', testID: '61821567' do
      svc = described_class.new(
        {
          policy: { id: 1, name: 'P', workspace_id: 2, risk_profile: { id: 1, name: 'Prof' } },
          risk: [1, 3],
          risk_score: [1, 2],
          profile_score: 0
        },
        transformer
      )
      expect(svc.build_risk_delta_lines.join).to include('0')
    end

    it 'TC-61821562: Verify activity log entries when risk field values change from null/empty to populated values for the first time', testID: '61821562' do
      svc = described_class.new(
        {
          policy: { id: 1, name: 'P', workspace_id: 2, risk_profile: { id: 1, name: 'Prof' } },
          risk: [1, 4],
          risk_score: [nil, 55],
          profile_score: 12
        },
        transformer
      )
      joined = svc.build_risk_delta_lines.join
      expect(joined).to include('55')
      expect(joined).to include('12')
    end

    it 'TC-61821563: Verify activity log entries when risk field values change from populated to null/empty values', testID: '61821563' do
      svc = described_class.new(
        {
          policy: { id: 1, name: 'P', workspace_id: 2 },
          risk: [2, 3],
          risk_score: [88, nil]
        },
        transformer
      )
      lines = svc.build_risk_delta_lines
      expect(lines.size).to eq(2)
      expect(lines.join).to include('Risk level', 'Risk score', '<b></b>')
    end
  end
end
