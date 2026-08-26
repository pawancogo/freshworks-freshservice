# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SkillCore::Services::PublicInterface, type: :service do
  let(:account) { double('Account', id: 123) }
  let(:skills_relation) { double('Skills ActiveRecord Relation') }
  let(:skill) { double('Skill', id: 1, name: 'Test Skill') }
  let(:rendered_hash) { { 'id' => 1, 'name' => 'Test Skill' } }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:skills).and_return(skills_relation)
    allow(SkillCore::SkillBlueprint).to receive(:render_as_hash).and_return(rendered_hash)
  end

  describe '.load_skills' do
    context 'when skill_ids is present' do
      it 'returns skill data' do
        skill_ids = [1, 2]
        allow(skills_relation).to receive(:where).with(id: skill_ids).and_return([skill])
        result = described_class.load_skills(skill_ids)
        expect(result).to eq(rendered_hash)
      end
    end

    context 'when skill_ids is not present' do
      it 'returns empty hash' do
        result = described_class.load_skills(nil)
        expect(result).to eq({})
      end
    end
  end

  describe '.load_skill' do
    context 'when skill_id is present' do
      it 'returns skill data' do
        skill_id = 1
        allow(skills_relation).to receive(:find_by).with(id: skill_id).and_return(skill)
        result = described_class.load_skill(skill_id)
        expect(result).to eq(rendered_hash)
      end
    end

    context 'when skill_id is not present' do
      it 'returns nil' do
        result = described_class.load_skill(nil)
        expect(result).to be_nil
      end
    end

    context 'when skill is not found' do
      it 'returns nil' do
        skill_id = 999
        allow(skills_relation).to receive(:find_by).with(id: skill_id).and_return(nil)
        result = described_class.load_skill(skill_id)
        expect(result).to be_nil
      end
    end
  end

  describe '.skill_exists?' do
    let(:skill_id) { 1 }

    context 'when skill exists in account' do
      it 'returns true' do
        relation = double('Relation')
        allow(skills_relation).to receive(:where).with(id: skill_id).and_return(relation)
        allow(relation).to receive(:exists?).and_return(true)

        expect(described_class.skill_exists?(skill_id)).to be true
      end
    end

    context 'when skill does not exist in account' do
      it 'returns false' do
        relation = double('Relation')
        allow(skills_relation).to receive(:where).with(id: skill_id).and_return(relation)
        allow(relation).to receive(:exists?).and_return(false)

        expect(described_class.skill_exists?(skill_id)).to be false
      end
    end
  end
end
