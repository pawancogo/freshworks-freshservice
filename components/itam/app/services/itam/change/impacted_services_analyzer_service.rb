# frozen_string_literal: true
module Itam
  module Change
    class ImpactedServicesAnalyzerService < ApplicationService
      def initialize(args:)
        @args = args
      end

      def call
        SidekiqWorker.enqueue(Itam::Change::ImpactedServicesAnalyzer, @args)
      end
    end
  end
end
