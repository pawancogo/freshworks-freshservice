# frozen_string_literal: true
require 'spec_helper'

describe AuditLog::Transformers::AgentSkill, type: :integration do
  include UsersHelper
  let(:klass) { AuditLog::Transformers::AgentSkill }

  context "#transform_description" do
    let(:skill) { @account.skills.create!(intent: 'issue', entities: 'macbook, laptop', name: 'Hardware Support') }
    let(:base_audit_entry) do
      {
        actor: { type: 1, id: @agent.user_id, name: @user.name },
        action: 'update',
        timestamp: (Time.current.to_f * 1000).to_i,
        content: {
          type: 'agent_skill',
          properties: {
            agent_id: @agent.user_id,
            skill_id: skill.id
          },
          changes: {
            proficiency: [1, 2]
          }
        }
      }
    end

    before(:each) do
      @account.make_current
      @user = add_test_agent(@account)
      @user.make_current
      @agent = @user.agent
      allow(Account.current).to receive(:agents_from_cache).and_return([double(user_id: @agent.user_id, name: @user.name, id: @agent.id)])
    end

    it "transforms skill proficiency update from beginner to intermediate" do
      allow(SkillCore::Services::PublicInterface).to receive(:load_skill).and_return({ id: skill.id, name: skill.name })

      transformed = klass.new(base_audit_entry).transform[:changes]
      expect(transformed.size).to be(1)
      expect(transformed.first).to include('Hardware Support')
      expect(transformed.first).to include('Beginner')
      expect(transformed.first).to include('Intermediate')
    end

    it "returns nil when skill_name is blank" do
      allow(SkillCore::Services::PublicInterface).to receive(:load_skill).and_return(nil)

      transformed = klass.new(base_audit_entry).transform
      expect(transformed).to be_nil
    end

    it "returns nil for non-update action" do
      audit_entry = base_audit_entry.dup
      audit_entry[:action] = 'create'

      transformed = klass.new(audit_entry).transform
      expect(transformed).to be_nil
    end

    it "ignores non-proficiency attribute changes" do
      allow(SkillCore::Services::PublicInterface).to receive(:load_skill).and_return({ id: skill.id, name: skill.name })
      audit_entry = base_audit_entry.dup
      audit_entry[:content] = audit_entry[:content].dup
      audit_entry[:content][:changes] = { other_attribute: %w[old new] }

      transformed = klass.new(audit_entry).transform
      expect(transformed).to be_nil
    end

    it "returns empty array when proficiency_array is not valid" do
      allow(SkillCore::Services::PublicInterface).to receive(:load_skill).and_return({ id: skill.id, name: skill.name })
      audit_entry = base_audit_entry.dup
      audit_entry[:content] = audit_entry[:content].dup
      audit_entry[:content][:changes] = { proficiency: [1] }

      transformed = klass.new(audit_entry).transform
      expect(transformed).to be_nil
    end

    it "handles nil agent_id in get_agent_from_cache" do
      transformer = klass.new(base_audit_entry)
      expect(transformer.send(:get_agent_from_cache, nil)).to be_nil
    end

    it "returns nil for object_name when agent is not found in cache" do
      allow(SkillCore::Services::PublicInterface).to receive(:load_skill).and_return({ id: skill.id, name: skill.name })
      allow(Account.current).to receive(:agents_from_cache).and_return([])

      transformer = klass.new(base_audit_entry)
      transformer.send(:transform_description)
      expect(transformer.send(:object_name)).to be_nil
    end

    it "returns nil for display_id when agent is not found in cache" do
      allow(SkillCore::Services::PublicInterface).to receive(:load_skill).and_return({ id: skill.id, name: skill.name })
      allow(Account.current).to receive(:agents_from_cache).and_return([])

      transformer = klass.new(base_audit_entry)
      transformer.send(:transform_description)
      expect(transformer.send(:display_id)).to be_nil
    end

    it "tests fill_system method with user_val false returns val" do
      allow(SkillCore::Services::PublicInterface).to receive(:load_skill).and_return({ id: skill.id, name: skill.name })

      transformer = klass.new(base_audit_entry)
      result = transformer.send(:fill_system, 123, {}, false)
      expect(result).to eq(123)
    end

    it "tests fill_system method with no actor returns val" do
      allow(SkillCore::Services::PublicInterface).to receive(:load_skill).and_return({ id: skill.id, name: skill.name })
      audit_entry = base_audit_entry.dup
      audit_entry[:actor] = nil

      transformer = klass.new(audit_entry)
      result = transformer.send(:fill_system, 123, {}, true)
      expect(result).to eq(123)
    end

    it "tests fill_system method with agent not found in cache returns nil" do
      allow(SkillCore::Services::PublicInterface).to receive(:load_skill).and_return({ id: skill.id, name: skill.name })
      allow(Account.current).to receive(:agents_from_cache).and_return([])

      transformer = klass.new(base_audit_entry)
      result = transformer.send(:fill_system, 123, {}, true)
      expect(result).to be_nil
    end

    it "tests fill_system method override with agent lookup" do
      allow(SkillCore::Services::PublicInterface).to receive(:load_skill).and_return({ id: skill.id, name: skill.name })

      transformer = klass.new(base_audit_entry)
      result = transformer.send(:fill_system, 0, {}, true)
      expect(result).to eq(I18n.t('audit_log.transformer.system'))
      result = transformer.send(:fill_system, @agent.user_id, {}, true)
      expect(result).to eq(@user.name)
      result = transformer.send(:fill_system, @agent.user_id, {}, false)
      expect(result).to eq(@agent.user_id)
      transformed = transformer.transform
      expect(transformed[:actor_name]).to eq(@user.name)
      expect(transformed[:object_name]).to eq(@user.name)
    end
  end
end
