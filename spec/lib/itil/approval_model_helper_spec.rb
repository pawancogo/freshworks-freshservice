# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::ApprovalModelHelper do
  include Itil::ApprovalsMicroserviceHelper

  let(:dummy_class) do
    Class.new do
      include ::Itil::ApprovalModelHelper

      attr_reader :id

      def initialize(id)
        @id = id
      end
    end
  end

  describe '#get_final_approval' do
    before_all do
      Account.find(1).make_current
    end

    it 'via_service success' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(::Approval::ApprovalActionService)
        .to receive(:call)
              .and_return(double(response: { approval: scoped_approvals_microservice_base_response(options: {}), placeholders: {} }, success?: true))
      expect(dummy_class.new(1).get_final_approval).to be_a(::Approval::Record::Base)
    end

    it 'via_service failure' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(::Approval::ApprovalActionService)
        .to receive(:call)
              .and_return(double(response: { approval: scoped_approvals_microservice_base_response(options: {}), placeholders: {} }, success?: false))
      expect(dummy_class.new(1).get_final_approval).to be_nil
    end

    it 'not via_service' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
      expect_any_instance_of(::Approval::ApprovalActionService).not_to receive(:call)
    end
  end
end
