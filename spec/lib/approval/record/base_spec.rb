# frozen_string_literal: true
require 'spec_helper'

describe Approval::Record::Base do
  include TicketHelper
  include Itil::ChangeHelper
  include Itil::ApprovalsMicroserviceHelper
  setup :activate_authlogic
  before_all do
    @account.make_current
  end
  let(:test_ticket) { create_ticket({ status: 2 }) }
  let(:test_change) { create_change }
  let(:user) { add_new_user(@account) }

  it 'Should return all attributes of the base record' do
    base_response = scoped_approvals_microservice_base_response
    base_record = described_class.call(response: base_response)
    described_class::APPROVAL_ATTRIBUTES.each do |attrib|
      expect(base_record.send(attrib)).to eq(base_response[attrib])
    end
  end

  it 'Should return the ticket information of the base record' do
    base_response = scoped_approvals_microservice_base_response(options:
                                                                { approvable_id: test_ticket.id, approvable_type: test_ticket.class.name })
    base_record = described_class.call(response: base_response)
    base_record.approvable
    base_record.helpdesk_tickets
    expect(base_record.helpdesk_tickets).to eq(test_ticket)
    expect(base_record.approvable).to eq(test_ticket)
    expect(base_record.itil_changes).to be_nil
  end

  it 'Should return the member/user/delegatee information of the base_record' do
    base_response = scoped_approvals_microservice_base_response(options: { user_id: user.id, member_id: user.id, delegatee_id: user.id })
    base_response.merge!(email_from: 1, reminder: true)
    base_record = described_class.call(response: base_response)
    expect(base_record.user).to eq(user)
    expect(base_record.member).to eq(user)
    expect(base_record.delegatee).to eq(user)
    expect(base_record.reminder).to eq(true)
    expect(base_record.from).to be_a(EmailConfig)
  end

  it 'Should return the change information of the base record' do
    base_response = scoped_approvals_microservice_base_response(options:
                                                                { approvable_id: test_change.id, approvable_type: test_change.class.name })
    base_record = described_class.call(response: base_response)
    base_record.approvable
    base_record.itil_changes
    expect(base_record.itil_changes).to eq(test_change)
    expect(base_record.approvable).to eq(test_change)
    expect(base_record.helpdesk_tickets).to be_nil
  end

  it 'Should return the approval_status_hash information of the base record' do
    base_response = scoped_approvals_microservice_base_response
    base_record = described_class.call(response: base_response)
    expect(base_record.approval_status_hash).to eq({ id: base_response[:approval_status], name: Approval::Record::Base::APPROVAL_STATUS_KEY_BY_ID[base_response[:approval_status]] })
  end

  it 'Check whether approval can be approved by the member user' do
    base_response = scoped_approvals_microservice_base_response(options: { user_id: user.id, delegatee_id: user.id })
    base_record = described_class.call(response: base_response)
    expect(base_record.can_be_approved_by?(user)).to eq(true)
  end

  it 'Check whether approval cannot be approved by the member user' do
    base_response = scoped_approvals_microservice_base_response
    base_record = described_class.call(response: base_response)
    expect(base_record.can_be_approved_by?(user)).to eq(false)
  end

  it 'Check the approval inspect behaviour' do
    base_response = scoped_approvals_microservice_base_response
    base_record = described_class.call(response: base_response)
    base_record.inspect
  end

  it 'Check whether the approval executed_at value of the base_record is present' do
    remark = ['Approved', 123, Time.zone.now.to_i]
    base_response = scoped_approvals_microservice_base_response(options: { remark: [remark] })
    base_record = described_class.call(response: base_response)
    expect(base_record.executed_at).to eq(Time.zone.at(remark[2]))
  end

  it 'Check whether the approval executed_at value of the base_record is not present' do
    base_response = scoped_approvals_microservice_base_response
    base_record = described_class.call(response: base_response)
    expect(base_record.executed_at).to be_nil
  end

  it 'Should provide the public url of the approval' do
    base_response = scoped_approvals_microservice_base_response(options:
                                                                { approvable_id: test_ticket.id, approvable_type: test_ticket.class.name })
    base_record = described_class.call(response: base_response)
    expect(base_record.public_url).to be_present
  end

  it 'Should provide the auth url of the approval' do
    base_response = scoped_approvals_microservice_base_response(options:
                                                                { approvable_id: test_ticket.id, approvable_type: test_ticket.class.name })
    base_record = described_class.call(response: base_response)
    expect(base_record.auth_url).to be_present
  end

  context 'when approvable is nil' do
    it 'returns nil for public_url and auth_url' do
      base_response = scoped_approvals_microservice_base_response(options:
                                                                  { approvable_id: test_ticket.id, approvable_type: test_ticket.class.name })
      base_record = described_class.call(response: base_response)
      allow(base_record).to receive(:approvable).and_return(nil)

      expect(base_record.public_url).to be_nil
      expect(base_record.auth_url).to be_nil
    end
  end

  it 'Should provide the as_json response of the approval' do
    base_response = scoped_approvals_microservice_base_response
    base_record = described_class.call(response: base_response)
    expect(base_record.as_json).to have_key('approval')
  end

  it 'Should return date attributes as empty for the base record' do
    base_response = scoped_approvals_microservice_base_response.merge(described_class::DATE_ATTRIBUTES.index_with(nil))
    base_record = described_class.call(response: base_response)
    described_class::APPROVAL_ATTRIBUTES.each do |attrib|
      expect(base_record.send(attrib)).to eq(base_response[attrib])
    end
  end

  it 'Should return the last_remark of the base_record' do
    remark = ['Approved', 123, Time.zone.now.to_i]
    base_response = scoped_approvals_microservice_base_response(options: { remark: [remark] })
    base_record = described_class.call(response: base_response)
    expect(base_record.last_remark).to eq(remark)
  end

  it 'Should return empty response for last_remark of the base_record' do
    base_response = scoped_approvals_microservice_base_response.merge(remark: nil)
    base_record = described_class.call(response: base_response)
    expect(base_record.last_remark).to be_nil
  end

  it 'Should return the to_mob_json_update response of the base_record' do
    remark = ['Approved', 123, Time.zone.now.to_i]
    base_response = scoped_approvals_microservice_base_response(options: { remark: [remark] })
    base_record = described_class.call(response: base_response)
    result = base_record.to_mob_json_update
    expect(result).to have_key('approval')
    expect(result['approval'].keys).to match_array(%w(id approval_status updated_at last_remark))
  end

  it 'Should return the to_mob_json_update response of the base_record with specific keys' do
    remark = ['Approved', 123, Time.zone.now.to_i]
    base_response = scoped_approvals_microservice_base_response(options: { remark: [remark] })
    base_record = described_class.call(response: base_response)
    result = base_record.to_mob_json_update(only: %w(id))
    expect(result).to have_key('approval')
    expect(result['approval'].keys).to match_array(%w(id last_remark))
  end

  it 'Should return the to_mob_json_public response of the base_record with specific keys - ticket' do
    base_response = scoped_approvals_microservice_base_response(options:
                                                                { approvable_id: test_ticket.id, approvable_type: test_ticket.class.name })
    base_record = described_class.call(response: base_response)
    result = base_record.to_mob_json_public
    expect(result).to have_key('approval')
    valid_attributes = described_class::APPROVAL_ATTRIBUTES.map(&:to_s) | %w(approvable remark_delegatees)
    expect(result['approval'].keys).to match_array(valid_attributes)
  end

  it 'Should return the to_mob_json_public response of the base_record with specific keys - change' do
    base_response = scoped_approvals_microservice_base_response(options:
                                                                { approvable_id: test_change.id, approvable_type: test_change.class.name })
    base_record = described_class.call(response: base_response)
    result = base_record.to_mob_json_public
    expect(result).to have_key('approval')
    valid_attributes = described_class::APPROVAL_ATTRIBUTES.map(&:to_s) | %w(approvable remark_delegatees)
    expect(result['approval'].keys).to match_array(valid_attributes)
  end

  it 'Should return the to_mob_json_public response of the base_record with specific keys - purchase_order' do
    base_response = scoped_approvals_microservice_base_response(options:
                                                                { approvable_id: Faker::Number.number(digits: 4).to_i, approvable_type: 'Pom::PurchaseOrder' })
    base_record = described_class.call(response: base_response)
    result = base_record.to_mob_json_public
    expect(result).to have_key('approval')
    valid_attributes = described_class::APPROVAL_ATTRIBUTES.map(&:to_s) | %w(remark_delegatees)
    expect(result['approval'].keys).to match_array(valid_attributes)
  end

  it 'Should return the to_mob_json_public response of the base_record with specific keys and delegatee information- ticket' do
    remark = ['Approved', 123, Time.zone.now.to_i, { delegatee_id: user.id }]
    base_response = scoped_approvals_microservice_base_response(options:
                                                                { approvable_id: test_ticket.id, approvable_type: test_ticket.class.name, remark: [remark] })
    base_record = described_class.call(response: base_response)
    result = base_record.to_mob_json_public
    expect(result).to have_key('approval')
    valid_attributes = described_class::APPROVAL_ATTRIBUTES.map(&:to_s) | %w(approvable remark_delegatees)
    expect(result['approval'].keys).to match_array(valid_attributes)
  end

  it 'Should generate_jwt_token of the base record' do
    base_response = scoped_approvals_microservice_base_response(options:
                                                                { approvable_id: test_ticket.id, approvable_type: test_ticket.class.name, product_id: Faker::Number.number(digits: 4).to_i })
    base_record = described_class.call(response: base_response)
    expect(base_record.generate_jwt_token).to be_present
  end

  it 'Should respond to approval_peer_responded?, approval_requested?, approval_approved?, approval_rejected? methods' do
    base_response = scoped_approvals_microservice_base_response(options:
                                                                { approvable_id: test_ticket.id, approvable_type: test_ticket.class.name, approval_status: described_class::APPROVAL_STATUS_ID_BY_KEY[:requested] })
    base_record = described_class.call(response: base_response)
    expect(base_record.approval_requested?).to eq(true)
    expect(base_record.approval_peer_responded?).to eq(false)
    expect(base_record.approval_approved?).to eq(false)
    expect(base_record.approval_rejected?).to eq(false)
  end

  it 'Should return the to_mob_public_approval_json response of the base_record with specific keys - ticket' do
    base_response = scoped_approvals_microservice_base_response(options:
                                                                { approvable_id: test_ticket.id, approvable_type: test_ticket.class.name })
    base_record = described_class.call(response: base_response)
    result = base_record.to_mob_public_approval_json
    expect(result).to have_key('approval')
    valid_attributes = described_class::APPROVAL_ATTRIBUTES.map(&:to_s) | %w(approvable remark_delegatees)
    expect(result['approval'].keys).to match_array(valid_attributes)
  end

  it 'Should return the to_mob_public_approval_json response of the base_record with specific keys - change' do
    base_response = scoped_approvals_microservice_base_response(options:
                                                                { approvable_id: test_change.id, approvable_type: test_change.class.name })
    base_record = described_class.call(response: base_response)
    result = base_record.to_mob_public_approval_json
    expect(result).to have_key('approval')
    valid_attributes = described_class::APPROVAL_ATTRIBUTES.map(&:to_s) | %w(approvable remark_delegatees)
    expect(result['approval'].keys).to match_array(valid_attributes)
  end

  it 'Should return the to_mob_public_approval_json response of the base_record with specific keys - purchase_order' do
    base_response = scoped_approvals_microservice_base_response(options:
                                                                { approvable_id: Faker::Number.number(digits: 4).to_i, approvable_type: 'Pom::PurchaseOrder' })
    base_record = described_class.call(response: base_response)
    result = base_record.to_mob_public_approval_json
    expect(result).to have_key('approval')
    valid_attributes = described_class::APPROVAL_ATTRIBUTES.map(&:to_s) | %w(remark_delegatees)
    expect(result['approval'].keys).to match_array(valid_attributes)
  end

  it 'Should return the to_mob_public_approval_json response of the base_record with specific keys and delegatee information- ticket' do
    remark = ['Approved', 123, Time.zone.now.to_i, { delegatee_id: user.id }]
    base_response = scoped_approvals_microservice_base_response(options:
                                                                { approvable_id: test_ticket.id, approvable_type: test_ticket.class.name, remark: [remark] })
    base_record = described_class.call(response: base_response)
    result = base_record.to_mob_public_approval_json
    expect(result).to have_key('approval')
    valid_attributes = described_class::APPROVAL_ATTRIBUTES.map(&:to_s) | %w(approvable remark_delegatees)
    expect(result['approval'].keys).to match_array(valid_attributes)
  end

  it 'Should return an empty response for approval associations when approval is empty' do
    base_record = described_class.call(response: {})
    expect(base_record.helpdesk_tickets).to be_blank
    expect(base_record.approvable).to be_blank
    expect(base_record.itil_changes).to be_blank
    expect(base_record.member).to be_blank
    expect(base_record.user).to be_blank
    expect(base_record.public_approval_meta).to be_blank
    expect(base_record.from).to be_blank
  end

  it 'Should return the latest_remark of the base_record' do
    remark = ['Approved', 123, Time.zone.now.to_i]
    base_response = scoped_approvals_microservice_base_response(options: { remark: [remark] })
    base_record = described_class.call(response: base_response)
    expect(base_record.latest_remark).to eq(123)
  end

  it 'Should return empty response for latest_remark of the base_record' do
    base_response = scoped_approvals_microservice_base_response.merge(remark: nil)
    base_record = described_class.call(response: base_response)
    expect(base_record.latest_remark).to be_nil
  end

  it 'should return jwt token' do
    base_response = scoped_approvals_microservice_base_response.merge(remark: nil)
    base_record = described_class.call(response: base_response)
    expect(base_record.generate_jwt_token_with_action('requested')).not_to be_nil
  end

  it 'should return last approver as nil' do
    base_response = scoped_approvals_microservice_base_response.merge(last_approver: nil)
    base_record = described_class.call(response: base_response)
    expect(base_record.last_approver).to be_nil
  end

  it 'should return last approver when it is already defined' do
    base_response = scoped_approvals_microservice_base_response.merge(last_approver: nil)
    base_record = described_class.call(response: base_response)
    base_record.instance_variable_set('@last_approver', 'last_approver')
    expect(base_record.last_approver).to eq('last_approver')
  end

  it 'should return last approver when it is already defined' do
    base_response = scoped_approvals_microservice_base_response.merge(last_approver: nil)
    base_record = described_class.call(response: base_response)
    base_record.instance_variable_set('@last_approver', 'last_approver')
    expect(base_record.last_approver).to eq('last_approver')
  end

  it 'should return account' do
    base_response = scoped_approvals_microservice_base_response.merge(last_approver: nil)
    base_record = described_class.call(response: base_response)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(nil)
    result = base_record.workspace
    expect(result.id).to eq(@account.id)
    result = base_record.workspace
    expect(result.id).to eq(@account.id)
  end

  context 'find_from_email' do
    it 'find from email when current workspace exist' do
      workspace = Workspace.first
      base_response = scoped_approvals_microservice_base_response.merge(email_from: User.first.email)
      base_record = described_class.call(response: base_response)
      allow(Workspace).to receive(:current).and_return(workspace)
      expect(test_ticket).not_to receive(:application)
      base_record.find_from_email(user.email, test_ticket)
    end

    it 'find from email when not current workspace and act_on is not ::Cmdb::ApplicationUser' do
      base_response = scoped_approvals_microservice_base_response.merge(email_from: User.first.email)
      base_record = described_class.call(response: base_response)
      allow(Workspace).to receive(:current).and_return(nil)
      allow(test_ticket).to receive(:is_a?).and_return(false)
      expect(test_ticket).to receive(:workspace)
      base_record.find_from_email(user.email, test_ticket)
    end
  end

  describe '#delegatee' do
    let(:member) { add_new_user(@account) }
    let(:delegatee_user) { add_new_user(@account) }

    context 'when delegatee_id is present in response' do
      it 'returns the delegatee from delegatee_id' do
        base_response = scoped_approvals_microservice_base_response(
          options: { member_id: member.id, delegatee_id: delegatee_user.id }
        )
        base_record = described_class.call(response: base_response)
        expect(base_record.delegatee).to eq(delegatee_user)
        expect(base_record.delegatee.name).to eq(delegatee_user.name)
      end
    end

    context 'when delegatee_id is nil but delegatee is in remark' do
      it 'returns the delegatee from remark' do
        base_response = scoped_approvals_microservice_base_response(
          options: {
            member_id: member.id,
            delegatee_id: nil,
            remark: [[member.id, user.id, 'requested', { delegatee_id: delegatee_user.id }]]
          }
        )
        base_record = described_class.call(response: base_response)
        expect(base_record.delegatee).to eq(delegatee_user)
        expect(base_record.delegatee.name).to eq(delegatee_user.name)
      end

      it 'extracts delegatee_id from valid remark structure' do
        base_response = scoped_approvals_microservice_base_response(
          options: {
            member_id: member.id,
            remark: [[member.id, user.id, 'requested', { delegatee_id: delegatee_user.id }]]
          }
        )
        base_record = described_class.call(response: base_response)
        expect(base_record.delegatee).to eq(delegatee_user)
      end
    end

    context 'when delegatee is in both delegatee_id and remark' do
      it 'prefers delegatee_id over remark' do
        other_user = add_new_user(@account)
        base_response = scoped_approvals_microservice_base_response(
          options: {
            member_id: member.id,
            delegatee_id: delegatee_user.id,
            remark: [[member.id, user.id, 'requested', { delegatee_id: other_user.id }]]
          }
        )
        base_record = described_class.call(response: base_response)
        expect(base_record.delegatee).to eq(delegatee_user)
        expect(base_record.delegatee).not_to eq(other_user)
      end
    end

    context 'when no delegatee exists' do
      it 'returns nil' do
        base_response = scoped_approvals_microservice_base_response(
          options: { member_id: member.id, delegatee_id: nil }
        )
        base_record = described_class.call(response: base_response)
        expect(base_record.delegatee).to be_nil
      end
    end

    context 'when remark format is invalid' do
      it 'returns nil for non-array remark' do
        base_response = scoped_approvals_microservice_base_response(
          options: {
            member_id: member.id,
            delegatee_id: nil,
            remark: 'invalid'
          }
        )
        base_record = described_class.call(response: base_response)
        expect(base_record.delegatee).to be_nil
      end

      it 'returns nil for empty remark' do
        base_response = scoped_approvals_microservice_base_response(
          options: {
            member_id: member.id,
            delegatee_id: nil,
            remark: []
          }
        )
        base_record = described_class.call(response: base_response)
        expect(base_record.delegatee).to be_nil
      end

      it 'returns nil when delegatee_id is not in remark hash' do
        base_response = scoped_approvals_microservice_base_response(
          options: {
            member_id: member.id,
            delegatee_id: nil,
            remark: [[member.id, user.id, 'requested', { other_key: 'value' }]]
          }
        )
        base_record = described_class.call(response: base_response)
        expect(base_record.delegatee).to be_nil
      end

      it 'returns nil when remark.last is not an array' do
        base_response = scoped_approvals_microservice_base_response(
          options: {
            member_id: member.id,
            delegatee_id: nil,
            remark: ['not_an_array']
          }
        )
        base_record = described_class.call(response: base_response)
        expect(base_record.delegatee).to be_nil
      end
    end
  end
end
