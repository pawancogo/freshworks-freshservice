# frozen_string_literal: true

module Itil
  module ApprovalsMicroserviceHelper
    RPC_BASE_PATH = '/fs_approvals_platform.approvals.v1'
    SCHEMA_PATH = {
      public_list_approvals: 'spec/lib/itil/approvals/schemas/public_list_approvals.json',
      public_show_approval: 'spec/lib/itil/approvals/schemas/public_show_approval.json',
      private_list_approvals: 'spec/lib/itil/approvals/schemas/private_list_approvals.json',
      private_create_approval: 'spec/lib/itil/approvals/schemas/private_create_approval.json',
      private_cancel_approval: 'spec/lib/itil/approvals/schemas/private_cancel_approval.json',
      private_update_approval: 'spec/lib/itil/approvals/schemas/private_update_approval.json',
      private_support_v2_ticket_approvals: 'spec/lib/itil/approvals/schemas/private_support_v2_ticket_approvals.json',
      private_support_v2_approval_module_mapping_approvals: 'spec/lib/itil/approvals/schemas/private_support_v2_approval_module_mapping_approvals.json',
      private_get_approver_details: 'spec/lib/itil/approvals/schemas/private_get_approver_details.json',
      private_show_approval: 'spec/lib/itil/approvals/schemas/private_show_approval.json',
      private_approval_v2: 'spec/lib/itil/approvals/schemas/private_update_approval_chain.json',
    }

    def client_type
    end

    def service_name
    end

    def rpc_name
    end

    def client_input_class
      client_type::SERVICE.rpc_descs[rpc_name].input
    end

    def client_output_class
      client_type::SERVICE.rpc_descs[rpc_name].output
    end

    def rpc_endpoint
      "#{RPC_BASE_PATH}.#{service_name}/#{rpc_name}"
    end

    def public_list_approvals_microservice_response(response: {}, user: nil)
      {
        "approvals":
        [
          response.presence || public_approval_microservice_base_response(user: user)
        ]
      }
    end

    def public_show_approval_microservice_response(response: {}, user: nil)
      {
        "approval": response.presence || public_approval_microservice_base_response(user: user)
      }
    end

    def public_filter_approval_microservice_response(user:)
      approval_hsh = public_approval_microservice_base_response(user: user).except('email_content')
      approval_hsh.merge!({
        'parent': 'ticket',
        'parent_id': 1
      })
      {
        'approvals': approval_hsh,
        'total': 1
      }
    end

    def public_approval_microservice_base_response(user:)
      {
        "id": 1,
        "member_id": user.id,
        "user_id": user.id,
        "approval_type": 1,
        "delegatee_id": nil,
        "created_at": Time.now.utc.iso8601,
        "updated_at": Time.now.utc.iso8601,
        "level_id": 1,
        "approval_status": {
          'id' => 0,
          'name' => 'requested'
        },
        "approval_group": {
          'id' => 1,
          'name' => 'Approval group',
          'rule' => 1
        },
        "email_content": 'Test email content',
        "latest_remark": 'This is a latest remark'
      }
    end

    def private_approval_microservice_base_response(user:)
      {
        "id": 1,
        "member_id": user.id,
        "user_id": user.id,
        "delegatee_id": nil,
        "created_at": Time.now.utc.iso8601,
        "updated_at": Time.now.utc.iso8601,
        "level_id": 1,
        "approval_level_status": nil,
        "remark": [],
        "response_details": {
          "response_time": nil,
          "first_responder_id": nil,
        },
        "status": {
          "id": 1,
          "name": 'approved'
        },
        "type": {
          "id": 1,
          "name": 'everyone'
        },
        "last_reminded_at": nil
      }
    end

    def private_support_v2_approval_microservice_base_response(user:, approvable_type:, approvable_id:)
      {
        "id": 1,
        "user_id": user.id,
        "member_id": user.id,
        "delegatee_id": nil,
        "approval_status": 1,
        "approvable_id": approvable_id,
        "approvable_type": approvable_type,
        "remark": nil,
        "last_reminded_at": nil,
        "created_at": Time.now.utc.iso8601,
        "updated_at": Time.now.utc.iso8601,
        "triggered_at": Time.now.utc.iso8601,
        "approval_type": 1,
        "approval_token": 'dummy',
        "level_id": 1
      }
    end

    def private_list_approvals_microservice_response(response: {}, user: nil)
      {
        "approvals":
        [
          response.presence || private_approval_microservice_base_response(user: user)
        ],
        "meta": {
          "triggerable_level": 1,
          "approval_type": 1
        }
      }
    end

    def private_create_approval_microservice_response(response: {}, user: nil)
      {
        "approvals":
        [
          response.presence || private_approval_microservice_base_response(user: user)
        ],
        "meta": {
          "triggerable_level": 1,
          "approval_status": 1
        }
      }
    end

    def private_cancel_approval_microservice_response(response: {}, user: nil)
      {
        "approval": response.presence || private_approval_microservice_base_response(user: user),
        "meta": {
          "approval_status": 1
        }
      }
    end

    def private_update_approval_microservice_response(response: {}, user: nil)
      {
        "approvals":
        [
          response.presence || private_approval_microservice_base_response(user: user)
        ],
        "meta": {
          "approval_status": 1,
          "approvable_info": {
            "id": 1,
            "type": 'Helpdesk::Ticket'
          }
        }
      }
    end

    def scoped_approvals_microservice_base_response(options: {})
      {
        "id": Faker::Number.number(digits: 4).to_i,
        "level_id": 1,
        "approvable_id": options[:approvable_id] || Faker::Number.number(digits: 4).to_i,
        "approvable_type": options[:approvable_type] || 'Helpdesk::Ticket',
        "remark": options[:remark] || [],
        "approval_type": options[:approval_type] || 1,
        "approval_status": options[:approval_status] || 0,
        "approval_token": 'test_token',
        "product_id": options[:product_id],
        "approval_set_id": Faker::Number.number(digits: 4).to_i,
        "approval_level_status": options[:approval_status] || 0,
        "approval_set": { "id": Faker::Number.number(digits: 4).to_i, "name": Faker::Name.name },
      }.merge(scoped_approvals_date_attributes)
      .merge(scoped_approvals_user_attributes(options: options))
    end

    def support_detail_approvals_base_response(options: {})
      {
        "id": Faker::Number.number(digits: 4).to_i,
        "member_id": options[:member_id] || Faker::Number.number(digits: 4).to_i,
        "approvable_id": options[:approvable_id] || Faker::Number.number(digits: 4).to_i,
        "remark": options[:remark] || [],
        "approval_type": options[:approval_type] || 1,
        "approval_status": options[:approval_status] || 0,
        "approval_set_id": Faker::Number.number(digits: 4).to_i,
        "created_at": Time.now.utc.iso8601,
        "updated_at": Time.now.utc.iso8601
      }
    end

    def support_detail_approvals_list_response(list_response: [])
      {
        "approvals": list_response,
        "meta": {
          "chain_details": {
            "id": Faker::Number.number(digits: 4).to_i,
            "status": 1,
            "response_details": {
              "response_time": Time.now.utc.iso8601,
              "first_responder_id": Faker::Number.number(digits: 4).to_i
            },
            "approval_groups": [
              {
                "id": Faker::Number.number(digits: 4).to_i,
                "status": 1,
                "name": Faker::Name.name,
               "response_details": {
                  "response_time": Time.now.utc.iso8601,
                  "first_responder_id": Faker::Number.number(digits: 4).to_i
                }
              }
            ]
          }
        }
      }
    end

    def scoped_approval_group_attributes(options: {})
      {
        'id': Faker::Number.number(digits: 4).to_i,
        'status': options[:status] || 1,
        'name': options[:group_name] || Faker::Name.name
      }
    end

    def scoped_approval_chain_attributes(options: {})
      {
        'id': Faker::Number.number(digits: 4).to_i,
        'status': options[:status] || 1,
        'config_type': options[:chain_type] || 1
      }
    end

    def scoped_approvals_user_attributes(options: {})
      {
        "user_id": options[:user_id] || Faker::Number.number(digits: 4).to_i,
        "delegatee_id": options[:delegatee_id] || nil,
        "member_id": options[:member_id] || Faker::Number.number(digits: 4).to_i
      }
    end

    def scoped_approvals_date_attributes
      {
        "created_at": Time.now.utc.iso8601,
        "updated_at": Time.now.utc.iso8601,
        "last_reminded_at": Time.now.utc.iso8601,
        "triggered_at": Time.now.utc.iso8601
      }
    end

    def scoped_approvals_microservice_list_response(list_response: [])
      {
        "approvals": list_response,
        "meta": {
          "current_page": 1,
          "per_page": 10,
          "total_pages":  1,
          "total_entries": list_response.size,
          "from":  1,
          "to": list_response.size
        }
      }
    end

    def scoped_approvals_create_workflow(list_response: [])
      {
        "approvals": list_response
      }
    end

    def scoped_single_approval_response(response: {})
      {
        "approval": response
      }
    end

    def approval_private_send_reminder_response(response: {})
      {
        "approval": response
      }
    end

    def multi_status_response(response: false)
      {
        "success": response
      }
    end

    def approval_completed_validation_message
      {
        "description": 'Validation failed',
        "errors": [
          {
            "field": 'approval_status',
            "message": 'approval_already_completed',
            "code": 'invalid_value'
          }
        ]
      }
    end

    def validate_json_schema(schema_type, data)
      schema_path = "#{Dir.pwd}/#{SCHEMA_PATH[schema_type]}"
      JSON::Validator.validate!(schema_path, data, strict: false)
    end
  end
end
