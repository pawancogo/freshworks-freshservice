# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Itil::ApiControllerMethods, type: :helper do
  describe '#tabs_data' do
    let(:tabs_class) do
      Class.new do
        include Itil::ApiControllerMethods
        attr_accessor :params
        attr_writer :cname_value

        def cname
          @cname_value || 'change'
        end

        def action
          :show
        end

        def create?
          false
        end

        def scoper
          OpenStruct.new(new: nil)
        end
      end
    end

    let(:account) do
      double('Account',
             itsm_change_risk_mgmt?: risk_mgmt_enabled,
             devops_platform_enabled?: false,
             itam_powered_from_device42?: false)
    end

    let(:tasks_scope) { double('tasks_scope', size: 0) }
    let(:item) do
      double('Item', conversation_count: 0, itil_tasks: double(exclude_archived_ws: tasks_scope))
    end

    subject do
      instance = tabs_class.new
      instance.instance_variable_set(:@item, item)
      instance.instance_variable_set(:@associations_count, 0)
      instance.instance_variable_set(:@assoc_modules, [])
      instance
    end

    before do
      allow(subject).to receive(:current_account).and_return(account)
      allow(subject).to receive(:cmdb_feature?).and_return(false)
      allow(subject).to receive(:show_impacted_services?).and_return(false)
      allow(subject).to receive(:fetch_approvals_count).and_return(0)
    end

    context 'when itsm_change_risk_mgmt? is true and cname is change' do
      let(:risk_mgmt_enabled) { true }

      it 'includes the risk tab' do
        tabs = subject.send(:tabs_data)
        expect(tabs.map { |t| t[:name] }).to include('risk')
      end
    end

    context 'when itsm_change_risk_mgmt? is false and cname is change' do
      let(:risk_mgmt_enabled) { false }

      it 'does not include the risk tab' do
        tabs = subject.send(:tabs_data)
        expect(tabs.map { |t| t[:name] }).not_to include('risk')
      end
    end

    context 'when itsm_change_risk_mgmt? is true but cname is not change' do
      let(:risk_mgmt_enabled) { true }

      it 'does not include the risk tab' do
        subject.cname_value = 'problem'
        tabs = subject.send(:tabs_data)
        expect(tabs.map { |t| t[:name] }).not_to include('risk')
      end
    end
  end
end
