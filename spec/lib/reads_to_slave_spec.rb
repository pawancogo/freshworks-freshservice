# frozen_string_literal: true

require 'spec_helper'

describe ApplicationController, type: :controller do
  setup :activate_authlogic

  describe 'reads_to_slave' do
    controller do
      include ReadsToSlave

      def index; end
    end
    it 'index should invoke and run around replica' do
      expect(controller).to receive(:run_on_replica)
      get :index
    end
  end
end
