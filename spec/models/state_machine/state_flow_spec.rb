# frozen_string_literal:true
require 'spec_helper'

describe StateMachine::StateFlow do
  include StateFlowsHelper

  let(:statuses) { Itil::Status.status_id_by_key(Account.current, 'change') }

  describe '#published_now?, #deactived_now?, #activated_now?' do

    it 'should return published_now? true for published stateflow' do
      add_state_flow(StateMachine::StateFlow::STATES[:draft])
      @state_flow.status = StateMachine::StateFlow::STATES[:active]
      @state_flow.save
      expect(@state_flow.published_now? == true)
      expect(@state_flow.send(:push_to_central_v2?) == true)
    end

    it 'should return published_now? false for non-published stateflow' do
      add_state_flow(StateMachine::StateFlow::STATES[:active])
      @state_flow.status = StateMachine::StateFlow::STATES[:draft]
      @state_flow.save
      expect(@state_flow.published_now? == false)
    end

    it 'should return deactivated_now? true for deactivated stateflow' do
      add_state_flow(StateMachine::StateFlow::STATES[:active])
      @state_flow.status = StateMachine::StateFlow::STATES[:inactive]
      @state_flow.save
      expect(@state_flow.deactivated_now? == true)
      expect(@state_flow.send(:push_to_central_v2?) == true)
    end

    it 'should return deactivated_now? false for activated stateflow' do
      add_state_flow(StateMachine::StateFlow::STATES[:inactive])
      @state_flow.status = StateMachine::StateFlow::STATES[:active]
      @state_flow.save
      expect(@state_flow.deactivated_now? == false)
    end

    it 'should return activated_now? true for activated stateflow' do
      add_state_flow(StateMachine::StateFlow::STATES[:inactive])
      @state_flow.status = StateMachine::StateFlow::STATES[:active]
      @state_flow.save
      expect(@state_flow.activated_now? == true)
      expect(@state_flow.send(:push_to_central_v2?) == true)
    end

    it 'should return activated_now? false for deactivated stateflow' do
      add_state_flow(StateMachine::StateFlow::STATES[:active])
      @state_flow.status = StateMachine::StateFlow::STATES[:inactive]
      @state_flow.save
      expect(@state_flow.activated_now? == false)
    end
  end

  describe '#status_name' do
    StateMachine::StateFlow::STATES.each do |st_name, st_id|
      it "should return status_name #{st_name}" do
        add_state_flow(st_id)
        expect(@state_flow.status_name == { id: st_id, name: st_name })
      end
    end
  end

  describe '#parse_model_changes' do

    it 'should return parsed changes for activated stateflow' do
      add_state_flow(StateMachine::StateFlow::STATES[:inactive])
      @state_flow.status = StateMachine::StateFlow::STATES[:active]
      @state_flow.save
      expect(@state_flow.parse_model_changes(@state_flow.model_changes) == { status: [Enrichment::Constant::DONT_CARE_VALUE, @state_flow.status_name], toggled: true })
    end

    it 'should return parsed changes for published stateflow' do
      parent = add_state_flow(StateMachine::StateFlow::STATES[:draft])
      current = add_state_flow(StateMachine::StateFlow::STATES[:draft])
      current.parent_id = parent.id
      current.status = StateMachine::StateFlow::STATES[:active]
      current.save
      expect(current.parse_model_changes(current.model_changes) == { status: [Enrichment::Constant::DONT_CARE_VALUE, @state_flow.status_name] })
    end
  end

  it 'should return #central_v2_operation as update' do
    add_state_flow(StateMachine::StateFlow::STATES[:draft])
    expect(@state_flow.send(:central_v2_operation) == true)
  end

  it 'push_to_central_v2? should return false when stateflow moved from active to draft' do
    add_state_flow(StateMachine::StateFlow::STATES[:active])
    @state_flow.status = StateMachine::StateFlow::STATES[:draft]
    expect(@state_flow.send(:push_to_central_v2?) == false)
  end

  describe '#get_pubished_changes' do
    it 'should return added or removed states_list in central_changes' do
      parent = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 3, 4, 5] })
      current = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 2, 4, 5] })
      current.parent_id = parent.id
      current.status = StateMachine::StateFlow::STATES[:active]
      current.save
      expected_result = { added: [{ id: 2, name: statuses[2] }], removed: [{ id: 3, name: statuses[3] }] }
      expect(current.send(:get_published_changes, current.model_changes)[:state_list] == expected_result)
    end

    it 'should return only added in case of added in state_list in central_changes' do
      parent = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 3, 4, 5] })
      current = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 2, 3, 4, 5] })
      current.parent_id = parent.id
      current.status = StateMachine::StateFlow::STATES[:active]
      current.save
      expected_result = { added: [{ id: 2, name: statuses[2] }], removed: [] }
      expect(current.send(:get_published_changes, current.model_changes)[:state_list] == expected_result)
    end

    it 'should return only removed in case of removed in state_list in central_changes' do
      parent = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 3, 4, 5] })
      current = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 4, 5] })
      current.parent_id = parent.id
      current.status = StateMachine::StateFlow::STATES[:active]
      current.save
      expected_result = { removed: [{ id: 3, name: statuses[3] }], added: [] }
      expect(current.send(:get_published_changes, current.model_changes)[:state_list] == expected_result)
    end

    it 'should return reordered_states in case of reordering' do
      parent = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 3, 4, 5] })
      current = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 4, 3, 5] })
      current.parent_id = parent.id
      current.status = StateMachine::StateFlow::STATES[:active]
      current.save
      expect(current.send(:get_published_changes, current.model_changes)[:reordered_states])
    end

    it 'should return added transitions in state_transitions in central_changes' do
      parent = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 3, 4, 5] })
      current = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 4, 3, 5] })
      current.parent_id = parent.id
      current.status = StateMachine::StateFlow::STATES[:active]
      current.state_transitions << [add_state_transitions({ state_flow_id: current.id, from_state: 4, to_state: 3 })]
      current.save
      result = current.send(:get_published_changes, current.model_changes)
      expect(result[:state_transitions][:added]).to be_present
      expect(result[:state_transitions][:added].size == 1)
      expect(result[:state_transitions][:removed].size == 0)
    end

    it 'should return removed transitions in state_transitions in central_changes' do
      parent = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 3, 4, 5] })
      current = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 4, 3, 5] })
      current.parent_id = parent.id
      current.status = StateMachine::StateFlow::STATES[:active]
      current.state_transitions = [add_state_transitions({ state_flow_id: current.id, from_state: 1, to_state: 2 })]
      current.save
      result = current.send(:get_published_changes, current.model_changes)
      expect(result[:state_transitions][:removed]).to be_present
      expect(result[:state_transitions][:removed].size == 1)
      expect(result[:state_transitions][:added].size == 0)
    end

    it 'should return both added and removed transitions in state_transition in central_changes' do
      parent = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 3, 4, 5] })
      current = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 4, 3, 5] })
      current.parent_id = parent.id
      current.status = StateMachine::StateFlow::STATES[:active]
      current.state_transitions = [add_state_transitions({ state_flow_id: current.id, from_state: 1, to_state: 4 })]
      current.save
      result = current.send(:get_published_changes, current.model_changes)
      expect(result[:state_transitions][:removed]).to be_present
      expect(result[:state_transitions][:added]).to be_present
      expect(result[:state_transitions][:removed].size == 2)
      expect(result[:state_transitions][:added].size == 1)
    end

    it 'should not return state_properties field_lock_config if no change in lock fields in central_changes' do
      parent = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 3, 4, 5], state_properties: { field_lock_config: { "1": [1, 2, 3] } } })
      current = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 4, 5], state_properties: { field_lock_config: { "1": [1, 2, 3] } } })
      current.parent_id = parent.id
      current.status = StateMachine::StateFlow::STATES[:active]
      current.save
      result = current.send(:get_published_changes, current.model_changes)
      expect(result[:state_properties]).not_to be_present
    end

    it 'should return state_properties field_lock_config if parent lock fields is not present in central_changes' do
      parent = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 3, 4, 5] })
      current = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 4, 5], state_properties: { field_lock_config: { "1": [1, 3] } } })
      current.parent_id = parent.id
      current.status = StateMachine::StateFlow::STATES[:active]
      current.save
      result = current.send(:get_published_changes, current.model_changes)
      expected_result = { field_lock_config: [Enrichment::Constant::DONT_CARE_VALUE, [{ id: '1', name: statuses[1] }]] }
      expect(result[:state_properties]).to be_present
      expect(result[:state_properties] == expected_result)
    end

    it 'should return state_properties field_lock_config if parent lock fields is not present in central_changes' do
      parent = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 3, 4, 5], state_properties: { field_lock_config: { "1": [1, 2, 3] } } })
      current = add_state_flow(StateMachine::StateFlow::STATES[:draft], { state_list: [1, 4, 5], state_properties: { field_lock_config: { "1": [1, 3] } } })
      current.parent_id = parent.id
      current.status = StateMachine::StateFlow::STATES[:active]
      current.save
      result = current.send(:get_published_changes, current.model_changes)
      expected_result = { field_lock_config: [Enrichment::Constant::DONT_CARE_VALUE, [{ id: '1', name: statuses[1] }]] }
      expect(result[:state_properties]).to be_present
      expect(result[:state_properties] == expected_result)
    end

    it 'Itil::StateFlowCentralMethods#parse_model_changes should parse status changes only if present' do
      test_instance = Object.new.extend(Itil::StateFlowCentralMethods)
      res = test_instance.parse_model_changes({status: Itil::StateFlowCentralMethods::ACTIVATED})
      expect(res[:status].first).to eq(Enrichment::Constant::DONT_CARE_VALUE)

      res = test_instance.parse_model_changes({})
      expect(res[:toggled]).to eq(true)
      expect(res[:status].present?).to eq(false)
    end
  end

  describe '#push_to_central_v2' do
    it 'should should not raise error if no model_changes is present' do
      add_state_flow(StateMachine::StateFlow::STATES[:draft])
      @state_flow.instance_variable_set(:@model_changes, nil)
      expect { @state_flow.send(:push_to_central_v2?) }.not_to raise_error
    end

    it 'should raise error if published_now? method uses @model_changes not model_changes if no model_changes present' do
      module StateFlowCentralMethodsTest
        def published_now?
          @model_changes[:status].eql?(self.class.const_get('PUBLISHED'))
        end
      end
      StateMachine::StateFlow.send :include, StateFlowCentralMethodsTest
      add_state_flow(StateMachine::StateFlow::STATES[:draft])
      @state_flow.instance_variable_set(:@model_changes, nil)
      expect { @state_flow.send(:push_to_central_v2?) }.to raise_error(NoMethodError)
    ensure
      StateMachine::StateFlow.send :include, Itil::StateFlowCentralMethods
    end
  end
end
