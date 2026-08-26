# frozen_string_literal: true
require_relative '../../../support/sla_policy_helper'
RSpec.shared_examples 'Escalation Base' do |mod|
  include SlaPolicyHelper
  include BusinessCalendarPolicyHelper

  let(:public_sla_service) { mod.capitalize.constantize.const_get('Public::SlaService').new }

  context '#initialize' do
    it 'should initialize the escalation base' do
      sla_service = public_sla_service
      obj = Sla::Escalation::Base.new(entity: send("create_#{mod}"), sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time, notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_attribute: :due_by, entity_public_service: sla_service })
      expect(obj).to be_a(Sla::Escalation::Base)
      expect(obj.entity).to be_a(Itil.const_get(mod.capitalize))
      expect(obj.sla_policy).to be_a(Helpdesk::SlaPolicy)
      expect(obj.escalation_type).to eq(:resolution_time)
      expect(obj.notification_template).to be_a(Itil::EmailNotification)
      expect(obj.escalation_attribute).to eq(:due_by)
      expect(obj.entity_public_service).to be_a(public_sla_service.class)
    end
  end

  context '#execute' do
    it 'should call update_sla_values if escalation is not configured and due_by is lesser than current_time' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.due_by = 2.days.ago
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time, notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj).to receive(:escalations_configured?).and_return(false)
      expect(obj).to receive(:update_sla_values).with(true, Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX)
      obj.execute
    end

    it 'should call update_sla_values if escalation is configured and escalation is not enabled for priority and due by is lesser than current time' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.due_by = 2.days.ago
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time, notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj).to receive(:escalations_configured?).and_return(true)
      expect(obj).to receive(:escalation_enabled_for_priority?).and_return(false)
      expect(obj).to receive(:update_sla_values).with(true, Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX)
      obj.execute
    end

    it 'should do nothing if escalation is not configured and due_by is greater than current time' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.due_by = 2.days.from_now
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time, notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj).to receive(:escalations_configured?).and_return(false)
      expect(obj).not_to receive(:update_sla_values)
      obj.execute
    end

    it 'should do nothing if escalation is configured and escalation is not enabled for priority and due by is greater than current time' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.due_by = 2.days.from_now
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time, notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj).to receive(:escalations_configured?).and_return(true)
      expect(obj).to receive(:escalation_enabled_for_priority?).and_return(false)
      expect(obj).not_to receive(:update_sla_values)
      obj.execute
    end

    it 'should call update_escalation_level_and_notify_listeners if escalation is configured and escalation is enabled for priority' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.due_by = 2.days.ago
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time, notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template],
                                      options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj).to receive(:escalations_configured?).and_return(true)
      expect(obj).to receive(:escalation_enabled_for_priority?).and_return(true)
      expect(obj).to receive(:update_escalation_level_and_notify_listeners).and_return(true)
      obj.execute
    end
  end

  context '#update_escalation_level_and_notify_listeners' do
    it 'should return update_sla_values if escalation of current_escalation_level is not present in escalations' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.due_by = 2.days.ago
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time, notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template],
                                      options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj).to receive(:escalations).and_return({})
      expect(obj).not_to receive(:escalate_to_agents)
      expect(obj).to receive(:update_sla_values).with(true, Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX)
      obj.send(:update_escalation_level_and_notify_listeners)
    end

    it 'should call escalate_to_agents and update_sla_values if escalation of current_escalation_level is present in escalations' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.due_by = 2.days.ago
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time, notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template],
                                      options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj).to receive(:escalations).exactly(2).times.and_return({ '1' => { "time" => 1 } })
      expect(obj).to receive(:escalate_to_agents).and_return(true)
      expect(obj).to receive(:update_sla_values).with(false, 1).and_return(true)
      expect(obj).to receive(:update_sla_values).with(true, Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX).and_return(true)
      obj.send(:update_escalation_level_and_notify_listeners)
    end

    it 'should call escalate_to_agents and not update_sla_values if escalation of current_escalation_level is present in escalations and escalate_to_agents returns false' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.due_by = 2.days.ago
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time, notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template],
                                      options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj).to receive(:escalations).exactly(1).times.and_return({ '1' => { "time" => 1 } })
      expect(obj).to receive(:escalate_to_agents).exactly(1).times.and_return(false)
      expect(obj).not_to receive(:update_sla_values)
      obj.send(:update_escalation_level_and_notify_listeners)
    end

    it 'should call escalate_to_agents and update_sla_values if escalation of current_escalation_level is present in escalations and escalate_to_agents returns true for escalation_level 1 and 2' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.due_by = 2.days.ago
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time, notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template],
                                      options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj).to receive(:escalations).exactly(3).times.and_return({ '1' => { "time" => 1 }, '2' => { "time" => 1 } })
      expect(obj).to receive(:escalate_to_agents).exactly(2).times.with({ "time" => 1 }, :due_by).and_return(true)
      expect(obj).to receive(:update_sla_values).with(false, 1).and_return(true)
      expect(obj).to receive(:update_sla_values).with(false, 2).and_return(true)
      expect(obj).to receive(:update_sla_values).with(true, Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX).and_return(true)
      obj.send(:update_escalation_level_and_notify_listeners)
    end

    it 'should call escalate_to_agents and update_sla_values to max if escalation of current_escalation_level is present in escalations and escalate_to_agents returns true for escalation_level 1,2,3 and 4' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.due_by = 2.days.ago
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time, notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template],
                                      options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj).to receive(:escalations).exactly(4).times.and_return({ '1' => { "time" => 1 }, '2' => { "time" => 1 }, '3' => { "time" => 1 }, '4' => { "time" => 1 } })
      expect(obj).to receive(:escalate_to_agents).exactly(4).times.with({ "time" => 1 }, :due_by).and_return(true)
      expect(obj).to receive(:update_sla_values).with(false, 1).and_return(true)
      expect(obj).to receive(:update_sla_values).with(false, 2).and_return(true)
      expect(obj).to receive(:update_sla_values).with(false, 3).and_return(true)
      expect(obj).to receive(:update_sla_values).with(true, Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX).and_return(true)
      obj.send(:update_escalation_level_and_notify_listeners)
    end
  end

  context '#escalate_to_agents' do
    it 'should perform with escalation notify object' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time,
                                      notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template],
                                      options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(Sla::Escalation::Notify).to receive(:new).with(escalatable: entity, escalation: { "time" => 1 }, notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], escalation_attribute: :due_by, options: { entity_public_service: public_sla_service }).and_return(double(perform: true))
      res = obj.send(:escalate_to_agents, { "time" => 1 }, :due_by)
      expect(res).to eq(true)
    end
  end

  context '#escalation_type_without_time' do
    it 'should return resolution from resolution_time' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time,
                                      notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj.send(:escalation_type_without_time)).to eq(:resolution)
    end

    it 'should return response from response_time' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :response_time,
                                      notification_template: nil,
                                      options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj.send(:escalation_type_without_time)).to eq(:response)
    end
  end

  context '#current_time' do
    it 'should return current time' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time,
                                      notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj.send(:current_time).to_fs(:db)).to eq(Time.zone.now.to_fs(:db))
    end
  end

  context '#due_by' do
    it 'should return the due_by of the entity' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.due_by = 2.days.from_now
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time,
                                      notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj.send(:due_by).to_fs(:db)).to eq(entity.due_by.to_fs(:db))
    end

    it 'should memoize the due_by of the entity' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.due_by = 2.days.from_now
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time,
                                      notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj.send(:due_by).to_fs(:db)).to eq(entity.due_by.to_fs(:db))
      expect(obj.instance_variable_get(:@due_by).to_fs(:db)).to eq(entity.due_by.to_fs(:db))
    end
  end

  context '#current_escalation_level' do
    it 'should return escalation_level + 1 of the entity' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.escalation_level = 1
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time,
                                      notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj.send(:current_escalation_level)).to eq(2)
    end

    it 'should return 1 if escalation level is not present or zero' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.escalation_level = nil
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time,
                                      notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj.send(:current_escalation_level)).to eq(1)
    end
  end

  context '#update_sla_values' do
    it 'should call update_sla_values on entity' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.escalation_level = nil
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time,
                                      notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_level: 1, escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(entity).to receive(:update_sla_values).with('is_escalated', true, 1)
      obj.send(:update_sla_values, true, 1)
    end

    it 'should call update_sla_values on entity with is_escalated as false if escalation_level is max' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.escalation_level = nil
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: send("create_#{mod}_sla_policy"), escalation_type: :resolution_time,
                                      notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template],
                                      options: { escalation_level: Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX, escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(entity).to receive(:update_sla_values).with('is_escalated', false, Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX).and_call_original
      obj.send(:update_sla_values, false, Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX)
      expect(entity.is_escalated).to eq(false)
      expect(entity.escalation_level).to eq(Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX)
    end
  end

  context '#escalations' do
    it 'should return escalation of escalation_type_without_time' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.escalation_level = nil
      policy = send("create_#{mod}_sla_policy")
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: policy, escalation_type: :resolution_time,
                                      notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj.send(:escalations)).to eq(policy.escalations['resolution'])
    end

    it 'should memoize the escalation of escalation_type_without_time' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.escalation_level = nil
      policy = send("create_#{mod}_sla_policy")
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: policy, escalation_type: :resolution_time,
                                      notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj.send(:escalations)).to eq(policy.escalations['resolution'])
      expect(obj.instance_variable_get(:@escalations)).to eq(policy.escalations['resolution'])
    end
  end

  context '#escalations_configured?' do
    it 'should return false if escalations are not configured' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.escalation_level = nil
      policy = send("create_#{mod}_sla_policy")
      policy.escalations = nil
      policy.save
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: policy, escalation_type: :resolution_time,
                                      notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_attribute: :due_by, escalation_level: 1, entity_public_service: public_sla_service })
      expect(obj.send(:escalations_configured?)).to eq(false)
    end

    it 'should return true if escalations are configured' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.escalation_level = nil
      policy = send("create_#{mod}_sla_policy")
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: policy, escalation_type: :resolution_time,
                                      notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_level: 1, escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj.send(:escalations_configured?)).to eq(true)
    end
  end

  context '#escalation_enabled_for_priority?' do
    it 'should return false if escalation is not enabled for priority' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.escalation_level = nil
      policy = send("create_#{mod}_sla_policy")
      policy.sla_details.find_by(priority: entity.priority).update({ escalation_enabled: false })
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: policy, escalation_type: :resolution_time,
                                      notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_level: 1, escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj.send(:escalation_enabled_for_priority?)).to eq(false)
    end

    it 'should return true if escalation is enabled for priority' do
      sla_service = public_sla_service
      entity = send("create_#{mod}")
      entity.escalation_level = nil
      policy = send("create_#{mod}_sla_policy")
      obj = Sla::Escalation::Base.new(entity: entity, sla_policy: policy, escalation_type: :resolution_time,
                                      notification_template: sla_service.escalation_types_info[:resolution_time][:notification_template], options: { escalation_level: 1, escalation_attribute: :due_by, entity_public_service: public_sla_service })
      expect(obj.send(:escalation_enabled_for_priority?)).to eq(true)
    end
  end
end

RSpec.describe 'ChangeEscalationBase' do
  include Itil::ChangeHelper
  it_behaves_like 'Escalation Base', 'change'
end

RSpec.describe 'ProblemEscalationBase' do
  include Itil::ProblemHelper
  it_behaves_like 'Escalation Base', 'problem'
end
