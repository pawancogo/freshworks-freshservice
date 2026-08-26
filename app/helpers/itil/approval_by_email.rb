# frozen_string_literal: true
module Itil
  module ApprovalByEmail
    def payload_via_jwt(parsed_html)
      body_text = parsed_html.css('body').text
      return if body_text.blank?
      start_index = body_text.index(Helpdesk::TicketNotifierHelper::JWT_EMAIL_START_DELIMITER)
      return if start_index.nil?
      end_index = body_text.index(Helpdesk::TicketNotifierHelper::JWT_EMAIL_END_DELIMITER, start_index + 1)
      return if end_index.nil?
      jwt_token = body_text[(start_index + Helpdesk::TicketNotifierHelper::JWT_EMAIL_START_DELIMITER.size)..(end_index - 1)]
      Itil::Approval.decode_jwt_token(jwt_token)
    end

    def get_approval_identifiers_via_jwt(parsed_html)
      payload = payload_via_jwt(parsed_html)
      Rails.logger.info("invalid token for email approval for Account #{Account.current.id}") and return false if payload.blank?
      approval_id, status_key, account_id = payload[0]
      Rails.logger.info("account id mismatch for email approval for Account #{Account.current.id}") and return false unless Account.current.id.eql?(account_id)

      approval_keyword = Itil::Approval::APPROVAL_NAMES_BY_KEY[status_key].to_s.capitalize
      approval = Account.current.approvals_writes_to_service? ?
                   fetch_approval_from_service(approval_id) :
                   Account.current.approvals.where(approvable_type: Itil::Approval::ITIL_APPROVABLES).by_service_id_or_id(id: approval_id).first
      approval_identifier_via_jwt_algo = true
      [approval_keyword, approval, approval_identifier_via_jwt_algo]
    end

    def approval_remark_from_jwt_algo
      body_text = params[:text]
      start_index_delimiter = body_text.index(Helpdesk::TicketNotifierHelper::REMARK_DELIMITER) || -1
      (start_index_delimiter > 0) ? body_text[0..(start_index_delimiter - 1)] : nil
    end

    def fetch_approval_from_service(approval_id)
      req_body = {
        scopes: [
          {
            name: 'conditions_by_and_operator',
            arguments: {
              conditions: [
                { attribute_name: 'approvable_type', value: Itil::Approval::ITIL_APPROVABLES, symbol: 'in' }
              ]
            }
          },
          {
            name: 'by_product_id_or_id',
            arguments: {
              'id' => approval_id
            }
          }
        ]
      }
      approvals_resp = ::Approval::ApprovalActionService.call(parent_obj: nil, params: req_body, options: {client_type: :private}, action: :filter_single_approval)
      ::Approval::Record::Base.call(response: approvals_resp.response[:approval]) if approvals_resp.success?
    end

    def update_approval_via_service(approval, status, remark, user)
      user.make_current if user.present?
      current_user_nil = User.current.nil?
      approval.member.make_current if current_user_nil
      approvals_resp = ::Approval::ApprovalActionService.call(params: {
                                                                id: approval.id,
                                                                approval_status: status,
                                                                remark: remark
                                                              },
                                                              options: { client_type: :private, view: :private_index },
                                                              action: :update_approval)
      User.reset_current if current_user_nil
      approvals_resp.success? || raise(StandardError.new("Error occurred when updating approval in microservice - #{approvals_resp.response.inspect}"))
    end
  end
end
