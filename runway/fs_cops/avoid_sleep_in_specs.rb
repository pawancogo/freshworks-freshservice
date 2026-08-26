# frozen_string_literal: true
module RuboCop
  module Cop
    # This cop checks the usage of sleep in specs. Usage of sleep in specs
    # affects the performance of the test suite.
    #
    # The below are the alternatives to using sleep in specs:
    #
    #   # Scenario 1: Asserting that the dates are updated
    #
    #   # bad:
    #
    #   test_article = create_article
    #   old_modified_at = test_article.modified_at
    #   sleep(5)
    #   put :update, format: :json, params: { id: test_article.id, name: 'updated name' } }
    #   old_modified_at.should_not eq test_article.modified_at
    #
    #   # good
    #
    #   test_article = nil
    #   Timecop.freeze(Time.zone.now - 1.day) do
    #     test_article = create_article
    #   end
    #   old_modified_at = test_article.modified_at
    #   put :update, format: :json, params: { id: test_article.id, name: 'updated name' } }
    #   old_modified_at.should_not eq test_article.modified_at
    #

    #   # Scenario 2: Processing a action at a different time
    #
    #   # bad:
    #
    #   Sleeping for 5 seconds for the job to be processed at a later time
    #   sleep(5)
    #   Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: second_payload }) }
    #
    #   # good
    #
    #   Timecop.travel(Time.now.utc + 5.seconds) do
    #     Sidekiq::Testing.inline! { Asset::CloudDiscovery::AssetsDataProcessor.perform_async({ msg: second_payload }) }
    #   end

    class AvoidSleepInSpecs < RuboCop::Cop::Base
      MSG = 'Avoid using sleep in test cases'
      def_node_matcher :sleep_call?, '(send nil? :sleep ...)'

      def on_send(node)
        return unless sleep_call?(node)
        add_offense(node, message: MSG)
      end
    end
  end
end
