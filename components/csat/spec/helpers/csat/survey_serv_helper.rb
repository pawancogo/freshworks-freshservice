# frozen_string_literal: true
module Csat
  module SurveyServHelper
    def decode_jwt_token(token)
      JWT.decode(token, SURVEY_SERV_CONFIG[:client_secret], 'HS512')
    end

    def jwt_token(payload: payload_with_user_privileges)
      JWT.encode(payload, SURVEY_SERV_CONFIG[:client_secret], 'HS512')
    end

    def payload_with_contact_privileges(survey_id: Faker::Number.number(digits: 5).to_i, payload_data: {})
      {
        organisation_id: current_account.organisation&.id,
        PAYLOAD: payload_data.merge(
          product_tenant_id: current_account.id,
          survey_id: survey_id
        ).to_json
      }
    end

    def surveys_list
      {
        'surveys': [
          {
            'id': '4882c814-f397-4de9-b7ee-c13d27d694ef',
            'display_id': '_202-402796',
            'name': 'Survey1',
            'desc': '',
            'type': 'NONE',
            'state': 'ACTIVE',
            'is_active': true,
            'name': nil,
            'workspace_id': 2
          }
        ],
        '_links': {
          'next': nil,
          'prev': {
            'href': 'http://surveyserv-internal-staging.freshworksapi.com:443/api/v1/surveys?page_size=30&tenant_id=_200-242739&is_active=true&is_template=false&workspace_id=2&state=ACTIVE&state=DRAFT&state=PAUSE&prev_token=Lbr2zerj3WHNDsZ5d7bGKI5XQtKfuUzdhJDOqZxWGFh'
          },
          'count': {
            'href': 'http://surveyserv-internal-staging.freshworksapi.com:443/api/v1/surveys/count?tenant_id=_200-242739&is_active=true&is_template=false&workspace_id=2&state=ACTIVE&state=DRAFT&state=PAUSE'
          },
          'self': nil
        },
        'metadata': nil
      }
    end

    def account_id
      Account.current.id
    end

    def survey
      {
        "id": '67767e7b-0082-464f-a508-d17dd1871aec',
        "display_id": '_202-452261',
        "name": 'Survey2',
        "desc": '',
        "state": 'ACTIVE',
      }
    end

    def setup_restricted_user(privileges_to_remove)
      custom_role = create_role(name: 'custom role', privilege_list: %w[view_triggers create_triggers edit_triggers delete_triggers] - Array(privileges_to_remove))
      restricted_user = add_agent(@account, role: custom_role.id)
      log_in(restricted_user)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
    end
  end
end
