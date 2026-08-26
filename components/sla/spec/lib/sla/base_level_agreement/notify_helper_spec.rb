# frozen_string_literal: true
RSpec.describe BaseLevelAgreement::NotifyHelper do
  include described_class

  context '#calculate_agents_to_be_notified' do
    it 'should return unique agents' do
      escalation = { ag_list: [1, 2], agents_id: [1, 2] }
      escalatable = double('escalatable')
      allow(escalatable).to receive_message_chain(:responder, :id).and_return(1)
      allow(escalatable).to receive_message_chain(:responder, :reporting_manager_id).and_return(2)
      allow(Current).to receive(:agent_group_list).and_return({ 1 => [1, 2], 2 => [2, 3] })
      expect(calculate_agents_to_be_notified(escalation, escalatable)).to eq([1, 2, 3])
    end

    it 'should return empty array if calculate_agents_from_groups and calculate_agents_from_agent_list returns []' do
      escalation = { ag_list: [1, 2], agents_id: [] }
      escalatable = double('escalatable')
      allow(escalatable).to receive_message_chain(:responder, :id).and_return(nil)
      allow(escalatable).to receive_message_chain(:responder, :reporting_manager_id).and_return(nil)
      allow(Current).to receive(:agent_group_list).and_return({ 1 => [], 2 => [] })
      expect(calculate_agents_to_be_notified(escalation, escalatable)).to eq([])
    end
  end

  context '#calculate_agents_from_groups' do
    it 'should return agents_id' do
      escalation = { ag_list: [1, 2] }
      allow(Current).to receive(:agent_group_list).and_return({ 1 => [1, 2], 2 => [2, 3] })
      expect(calculate_agents_from_groups(escalation)).to eq([1, 2, 2, 3])
    end

    it 'should return empty array if escalation[:ag_list] is not an array' do
      escalation = { ag_list: nil }
      allow(Current).to receive(:agent_group_list).and_return({ 1 => [1, 2], 2 => [2, 3] })
      expect(calculate_agents_from_groups(escalation)).to eq([])
    end

    it 'should return empty array if escalation[:ag_list] is an empty array' do
      escalation = { ag_list: [] }
      allow(Current).to receive(:agent_group_list).and_return({ 1 => [1, 2], 2 => [2, 3] })
      expect(calculate_agents_from_groups(escalation)).to eq([])
    end

    it 'should return empty array if escalation[:ag_list] is an empty array' do
      escalation = { ag_list: [1, 2] }
      allow(Current).to receive(:agent_group_list).and_return({ 1 => [], 2 => [] })
      expect(calculate_agents_from_groups(escalation)).to eq([])
    end
  end

  context '#calculate_agents_from_agent_list' do
    it 'should return agents_id' do
      escalation = { agents_id: [1, 2] }
      escalatable = double('escalatable')
      allow(escalatable).to receive_message_chain(:responder, :id).and_return(1)
      allow(escalatable).to receive_message_chain(:responder, :reporting_manager_id).and_return(2)
      expect(calculate_agents_from_agent_list(escalation, escalatable)).to eq([1, 2])
    end

    it 'should return empty array if escalation[:agents_id] is not an array' do
      escalation = { agents_id: nil }
      escalatable = double('escalatable')
      allow(escalatable).to receive_message_chain(:responder, :id).and_return(1)
      allow(escalatable).to receive_message_chain(:responder, :reporting_manager_id).and_return(2)
      expect(calculate_agents_from_agent_list(escalation, escalatable)).to eq([])
    end

    it 'should return empty array if escalation[:agents_id] is an empty array' do
      escalation = { agents_id: [] }
      escalatable = double('escalatable')
      allow(escalatable).to receive_message_chain(:responder, :id).and_return(1)
      allow(escalatable).to receive_message_chain(:responder, :reporting_manager_id).and_return(2)
      expect(calculate_agents_from_agent_list(escalation, escalatable)).to eq([])
    end

    it 'should add reporting manager and agent assigned id if user placeholder values are present in agents_id' do
      escalation = { agents_id: [BaseLevelAgreement::USER_PLACE_HOLDER[:reporting_manager], BaseLevelAgreement::USER_PLACE_HOLDER[:agent_assigned], 20, 21] }
      escalatable = double('escalatable')
      allow(escalatable).to receive_message_chain(:responder, :id).and_return(111)
      allow(escalatable).to receive_message_chain(:responder, :reporting_manager_id).and_return(222)
      expect(calculate_agents_from_agent_list(escalation, escalatable)).to eq([222, 111, 20, 21])
    end

    it 'should not add reporting manager and agent assigned if responder is nil and placeholder values are present in agents_id' do
      escalation = { agents_id: [BaseLevelAgreement::USER_PLACE_HOLDER[:reporting_manager], BaseLevelAgreement::USER_PLACE_HOLDER[:agent_assigned], 20, 21] }
      escalatable = double('escalatable')
      allow(escalatable).to receive_message_chain(:responder, :id).and_return(nil)
      allow(escalatable).to receive_message_chain(:responder, :reporting_manager_id).and_return(nil)
      expect(calculate_agents_from_agent_list(escalation, escalatable)).to eq([20, 21])
    end
  end

  context '#calculate_escalation_time' do
    Helpdesk::SlaPolicy.escalation_time_names_by_key.each do |key, value|
      it "should return #{value.downcase} if escalation[:time] is #{key}" do
        escalation = { time: key }
        res = value.downcase.split(' ', 2)
        if key == 0
          expect(calculate_escalation_time(escalation)).to eq('just expired')
        elsif key < 0
          expect(calculate_escalation_time(escalation)).to eq("in #{res[1]}")
        else
          expect(calculate_escalation_time(escalation)).to eq("#{res[1]} ago")
        end
      end
    end
  end
end
