# frozen_string_literal: true
require_relative '../../support/sla_policy_helper'
RSpec.shared_examples 'Sla Executor' do |mod|
  include SlaPolicyHelper
  include BusinessCalendarPolicyHelper
  let(:public_service_class) { "#{mod.to_s.camelize}::Public::SlaService".constantize }
  context '#initialize' do
    it 'should initialize the executor' do
      obj = Sla::Executor.new(options: { module_type: mod })
      expect(obj).to be_a(Sla::Executor)
    end

    it 'should initialize the executor with options' do
      obj = Sla::Executor.new(options: { module_type: mod })
      expect(obj).to be_a(Sla::Executor)
      expect(obj.module_type).to eq(mod)
    end

    it 'should initialize the executor with current_tenant as account' do
      obj = Sla::Executor.new(current_tenant: Account.current, options: { module_type: mod })
      expect(obj).to be_a(Sla::Executor)
      expect(obj.current_tenant).to eq(Account.current)
    end

    it 'should initialize the executor with current_tenant as workspace' do
      workspace = @account.workspaces.create(name: Faker::Lorem.characters(number: 10), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active]).make_current
      obj = Sla::Executor.new(current_tenant: Workspace.current, options: { module_type: mod })
      expect(obj).to be_a(Sla::Executor)
      expect(obj.current_tenant).to eq(workspace)
    end
  end

  context '#perform' do
    it 'should not escalate if notification_template is turned off' do
      allow_any_instance_of(public_service_class).to receive(:email_notification_templates).and_return({ resolution_time: nil })
      expect(Sla::Escalation::Base).not_to receive(:new)
      Sla::Executor.new(options: { module_type: mod }).perform
    end

    it 'should escalate if notification template is turned on' do
      assoc = mod == :change ? :itil_changes : :problems
      @account.send(assoc).delete_all
      obj = Sla::Executor.new(options: { module_type: mod })
      objects = 10.times.map { send("create_#{mod}") }
      allow(obj).to receive(:escalation_type_enumerator).and_return(objects)
      expect(Sla::Escalation::Base).to receive(:new).exactly(10).times.and_return(double(execute: true))
      obj.perform
    end
  end

  context '#matching_sla' do
    it 'should return matching sla' do
      sla_policy = send("create_#{mod}_sla_policy")
      object = send("create_#{mod}")
      object.sla_policy = sla_policy
      obj = Sla::Executor.new(options: { module_type: mod })
      expect(obj.send(:matching_sla, object)).to eq(sla_policy)
    end

    it 'should return default sla if entity policy is not present' do
      obj = Sla::Executor.new(options: { module_type: mod })
      expect(obj.send(:matching_sla, send("create_#{mod}"))).to eq(obj.send(:default_sla_policy))
    end
  end

  context '#escalation_type_enumerator' do
    it 'should return escalation type enumerator' do
      obj = Sla::Executor.new(options: { module_type: mod })
      expect(Sla::Escalation::Types::ResolutionTime).to receive(:new).with(current_tenant: obj.send(:current_tenant), entity_public_service: obj.send(:entity_public_service)).and_call_original
      expect(obj.send(:escalation_type_enumerator, :resolution_time)).to be_a(Enumerator)
    end
  end

  context '#set_agent_group_list' do
    it 'should set agent group list' do
      obj = Sla::Executor.new(options: { module_type: mod })
      expect(obj.send(:set_agent_group_list)).to eq(obj.send(:notified_agents_from_groups))
      expect(Current.agent_group_list).to eq(obj.send(:notified_agents_from_groups))
    end
  end

  context '#notified_agents_from_groups' do
    it 'should return notified agents from groups as hash' do
      10.times { send("create_#{mod}_sla_policy") }
      obj = Sla::Executor.new(options: { module_type: mod })
      expect(obj.send(:notified_agents_from_groups)).to be_a(Hash)
    end
  end

  context '#default_sla_policy' do
    it 'should return default sla policy' do
      obj = Sla::Executor.new(options: { module_type: mod })
      expect(obj.send(:default_sla_policy)).to be_a(Helpdesk::SlaPolicy)
      expect(obj.send(:default_sla_policy).is_default).to eq(true)
    end

    it 'should return nil if default sla policy is not present' do
      @account.sla_policies.delete_all
      obj = Sla::Executor.new(options: { module_type: mod })
      expect(obj.send(:default_sla_policy)).to be_nil
    end
  end

  context '#sla_policies' do
    it "should return only #{mod} sla policies" do
      10.times { send("create_#{mod}_sla_policy") }
      obj = Sla::Executor.new(options: { module_type: mod })
      expect(obj.send(:sla_policies)).to be_a(Hash)
      expect(obj.send(:sla_policies).values).to all(be_a(Helpdesk::SlaPolicy))
      expect(obj.send(:sla_policies).values).to all(have_attributes(parent_entity: mod.to_s))
    end
  end

  context '#escalation_types_info' do
    it 'should return escalation types info' do
      obj = Sla::Executor.new(options: { module_type: mod })
      expect(obj.send(:escalation_types_info)).to be_a(Hash)
      expect(obj.send(:escalation_types_info).keys).to eq(%i[resolution_time])
      expect(obj.send(:escalation_types_info).values).to all(be_a(Hash))
      expect(obj.send(:escalation_types_info).values).to all(have_key(:notification_template))
      expect(obj.send(:escalation_types_info).values).to all(have_key(:attribute))
    end
  end

  context '#entity_public_service' do
    it 'should return entity public service' do
      obj = Sla::Executor.new(options: { module_type: mod })
      expect(obj.send(:entity_public_service)).to be_a(public_service_class)
    end
  end
end

RSpec.describe 'ChangeSLAExecutor' do
  include Itil::ChangeHelper
  it_behaves_like 'Sla Executor', :change
end

RSpec.describe 'ProblemSLAExecutor' do
  include Itil::ProblemHelper
  it_behaves_like 'Sla Executor', :problem
end
