# frozen_string_literal: true

module Approval
  module Record
    class List < ApplicationService
      def initialize(response: [])
        @approvals = response
        @associations = Approval::Record::Associations.new(response: @approvals)
      end

      def call
        approvals_list = []
        @approvals.each do |approval|
          approvals_list << Approval::Record::Base.call(associations: @associations, response: approval)
        end
        approvals_list
      end
    end
  end
end
