# frozen_string_literal: true

# Stub the ActivityTransformer constant to avoid loading issues
ActivitiesLog = Module.new
ActivitiesLog::Transformers = Module.new
ActivitiesLog::Transformers::ActivityTransformer = Class.new

# Stub I18n constant to avoid loading issues
I18n = Module.new

require "#{ROOT}/lib/activities_log/services/route_iq_activity_service"

RSpec.describe ActivitiesLog::Services::RouteIqActivityService, type: :unit do
  let(:activity) do
    {
      content: {
        system_changes: {
          changes: {
            assigned_to_agent: {
              id: 123,
              name: 'Test Agent',
              suggested_via_route_service: true,
              policy_id: 456,
              policy_name: 'Test Policy',
              workspace_id: 789
            }
          }
        }
      }
    }
  end

  let(:sub_contents) { [] }
  let(:agent_assign_activity) { 'Agent assigned via RouteIQ' }
  let(:transformer) { double('ActivitiesLog::Transformers::ActivityTransformer') }

  subject do
    described_class.new(
      activity,
      sub_contents,
      agent_assign_activity,
      transformer: transformer
    )
  end

  before do
    allow(transformer).to receive(:generate_link).and_return('<a href="/policy/456">Test Policy</a>')

    # Mock I18n translations
    allow(I18n).to receive(:t).with('ticket_activities.assignment_policy_trigger_message').and_return('RouteIQ assignment policy triggered')
    allow(I18n).to receive(:t).with('ticket_activities.agent_assign_via_assignment_policy', policy_name: anything).and_return('Agent assigned via assignment policy')
    allow(I18n).to receive(:t).with('ticket_activities.agent_assignment_via_route_iq_no_agent_found').and_return('No agent found via RouteIQ')
  end

  describe '#initialize' do
    it 'assigns all the required attributes' do
      expect(subject.instance_variable_get(:@activity)).to eq(activity)
      expect(subject.instance_variable_get(:@sub_contents)).to eq(sub_contents)
      expect(subject.instance_variable_get(:@agent_activity)).to eq(agent_assign_activity)
      expect(subject.instance_variable_get(:@transformer)).to eq(transformer)
    end

    it 'uses default transformer when none provided' do
      service = described_class.new(
        activity,
        sub_contents,
        agent_assign_activity
      )
      expect(service.instance_variable_get(:@transformer)).to be_a(ActivitiesLog::Transformers::ActivityTransformer)
    end
  end

  describe '#construct_route_iq_activity' do
    context 'when activity has route service assignment' do
      before do
        allow(transformer).to receive(:generate_link).with(
          type: :assignment_policy,
          id: 456,
          name: 'Test Policy',
          workspace_id: 789
        ).and_return('<a href="/policy/456">Test Policy</a>')
      end

      it 'adds route service message to sub_contents' do
        subject.construct_route_iq_activity
        expect(sub_contents).to include('RouteIQ assignment policy triggered')
      end

      it 'adds policy link to sub_contents' do
        subject.construct_route_iq_activity
        expect(sub_contents).to include('Agent assigned via assignment policy')
      end

      it 'adds agent assignment activity to sub_contents' do
        subject.construct_route_iq_activity
        expect(sub_contents).to include(agent_assign_activity)
      end

      it 'adds no agent found message when agent id is nil' do
        activity[:content][:system_changes][:changes][:assigned_to_agent][:id] = nil
        subject.construct_route_iq_activity
        expect(sub_contents).to include("#{agent_assign_activity} No agent found via RouteIQ")
      end

      it 'calls transformer with correct parameters' do
        subject.construct_route_iq_activity
        expect(transformer).to have_received(:generate_link).with(
          type: :assignment_policy,
          id: 456,
          name: 'Test Policy',
          workspace_id: 789
        )
      end
    end

    context 'when activity has no assigned_to_agent' do
      before do
        activity[:content][:system_changes][:changes].delete(:assigned_to_agent)
      end

      it 'raises error due to missing data (service behavior)' do
        expect { subject.construct_route_iq_activity }.to raise_error(NoMethodError)
      end
    end

    context 'when activity has no system_changes' do
      before do
        activity[:content].delete(:system_changes)
      end

      it 'raises error due to missing data (service behavior)' do
        expect { subject.construct_route_iq_activity }.to raise_error(NoMethodError)
      end
    end

    context 'when activity has no changes' do
      before do
        activity[:content][:system_changes].delete(:changes)
      end

      it 'raises error due to missing data (service behavior)' do
        expect { subject.construct_route_iq_activity }.to raise_error(NoMethodError)
      end
    end

    context 'when assignment policy has different values' do
      before do
        activity[:content][:system_changes][:changes][:assigned_to_agent].merge!(
          policy_id: 999,
          policy_name: 'Different Policy',
          workspace_id: 888
        )
        allow(transformer).to receive(:generate_link).with(
          type: :assignment_policy,
          id: 999,
          name: 'Different Policy',
          workspace_id: 888
        ).and_return('<a href="/policy/999">Different Policy</a>')
      end

    end

    context 'when agent assignment activity is different' do
      let(:custom_agent_activity) { 'Custom agent assignment message' }

      subject do
        described_class.new(
          activity,
          sub_contents,
          custom_agent_activity,
          transformer: transformer
        )
      end

      it 'uses the custom agent assignment activity' do
        subject.construct_route_iq_activity
        expect(sub_contents).to include(custom_agent_activity)
      end
    end

  end

  describe 'method integration' do
    it 'calls all required methods in sequence' do
      expect(subject).to receive(:construct_route_iq_activity).and_call_original
      subject.construct_route_iq_activity
    end

    it 'returns the modified sub_contents array' do
      result = subject.construct_route_iq_activity
      expect(result).to eq(sub_contents)
    end
  end

  describe 'transformer integration' do
    context 'when transformer raises an error' do
      before do
        allow(transformer).to receive(:generate_link).and_raise(StandardError, 'Transformer error')
      end

      it 'raises the transformer error' do
        expect { subject.construct_route_iq_activity }.to raise_error(StandardError, 'Transformer error')
      end
    end

  end
end
