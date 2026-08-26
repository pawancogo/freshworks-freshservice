# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Helpdesk::TicketNotifierHelper, type: :helper do
  include TicketHelper
  include Itil::ApprovalHelper
  include SurveysTestHelper
  include UsersHelper
  include Itil::ProblemHelper
  JWT_START = '[[TID]]:'
  JWT_START_ENCODED = URI.encode_www_form_component JWT_START
  JWT_END = ':[[TID]]'
  JWT_END_ENCODED = URI.encode_www_form_component JWT_END
  setup :activate_authlogic

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @ticket = create_ticket
    @notifier = Itil::Notifier.new
  end

  before(:each) do
    login_admin
    @user = @current_user = User.current
  end

  it 'should return https url for survey link' do
    id_token = Faker::Lorem.characters(number: 30)
    url = @notifier.survey_url(@ticket, Survey::HAPPY, id_token)
    expect(url).to match('https')
  end

  it 'should return https url for v4 survey link' do
    id_token = Faker::Lorem.characters(number: 30)
    url = @notifier.survey_v4_url(@ticket, id_token)
    expect(url).to match('https')
  end

  it 'should return https url for survey question link' do
    id_token = Faker::Lorem.characters(number: 30)
    question = create_v4_survey.survey_questions.first
    choice = question.survey_question_choices.first
    url = @notifier.survey_v4_question_url(@ticket, id_token, question.id, choice.id)
    expect(url).to match('https')
  end

  context 'should get approval links from approval' do
    before_all do
      @subject = 'some subject'
      @from = 'helper@tester.com'
      @lang = 'en'
    end

    it 'should get approval links from approval for approve action' do
      @approval = create_service_request_approval
      action = :approve
      content = @notifier.get_auto_fill_link(@subject, @from, @lang, @approval, action)
      content = remove_jwt_from content
      expect(content).to eq("<a href='mailto:helper@tester.com?subject=some%20subject&body=%0D%0A%0D%0A***---Add%20an%20optional%20remark%20above%20this%20line.%20Click%20send%20to%20approve---***%0D%0A%0D%0A***---Do%20not%20edit%20any%20prefilled%20mail%20content---***%0D%0A%0D%0A%5B%5BTID%5D%5D%3A3A%5B%5BTID%5D%5D', style='background:#12344d;color:#ffffff;margin-right: 8px;border-radius:4px;padding: 6px 12px;display:inline-block;min-width:85px;text-align:center;font-size: 14px;font-weight: 600;text-decoration:none;'>Approve</a>")
    end

    it 'should get approval links from approval for reject action' do
      @approval = create_service_request_approval
      action = :reject
      content = @notifier.get_auto_fill_link(@subject, @from, @lang, @approval, action).to_s
      content = remove_jwt_from content
      expect(content).to eq("<a href='mailto:helper@tester.com?subject=some%20subject&body=%0D%0A%0D%0A***---Approver%20remarks%20are%20mandatory%20for%20rejections.%20Add%20remarks%20above%20this%20line%20and%20click%20send%20to%20reject---***%0D%0A%0D%0A***---Do%20not%20edit%20any%20prefilled%20mail%20content---***%0D%0A%0D%0A%5B%5BTID%5D%5D%3A3A%5B%5BTID%5D%5D', style='background:#f5f7f9;color:#12344d;border:1px solid #cfd7df;border-radius:4px;padding:6px 12px;display:inline-block;min-width:70px;text-align:center;font-weight:600;text-decoration:none;'>Reject</a>")
    end
  end

  describe '#hidden_approval_content' do
    let(:notifier_class) do
      Class.new do
        include Helpdesk::TicketNotifierHelper
        include Helpdesk::NotifierFormattingMethods
      end
    end

    context 'when lang is not nil' do
      it 'should translate the action words according to lang' do
        approval = create_service_request_approval
        hidden_content = notifier_class.new.hidden_approval_content(approval, 'test-subject', 'helper@tester.com', nil, 'es')
        expect(hidden_content).to include('Aprobar')
      end
    end

    context 'when lang is nil' do
      it 'should translate the action words according to member language' do
        member = add_new_user(@account, language: 'nl')
        approval = create_service_request_approval(member_id: member.id)
        hidden_content = notifier_class.new.hidden_approval_content(approval, 'test-subject', 'helper@tester.com')
        expect(hidden_content).to include('Goedkeuren')
      end
    end

    context 'email notification' do
      it 'includes ticket id in hidden ticket content' do
        ticket = create_ticket
        hidden_content = notifier_class.new.hidden_ticket_identifier(ticket)
        expect(hidden_content).to include(ticket.human_display_id)
      end

      it 'includes new ticket IDs along with ws identifier in hidden content when esm_ws_email_collab_v1? is enabled' do
        allow(Account).to receive(:current).and_return(Account.current)
        allow(Account.current).to receive(:esm_ws_email_collab_v1?).and_return(true)
        parent_message_id = 'test-message-id'
        ticket = create_ticket
        ticket.header_info = { message_ids: [parent_message_id] }
        hidden_content = notifier_class.new.hidden_ticket_identifier(ticket)
        expect(hidden_content).to include(ticket.human_display_id, ticket.human_display_id)
        expect(hidden_content).to match(/<span[^>]+title="fd_tkt_identifier"/)
        expect(hidden_content).to match(/<span[^>]+title="fd_tkt_ws_identifier"/)
      end

      it 'does not include workspace level span identifiers in hidden content for msp accounts', account_mode: :msp do
        allow(Account).to receive(:current).and_return(Account.current)
        allow(Account.current).to receive(:esm_ws_email_collab_v1?).and_return(true)
        parent_message_id = 'test-message-id'
        ticket = create_ticket
        ticket.header_info = { message_ids: [parent_message_id] }
        hidden_content = notifier_class.new.hidden_ticket_identifier(ticket)
        expect(hidden_content).to include(ticket.human_display_id)
        expect(hidden_content).to match(/<span[^>]+title="fd_tkt_identifier"/)
        expect(hidden_content).not_to match(/<span[^>]+title="fd_tkt_ws_identifier"/)
      end

      it 'does not does not include workspace level span identifiers in hidden content for non ticket modules (PCR)' do
        allow(Account).to receive(:current).and_return(Account.current)
        allow(Account.current).to receive(:esm_ws_email_collab_v1?).and_return(true)
        mod = create_problem
        hidden_content = notifier_class.new.hidden_ticket_identifier(mod)
        expect(hidden_content).to include(mod.human_display_id)
        expect(hidden_content).to match(/<span[^>]+title="fd_tkt_identifier"/)
        expect(hidden_content).not_to match(/<span[^>]+title="fd_tkt_ws_identifier"/)
      end
    end
  end

  def remove_jwt_from(content)
    content = content.to_s
    content[(content.index(JWT_START_ENCODED) + JWT_START_ENCODED.size)..(content.index(JWT_END_ENCODED))] = ''
    content
  end
end
