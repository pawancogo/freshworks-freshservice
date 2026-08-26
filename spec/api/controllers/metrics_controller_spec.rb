# frozen_string_literal: true
require 'spec_helper'
RSpec.describe MetricsController, type: :controller, v2_controller: true do
  before do
    setup
  end
  context 'when create api is called' do
    it 'returns success response' do
      post(:post_metrics, params: construct_params(feature_name: 'translator', module_name: 'Ticket', module_id: '1', event_type: 'click')[:params])
      assert_response(200)
    end
  end
end
