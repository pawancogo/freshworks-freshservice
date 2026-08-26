# frozen_string_literal: true

require "#{ROOT}/components/skill_core/lib/skill_core/agent_skills/sanitizer"

RSpec.describe SkillCore::AgentSkills::Sanitizer, type: :unit do
  let(:account) { double('Account', agents_from_cache: agents_from_cache) }
  let(:skill_service) { double('SkillService') }

  let(:agent_skills) do
    [
      { agent_id: 1, skill_id: 10 },
      { agent_id: 2, skill_id: 20 },
      { agent_id: 3, skill_id: 30 }, # invalid skill
      { agent_id: 99, skill_id: 10 }, # invalid agent
      { agent_id: nil, skill_id: 10 }, # nil agent
      { agent_id: 1, skill_id: nil }   # nil skill
    ]
  end

  let(:params) { { agent_skills: agent_skills } }

  let(:valid_skills) do
    [
      { id: 10, name: 'Ruby' },
      { id: 20, name: 'Rails' }
    ]
  end

  let(:agents_from_cache) do
    [
      double('Agent', id: 1, user_id: 1),
      double('Agent', id: 2, user_id: 2)
    ]
  end

  subject(:sanitizer) do
    described_class.new(params: params, account: account, skill_service: skill_service)
  end

  before do
    allow(skill_service).to receive(:load_skills).and_return(valid_skills)
  end

  describe '#sanitize!' do
    context 'when agent_skills is present' do
      it 'filters out invalid agent-skill combinations' do
        result = sanitizer.sanitize!

        expect(result[:agent_skills]).to contain_exactly(
          { agent_id: 1, skill_id: 10 },
          { agent_id: 2, skill_id: 20 }
        )
      end

      it 'adds valid skills in meta' do
        result = sanitizer.sanitize!
        expect(result[:meta]).to eq({ skills: valid_skills })
      end
    end

    context 'when some agents are missing from cache' do
      let(:agents_from_cache) { [double('Agent', id: 1, user_id: 1)] }

      it 'keeps only agent skills for valid agents' do
        result = sanitizer.sanitize!
        expect(result[:agent_skills]).to contain_exactly({ agent_id: 1, skill_id: 10 })
      end
    end

    context 'when some skills are invalid' do
      before do
        allow(skill_service).to receive(:load_skills).and_return([{ id: 10 }])
      end

      it 'removes invalid skills' do
        result = sanitizer.sanitize!
        expect(result[:agent_skills]).to contain_exactly({ agent_id: 1, skill_id: 10 })
        expect(result[:meta]).to eq({ skills: [{ id: 10 }] })
      end
    end

    context 'when no valid agents exist' do
      let(:agents_from_cache) { [] }

      it 'returns empty agent_skills and meta' do
        result = sanitizer.sanitize!
        expect(result[:agent_skills]).to be_empty
        expect(result[:meta]).to eq({ skills: valid_skills })
      end
    end

    context 'when no valid skills exist' do
      before { allow(skill_service).to receive(:load_skills).and_return([]) }

      it 'returns empty agent_skills and empty meta' do
        result = sanitizer.sanitize!
        expect(result[:agent_skills]).to be_empty
        expect(result[:meta]).to eq({ skills: [] })
      end
    end

    context 'when agent_skills contains nil entries' do
      let(:agent_skills) { [nil, { agent_id: 1, skill_id: 10 }] }

      it 'ignores nil entries safely' do
        result = sanitizer.sanitize!
        expect(result[:agent_skills]).to eq([{ agent_id: 1, skill_id: 10 }])
      end
    end

    context 'when agent_skills is empty array' do
      let(:params) { { agent_skills: [] } }

      it 'returns params unchanged' do
        expect(sanitizer.sanitize!).to eq({agent_skills: [], meta: {}})
      end
    end

    context 'when agent_skills key is missing' do
      let(:params) { {} }

      it 'returns params unchanged' do
        expect(sanitizer.sanitize!).to eq({meta: {}})
      end
    end

    context 'when all agent_skills invalid' do
      let(:agent_skills) do
        [
          { agent_id: 100, skill_id: 200 },
          { agent_id: 999, skill_id: 888 }
        ]
      end
      let(:agents_from_cache) { [] }
      before { allow(skill_service).to receive(:load_skills).and_return([]) }

      it 'returns empty arrays in result' do
        result = sanitizer.sanitize!
        expect(result[:agent_skills]).to eq([])
        expect(result[:meta]).to eq({ skills: [] })
      end
    end

    context 'when duplicate entries exist' do
      let(:agent_skills) do
        [
          { agent_id: 1, skill_id: 10 },
          { agent_id: 1, skill_id: 10 },
          { agent_id: 2, skill_id: 20 }
        ]
      end

      it 'keeps duplicates as-is (no deduplication)' do
        result = sanitizer.sanitize!
        expect(result[:agent_skills].count).to eq(3)
      end
    end

    context 'when skill_service raises error' do
      before do
        allow(skill_service).to receive(:load_skills).and_raise(StandardError, 'API failure')
      end

      it 'raises the same error up (no rescue)' do
        expect { sanitizer.sanitize! }.to raise_error(StandardError, 'API failure')
      end
    end

    context 'when params contains extra keys' do
      let(:params) { { agent_skills: agent_skills, other_key: 'value' } }

      it 'preserves other keys' do
        result = sanitizer.sanitize!
        expect(result[:other_key]).to eq('value')
      end
    end

    context 'when agent_skills has entries but agent_ids becomes empty' do
      let(:agent_skills) do
        [
          { skill_id: 10 },
          { skill_id: 20 }
        ]
      end

      before do
        allow_any_instance_of(described_class).to receive(:agent_ids).and_return([])
      end

      it 'returns empty valid_agent_ids early when agent_ids is empty' do
        result = sanitizer.sanitize!
        expect(result[:agent_skills]).to be_empty
        expect(result[:meta]).to eq({ skills: valid_skills })
      end
    end
  end
end
