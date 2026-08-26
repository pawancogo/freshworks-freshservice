# frozen_string_literal: true

module Freddy
  module Acl
    class Hybrid
      def initialize(params:)
        @params = params
      end

      def call
        Freddy::Acl::SolutionArticle.new(params: @params).call
                                    .merge(Freddy::Acl::ServiceItem.new(params: @params).call)
      end
    end
  end
end
