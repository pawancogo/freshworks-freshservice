require 'spec_helper'

RSpec.describe GroupsHelper, :type => :helper do 
    include GroupHelper

    before_all do
        @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
    end

    before do
        allow(helper).to receive(:current_account).and_return(@account)
    end

    it "should return all technicians and nil escalate_to in proper format" do
        agent_name = "FirstName SecondName Sr"
        new_agent = add_agent(@account, { name: agent_name,
        email: Faker::Internet.email,
        active: 1,
        agent: 1,
        role: 1,
        ticket_permission: 3,
        role_ids: ["#{@agent_role.id}"]})
        technicians, escalate_to = get_technicians_and_escalate_to(@account.id, nil)
        new_agent.destroy
        expected_technicians = [{id: "", value: "None", text: "None"},
                                {id: 1, value: "Support", text: "Support"},
                                {id: new_agent.id, value: agent_name, text: agent_name}]
        expected_escalate_to = {id: "", text: "", value: ""} 
        expect(technicians).to match_array(expected_technicians)
        expect(escalate_to).to eq(expected_escalate_to)             
    end

    it "should return all technicians and escalate_to" do
        agent_name = "Escalate AgentName Sr"
        new_agent = add_agent(@account, { name: agent_name,
        email: Faker::Internet.email,
        active: 1,
        agent: 1,
        role: 1,
        ticket_permission: 3,
        role_ids: ["#{@agent_role.id}"]})
        technicians, escalate_to = get_technicians_and_escalate_to(@account.id, new_agent.id)
        new_agent.destroy
        expected_technicians = [{id: "", value: "None", text: "None"},
                                {id: 1, value: "Support", text: "Support"},
                                {id: new_agent.id, value: agent_name, text: agent_name}]
        expected_escalate_to = {id: new_agent.id, value: agent_name, text: agent_name}
        expect(technicians).to match_array(expected_technicians) 
        expect(escalate_to).to eq(expected_escalate_to)             
    end

  context '#get_awaiting_approval_agents' do

    let(:work_schedule) { double('WorkSchedule', name: Faker::Lorem.word) }

    before_all do
      @restricted_group = create_group_with_agents(@account, {restricted: true, agent_list: [@agent.id], leader_list: [@agent.id]})
      FactoryBot.create(:approval_module_mapping, actionable_id: @restricted_group.id, actionable_type: 'Group', approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], actionable_data: @agent.id, actionable_method: 0)
    end

    before do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
    end

    it 'includes the work schedule name in the response when the user has an associated work schedule' do
      allow_any_instance_of(User).to receive(:work_schedule).and_return(work_schedule)
      pending_members = get_awaiting_approval_agents(@restricted_group)[0]
      expect(pending_members.first.keys).to include(:work_schedule_name)
      expect(pending_members.first[:work_schedule_name]).to eq(work_schedule.name)
    end

    it 'returns nil for the work schedule name when the user has no associated work schedule' do
      allow_any_instance_of(User).to receive(:work_schedule).and_return(nil)
      pending_members = get_awaiting_approval_agents(@restricted_group)[0]
      expect(pending_members.first[:work_schedule_name]).to be_nil
    end
  end
end