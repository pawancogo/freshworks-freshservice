# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Itil::ApiControllerMethods, type: :helper do
  let(:dummy_class) do
    Class.new do
      include Itil::ApiControllerMethods
      attr_accessor :params

      def cname
        'release'
      end
      def action
        :create
      end
      def create?
        true
      end
      def partner_migration?
        true
      end

      # Needed to avoid missing method errors in the module
      def scoper
        OpenStruct.new(new: nil)
      end
    end
  end

  subject { dummy_class.new }

  before do

    subject.params = {
      type: 'RELEASE',
      'release' => {
        status: 'Completed',
        description: {}
      }
    }

    allow(ParamsHelper).to receive(:hash_like?).and_return(true)
  end

  context 'when create? and partner_migration? are true' do
    it 'includes :created_at in the fields' do
      expect(subject.send(:get_fields)).to include(:created_at)
    end
  end

  context 'when create? is false' do
    before { allow(subject).to receive(:create?).and_return(false) }

    it 'does not include :created_at' do
      expect(subject.send(:get_fields)).not_to include(:created_at)
    end
  end

  context 'when partner_migration? is false' do
    before { allow(subject).to receive(:partner_migration?).and_return(false) }

    it 'does not include :created_at' do
      expect(subject.send(:get_fields)).not_to include(:created_at)
    end
  end

  describe '#move_ws' do
    let(:move_ws_class) do
      Class.new do
        include Itil::ApiControllerMethods
        attr_accessor :params, :failed_ids

        def initialize
          @items = []
        end

        def cname
          :problem
        end

        def render_bulk_action_response
          # Mock render
        end

        def worker_enqueue_enabled
          false
        end

        attr_accessor :items
      end
    end

    let(:item1) { double('Item', display_id: 1, update: true) }
    let(:item2) { double('Item', display_id: 2, update: false) }
    let(:item3) { double('Item', display_id: 3, update: true) }

    subject { move_ws_class.new }

    before do
      subject.params = ActionController::Parameters.new(problem: { workspace_id: 32 })
      subject.items = [item1, item2, item3]
      allow(subject).to receive(:render_bulk_action_response)
    end

    it 'initializes @failed_ids and concatenates failed items' do
      subject.failed_ids = [100] # Pre-existing failed_ids from BR validation

      subject.send(:move_ws)

      # Should concatenate: [100] + [2] = [100, 2]
      expect(subject.failed_ids).to include(100, 2)
      expect(subject.failed_ids).not_to include(1, 3)
    end

    it 'creates empty @failed_ids if nil' do
      subject.failed_ids = nil

      subject.send(:move_ws)

      expect(subject.failed_ids).to eq([2])
    end
  end

  describe '#show' do
    # Covers api_controller_methods.rb line 229 (render_show_response if @response_data.present?)
    it 'calls render_show_response when @response_data is present after build_show_response' do
      show_dummy = dummy_class.new
      allow(show_dummy).to receive(:build_show_response) { show_dummy.instance_variable_set(:@response_data, { change: {} }) }
      allow(show_dummy).to receive(:render_show_response)
      show_dummy.send(:show)
      expect(show_dummy).to have_received(:render_show_response)
    end

    it 'does not call render_show_response when @response_data is blank after build_show_response' do
      show_dummy = dummy_class.new
      allow(show_dummy).to receive(:build_show_response) { show_dummy.instance_variable_set(:@response_data, nil) }
      allow(show_dummy).to receive(:render_show_response)
      show_dummy.send(:show)
      expect(show_dummy).not_to have_received(:render_show_response)
    end

    # Covers api_controller_methods.rb lines 237-239 (build_show_response stats branch - then)
    it 'sets @response_data with public_api_index_stats view when public API and sideload_options include stats' do
      show_dummy = dummy_class.new
      item = double('item', display_id: 1)
      show_dummy.instance_variable_set(:@item, item)
      show_dummy.instance_variable_set(:@parent_class, 'Problem')
      show_dummy.instance_variable_set(:@parent_root, 'problem')
      include_validation = double('include_validation', include_array: %w[stats])
      show_dummy.instance_variable_set(:@include_validation, include_validation)
      allow(show_dummy).to receive(:private_api?).and_return(false)
      allow(show_dummy).to receive(:increment_api_credit_by)
      allow(show_dummy).to receive(:sideload_options).and_return(%w[stats])
      allow(show_dummy).to receive(:ember_or_native_mobile?).and_return(false)
      allow(Problem::ProblemBlueprint).to receive(:render_as_hash).with(
        item,
        { view: :public_api_index_stats, root: :problem }
      ).and_return({ problem: { id: 1 } })

      show_dummy.send(:build_show_response)

      expect(show_dummy.instance_variable_get(:@response_data)).to eq({ problem: { id: 1 } })
      expect(Problem::ProblemBlueprint).to have_received(:render_as_hash).with(
        item,
        { view: :public_api_index_stats, root: :problem }
      )
    end

    # Covers api_controller_methods.rb line 237 else (sideload_options present but does not include 'stats')
    it 'does not use public_api_index_stats when public API and sideload_options do not include stats' do
      show_dummy = dummy_class.new
      item = double('item', display_id: 1)
      show_dummy.instance_variable_set(:@item, item)
      show_dummy.instance_variable_set(:@parent_class, 'Problem')
      show_dummy.instance_variable_set(:@parent_root, 'problem')
      include_validation = double('include_validation', include_array: %w[requester])
      show_dummy.instance_variable_set(:@include_validation, include_validation)
      allow(show_dummy).to receive(:private_api?).and_return(false)
      allow(show_dummy).to receive(:increment_api_credit_by)
      allow(show_dummy).to receive(:sideload_options).and_return(%w[requester])
      allow(show_dummy).to receive(:render_view_params).and_return({})
      allow(show_dummy).to receive(:ember_or_native_mobile?).and_return(false)
      allow(Problem::ProblemBlueprint).to receive(:render_as_hash).and_return({ problem: { id: 1 } })

      show_dummy.send(:build_show_response)

      expect(Problem::ProblemBlueprint).not_to have_received(:render_as_hash).with(
        item,
        hash_including(view: :public_api_index_stats)
      )
      expect(show_dummy.instance_variable_get(:@response_data)).to be_nil
    end
  end
end
