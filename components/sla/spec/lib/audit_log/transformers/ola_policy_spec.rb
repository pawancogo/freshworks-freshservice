# frozen_string_literal: true

require_relative '../../../spec_helper'
load 'support/audit_log/ola_policy_helper.rb'

describe AuditLog::Transformers::OlaPolicy do
  let(:klass) { AuditLog::Transformers::OlaPolicy }


  context "#change ola policy" do

    it "transform policy creation with group, agent and department condition" do
     hypertrail_response = mock_ola_policy_response(:create, :change, [:group_id, :department_id])
     transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
     expect(transformed_object.first).to eq(I18n.t("audit_log.ola_policy.create.name", name: 'test ola policy'))
     expect(transformed_object.join).to include('Added  Group is: <strong>Incident Team</strong>')
     expect(transformed_object.join).to include('Added  Department is: <strong>Finance</strong>')
   end

    it "transform policy creation with impact, risk and change_type condition events" do
     hypertrail_response = mock_ola_policy_response(:create, :change, [:risk, :impact, :change_type])
     transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
     expect(transformed_object.join).to include('Added  Risk is: <strong>Medium</strong>')
     expect(transformed_object.join).to include('Added  Impact is: <strong>Low</strong>')
     expect(transformed_object.join).to include('Added  Change Type is: <strong>Standard</strong>')
   end

    it "transform policy update with group, department and priority conditions" do
     parent_entity_name = :change
     hypertrail_response = mock_ola_policy_response(:update, parent_entity_name, [:group_id, :department_id, :priority])
     transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
     expect(transformed_object.first).to eq("<p>Renamed OLA Policy from <strong>test ola policy</strong> to <strong>update test ola policy</strong></p>")
     expect(transformed_object.join).to include(I18n.t('audit_log.ola_policy.parent_entity_conditions_msg', parent_entity: I18n.t("breadcrumb.#{parent_entity_name}_singular")))
     expect(transformed_object.join).to include('<div>Deleted  Group is: <strong>Capacity Management Team</strong> and Added  Group is: <strong>Incident Team</strong></div>')
     expect(transformed_object.join).to include('<div>Deleted  Department is: <strong>Sales</strong> and Added  Department is: <strong>Finance</strong></div>')
     expect(transformed_object.join).to include('<div>Deleted  Priority is: <strong>Low</strong> and Added  Priority is: <strong>High</strong></div>')
   end

    it "transform deleted ola policy" do
     hypertrail_response = mock_ola_policy_response(:destroy, :change)
     transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
     expect(transformed_object.first).to eq(I18n.t('audit_log.ola_policy.delete.deleted_olapolicy', ola_policy_name: 'test ola policy'))
   end
  end

  context "#ticket ola policy" do
    it "transform policy creation with group, agent and department condition" do
      hypertrail_response = mock_ola_policy_response(:create, :ticket, [:group_id, :department_id])
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.first).to eq(I18n.t("audit_log.ola_policy.create.name", name: 'test ola policy'))
      expect(transformed_object.join).to include('Added  Group is: <strong>Incident Team</strong>')
      expect(transformed_object.join).to include('Added  Department is: <strong>Finance</strong>')
    end

    it "transform policy update with escalation hierarchy" do
      hypertrail_response = mock_ola_policy_response(:update, :ticket, [])
      hypertrail_response[:data][:content][:changes].delete(:conditions)
      hypertrail_response[:data][:content][:changes].delete(:ola_detail_changes)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('<div>Set Escalation hierarchy when a task is not resolved on time to Level 1: Escalate <strong>After 2 Hours</strong> to <strong>Assigned agent</strong></div>')
    end

    it "transform policy for activation or deactivation of ola policy" do
      hypertrail_response = mock_ola_policy_response(:update, :ticket, [])
      hypertrail_response[:data][:content][:changes].except!(:conditions, :ola_detail_changes, :escalation_hierarchy, :name, :description)
      hypertrail_response[:data][:content][:changes][:active] = [true, false]
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include(I18n.t('audit_log.ola_policy.update.disabled_olapolicy'))
      hypertrail_response[:data][:content][:changes][:active] = [false, true]
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include(I18n.t('audit_log.ola_policy.update.enabled_olapolicy'))
      hypertrail_response[:data][:content][:changes][:position] = [1, 3]
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('<p>Position changed from 1 to 3</p>')
    end

    it "transform policy creation with impact, risk, priority condition events" do
      hypertrail_response = mock_ola_policy_response(:create, :ticket, [:risk, :impact, :priority, :urgency])
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('Added  Risk is: <strong>Medium</strong>')
      expect(transformed_object.join).to include('Added  Impact is: <strong>Low</strong>')
    end

    it "transform policy update with group and department conditions" do
      hypertrail_response = mock_ola_policy_response(:update, :ticket, [:group_id, :department_id, :urgency])
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.first).to eq("<p>Renamed OLA Policy from <strong>test ola policy</strong> to <strong>update test ola policy</strong></p>")
      expect(transformed_object.join).to include('<div>Deleted  Group is: <strong>Capacity Management Team</strong> and Added  Group is: <strong>Incident Team</strong></div>')
      expect(transformed_object.join).to include('<div>Deleted  Department is: <strong>Sales</strong> and Added  Department is: <strong>Finance</strong></div>')
    end

    it 'transform policy update with ticket type and sub-conditions' do
      hypertrail_response = mock_ola_policy_response(:update, :ticket, [:ticket_type])
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('Deleted  Service Item includes: <strong>Apple iMac</strong> and Added  Service Item includes: <strong>Apple iMac and Adobe indesign</strong>')
      expect(transformed_object.join).to include('Deleted  Service Category does not include: <strong>Hardware Provisioning</strong> and Added  Service Category does not include: <strong>Hardware Provisioning and Software Installation</strong>')
    end

    it "transform deleted ola policy" do
      hypertrail_response = mock_ola_policy_response(:destroy, :change)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.first).to eq(I18n.t('audit_log.ola_policy.delete.deleted_olapolicy', ola_policy_name: 'test ola policy'))
    end
  end

  context "#Ola policy with task Conditions" do

    it "transform policy creation with ticket task fields" do
      hypertrail_response = mock_ola_policy_response(:create, :ticket_task_form, [:group_id, :title])
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include(I18n.t('audit_log.ola_policy.task_conditions_msg'))
      expect(transformed_object.join).to include('<div>Added  Title contains: <strong>helloworld</strong></div>')
      expect(transformed_object.join).to include('<div>Added  Group is: <strong>Incident Team</strong></div>')
    end

    it 'transform ola policy update with ticket task fields' do
      hypertrail_response = mock_ola_policy_response(:update, :ticket_task_form, [:group_id, :title])
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('<div>Deleted  Group is: <strong>Capacity Management Team</strong> and Added  Group is: <strong>Incident Team</strong></div>')
      expect(transformed_object.join).to include('<div>Deleted  Title is: <strong>hello</strong> and Added  Title contains: <strong>helloworld</strong></div>')
    end
  end

  context '#General Ola policy updates' do
    it 'transform ola policy with business calendar override' do
      escalate_level = 1
      hypertrail_response = mock_ola_policy_response(:update, :release, ['First name', :release_type])
      hypertrail_response[:data][:content][:changes][:ola_detail_changes].except!(:resolution_time_unit, :resolution_time)
      hypertrail_response[:data][:content][:changes][:conditions].except!(:match_type)
      hypertrail_response[:data][:content][:changes][:escalation_hierarchy].except!("resolution_time_#{escalate_level}".to_sym)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('<div>Changed OLA Target operational hours from <strong>Business Hours</strong> to <strong>Calendar Hours</strong></div>')
      expect(transformed_object.join).to include('<div>Deleted  Release Type includes: <strong>Minor and Standard</strong> and Added  Release Type <strong>is empty</strong></div>')
    end

    it 'transform ola policy with problem default fields' do
      hypertrail_response = mock_ola_policy_response(:update, :problem, [:impact, :priority])
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include(I18n.t('audit_log.ola_policy.parent_entity_conditions_msg', parent_entity: I18n.t("breadcrumb.problem_singular")))
      expect(transformed_object.join).to include('<div>Deleted  Impact is: <strong>Medium</strong> and Added  Impact is: <strong>Low</strong></div>')
      expect(transformed_object.join).to include('<div>Deleted  Priority is: <strong>Low</strong> and Added  Priority is: <strong>High</strong></div>')
    end

    it 'transform ola policy with release default fields' do
      hypertrail_response = mock_ola_policy_response(:update, :release, [:priority])
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include(I18n.t('audit_log.ola_policy.parent_entity_conditions_msg', parent_entity: I18n.t("breadcrumb.release_singular")))
      expect(transformed_object.join).to include('<div>Deleted  Priority is: <strong>Low</strong> and Added  Priority is: <strong>High</strong></div>')
    end

    it 'transform policy for name and description update' do
      hypertrail_response = mock_ola_policy_response(:update, :change, [])
      hypertrail_response[:data][:content][:changes].except!(:conditions, :ola_detail_changes, :escalation_hierarchy)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('<p>Renamed OLA Policy from <strong>test ola policy</strong> to <strong>update test ola policy</strong></p>')
      expect(transformed_object.join).to include('<div>Changed description from <strong>applies to tasks part of change management</strong> to <strong>applies for supply management tasks</strong></div>')
    end
  end
end
