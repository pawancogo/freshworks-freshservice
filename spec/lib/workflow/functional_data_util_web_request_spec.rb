# frozen_string_literal: false

require 'spec_helper'

RSpec.describe Workflow::FunctionalDataUtil, type: :unit do
  include TicketHelper
  include Workflow::FunctionalDataUtil
  include WorkflowsHelper
  include Itil::ItilModuleHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper
  include Itil::ApprovalHelper
  include WorkspaceHelper
  include Workflow::FunctionalNodesUtil
  include Va::Util

  let(:dummy_class) do
    Class.new do
      include Workflow::FunctionalNodesUtil
      include Workflow::FunctionalDataUtil
      include Va::Util
    end
  end

  let(:util) { dummy_class.new }

  before(:each) do
    @account.reload
    @account.make_current
  end

  describe '#resolve_test_params' do
    let(:render_hash) { { 'ticket' => { 'subject' => 'Test Subject' } } }

    it 'forwards default empty options to string liquid resolution' do
      expect(util).to receive(:resolve_test_params_string_liquid).with(
        render_hash, "{{ticket.subject}}", {}
      ).and_call_original
      util.resolve_test_params(render_hash, "{{ticket.subject}}")
    end

    it 'resolves string templates with web_request JSON liquid mode' do
      result = util.resolve_test_params(
        render_hash,
        "{{ticket.subject}}",
        false,
        { node_type: :web_request }
      )
      expect(result).to eq('Test Subject')
    end

    it 'returns empty string on liquid error for string branch with web_request options' do
      result = util.resolve_test_params(
        render_hash,
        "{{this is not valid liquid",
        false,
        { node_type: :web_request }
      )
      expect(result).to eq('')
    end

    it 'forwards web_request options to string liquid resolution' do
      opts = { node_type: :web_request }
      expect(util).to receive(:resolve_test_params_string_liquid).with(
        render_hash, "{{ticket.subject}}", opts
      ).and_call_original
      util.resolve_test_params(render_hash, "{{ticket.subject}}", false, opts)
    end
  end

  describe '#resolve_test_params_string_liquid' do
    let(:render_hash) { { 'ticket' => { 'subject' => 'Test Subject' } } }

    it 'parses and renders without JSON content type when options omit web_request' do
      result = util.send(:resolve_test_params_string_liquid, render_hash, "{{ticket.subject}}", {})
      expect(result).to eq('Test Subject')
    end

    it 'parses and renders with JSON content type when node_type is web_request' do
      result = util.send(
        :resolve_test_params_string_liquid,
        render_hash,
        "{{ticket.subject}}",
        { node_type: :web_request }
      )
      expect(result).to eq('Test Subject')
    end
  end
end
