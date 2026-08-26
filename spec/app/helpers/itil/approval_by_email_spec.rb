# frozen_string_literal: true

require 'spec_helper'

RSpec.describe 'Incoming Email service test' do
  include ::Itil::ApprovalsMicroserviceHelper
  include ::Ticket::TicketsTestHelper

  describe '#get_approval_identifiers_via_jwt' do
    before_all do
      Account.find(1).make_current
    end

    it '#case1 service call success' do
      test_instance = Object.new.extend(Itil::ApprovalByEmail)
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(::Approval::ApprovalActionService)
        .to receive(:call)
              .and_return(double(response: { approval: scoped_approvals_microservice_base_response(options: {}), placeholders: {} }, success?: true))
      allow(test_instance).to receive(:payload_via_jwt).and_return([[1, 0, Account.current.id]])

      expect(test_instance.get_approval_identifiers_via_jwt('')).to be_a(Array)
    end

    it '#case1 service call failure' do
      test_instance = Object.new.extend(Itil::ApprovalByEmail)
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(::Approval::ApprovalActionService)
        .to receive(:call)
              .and_return(double(response: { approval: scoped_approvals_microservice_base_response(options: {}), placeholders: {} }, success?: false))
      allow(test_instance).to receive(:payload_via_jwt).and_return([[1, 0, Account.current.id]])

      expect(test_instance.get_approval_identifiers_via_jwt('')).to be_a(Array)
    end

    it '#case2: # approval approved # remark present', testID: %w(61640748 61682757) do
      test_instance = Object.new.extend(Helpdesk::Email::EmailProcessingMethods)
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(::Approval::ApprovalActionService)
        .to receive(:call)
              .and_return(double(response: {}, success?: true))
      allow(test_instance).to receive(:payload_via_jwt).and_return([[1, 0, Account.current.id]])
      allow(test_instance).to receive(:approval_status).and_return(1)
      allow(test_instance).to receive(:approval_remark).and_return([1, Time.zone.now, 1])
      test_instance.instance_variable_set('@approval', create_approval(1, 1, 1, 1))
      expect(test_instance.send(:set_approval_status_and_remark, User.first, '')).to be_truthy
    end

    it '#case3: # approval rejected # remark blank', testID: %w(61640749 61682758) do
      test_instance = Object.new.extend(Helpdesk::Email::EmailProcessingMethods)
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow(test_instance).to receive(:payload_via_jwt).and_return([[1, 0, Account.current.id]])
      allow(test_instance).to receive(:approval_status).and_return(2)
      allow(test_instance).to receive(:send_approval_status).and_return(true)
      allow(test_instance).to receive(:approval_remark).and_return([])
      test_instance.instance_variable_set('@approval', create_approval(1, 1, 1, 1))
      expect_any_instance_of(::Approval::ApprovalActionService).not_to receive(:call)
      expect(test_instance.send(:set_approval_status_and_remark, User.first, '')).to be_truthy
    end

    it '#case4: # approval approved # user blank' do
      test_instance = Object.new.extend(Helpdesk::Email::EmailProcessingMethods)
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(::Approval::ApprovalActionService)
        .to receive(:call)
              .and_return(double(response: {}, success?: true))
      allow(test_instance).to receive(:payload_via_jwt).and_return([[1, 0, Account.current.id]])
      allow(test_instance).to receive(:approval_status).and_return(1)
      allow(test_instance).to receive(:approval_remark).and_return([1, Time.zone.now, 1])
      test_instance.instance_variable_set('@approval', create_approval(1, 1, 1, 1))
      expect(test_instance.send(:set_approval_status_and_remark, nil, '')).to be_truthy
    end

    it '#case5: # service failure' do
      test_instance = Object.new.extend(Helpdesk::Email::EmailProcessingMethods)
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(::Approval::ApprovalActionService)
        .to receive(:call)
              .and_return(double(response: {}, success?: false))
      allow(test_instance).to receive(:payload_via_jwt).and_return([[1, 0, Account.current.id]])
      allow(test_instance).to receive(:approval_status).and_return(1)
      allow(test_instance).to receive(:approval_remark).and_return([1, Time.zone.now, 1])
      test_instance.instance_variable_set('@approval', create_approval(1, 1, 1, 1))
      expect(test_instance.send(:set_approval_status_and_remark, User.first, '')).to be_truthy
    end

    it '#case6 service update call when user nil' do
      allow(User).to receive(:current).and_return(nil)
      test_instance = Object.new.extend(Itil::ApprovalByEmail)
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(::Approval::ApprovalActionService)
        .to receive(:call)
              .and_return(double(response: { approval: scoped_approvals_microservice_base_response(options: {}), placeholders: {} }, success?: true))
      test_instance.update_approval_via_service(create_approval(1, 1, 0, 1), 1, '', nil)
    end

  end
end
