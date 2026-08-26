# frozen_string_literal: true

module RuboCop
  module Cop
    class DisableCurrentPrivateApi < RuboCop::Cop::Base
      # Identifies setting/unsetting of Current.private_api.
      # More often we have seen that spec set private_api as true or false
      # and then fail to clear them. This state is leaked to other specs and
      # leads to flakiness during the CI run
      #
      # # bad
      # it 'should enqueue offboarding_request payload for create' do
      #   Current.private_api = true
      #   ...
      #   @test_offb_req.safe_send(:push_to_central_v2)
      #   @test_offb_req.save
      # end
      #
      # # good
      # it 'should enqueue offboarding_request payload for create', :sidekiq_testing_inline do
      #   stub_private_api
      #   ...
      #   @test_offb_req.safe_send(:push_to_central_v2)
      #   @test_offb_req.save
      # end
      #
      # #bad
      # context "#from fulfill SR - consumable" do
      #   before do
      #     @account.reload
      #     Current.private_api = true
      #   end
      # end
      #
      # #good
      # context "#from fulfill SR - consumable", :sidekiq_testing_inline do
      #   before do
      #     @account.reload
      #     stub_private_api
      #   end
      # end
      # #bad
      # before(:all) do
      #   @account.reload
      #   Current.private_api = true
      # end
      #
      # #good
      # Since we are stubbing we will not be able to add it to the before(:all) block
      # before(:all) do
      #   @account.reload
      # end
      # before(:each) do
      #   stub_private_api
      # end
      MSG = 'Do not set Current.private_api directly, stub them using stub_private_api instead'

      def_node_matcher :private_api?, <<~PATTERN
        (send (const nil? :Current) :private_api= ...)
      PATTERN

      def on_send(node)
        add_offense(node) if private_api?(node)
      end
    end
  end
end
