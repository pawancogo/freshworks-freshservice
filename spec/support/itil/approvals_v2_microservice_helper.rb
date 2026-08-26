# frozen_string_literal: true

module Itil
  module ApprovalsV2MicroserviceHelper
    RPC_BASE_PATH = {
      'approval_sets' => '/fs_approvals_platform.approval_sets.v2',
      'approval_chains' => '/fs_approvals_platform.approval_chains.v2'
    }
    SCHEMA_PATH = {
      private_create_approval_groups: 'spec/lib/itil/approvals/schemas/private_create_approval_groups.json',
      private_update_approval_chain: 'spec/lib/itil/approvals/schemas/private_update_approval_chain.json',
      public_update_approval_chain: 'spec/lib/itil/approvals/schemas/public_update_approval_chain.json',
      private_list_approval_chains: 'spec/lib/itil/approvals/schemas/private_list_approval_chains.json',
      public_list_approval_groups: 'spec/lib/itil/approvals/schemas/public_list_approval_groups.json'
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

    def rpc_endpoint(rpc_type)
      "#{RPC_BASE_PATH[rpc_type]}.#{service_name}/#{rpc_name}"
    end

    def private_approval_v2_microservice_base_response(user:)
      {
        "id": 1,
        "member_id": user.id,
        "user_id": user.id,
        "delegatee_id": nil,
        "created_at": Time.now.utc.iso8601,
        "updated_at": Time.now.utc.iso8601,
        "remark": [],
        "status": {
          "id": 1,
          "name": 'approved'
        },
        "approvable_id": 1,
        "approvable_type": 'Helpdesk::Ticket',
        "type": {
          "id": 1,
          "name": 'everyone'
        },
        "last_reminded_at": nil
      }
    end

    def private_approval_group_microservice_base_response(user:, approval_status: 1)
      {
        "id": 1,
        "name": 'Approval group 1',
        "approval_type": 1,
        "approval_status": approval_status,
        "user_id": user.id,
        "approvals": [
          private_approval_v2_microservice_base_response(user: user)
        ],
        "approval_group_meta": {
            "first_responder_id": nil,
            "response_time": nil
        }
      }
    end

    def public_chain_approval_group_microservice_base_response
      {
        "id": 1,
        "name": 'Approval group 1',
        "rule": 1,
        "status": {
          "id": 1,
          "name": 'requested'
        }
      }
    end

    def private_approval_chain_microservice_base_response(user:, approval_status: 1)
      {
        "id": 1,
        "approval_type": 1,
        "approval_status": 1,
        "created_at": Time.now.utc.iso8601,
        "updated_at": Time.now.utc.iso8601,
        "approval_groups": [
          private_approval_group_microservice_base_response(user: user, approval_status: approval_status)
        ],
        "approval_chain_meta": {
            "first_responder_id": nil,
            "response_time": nil
        }
      }
    end

    def public_approval_chain_microservice_base_response
      {
        "level": 1,
        "rule": 2,
        "approval_status": {
          "id": 0,
          "name": 'requested'
        },
        "approval_groups": [
          public_chain_approval_group_microservice_base_response
        ],
      }
    end

    def private_approval_chain_microservice_response(response: {}, user: nil, approval_status: 1)
      {
        "approval_chain": response.presence || private_approval_chain_microservice_base_response(user: user, approval_status: approval_status),
        "meta": {
          "triggerable_level": 1
        }
      }
    end

    def private_list_approval_chains_microservice_response(response: {}, user: nil)
      {
        "approval_chains":
        [
          response.presence || private_approval_chain_microservice_base_response(user: user)
        ],
        "meta": {
          "triggerable_level": 1
        }
      }
    end

    def private_cancel_approval_groups_microservice_response(response: {}, user: nil, approval_status: 3)
      {
        "approval_chain": response.presence || private_approval_chain_microservice_base_response(user: user, approval_status: approval_status),
        "meta": {
          "triggerable_level": 1
        }
      }
    end

    def multi_status_response(response: false)
      {
        "success": response
      }
    end

    def public_approval_groups_microservice_response(response: {})
      {
        "approval_group": response.presence || public_approval_group_microservice_base_response
      }
    end

    def public_list_approval_groups_response(response: {})
      {
        "approval_groups":
        [
            {
                "id": 1,
                "name": 'Approval Group 1',
                "rule": 1,
                "status":
                {
                    "id": 1,
                    "name": 'requested'
                },
               "level": 1
            }
        ]
      }
    end

    def public_update_approval_chain_microservice_response(response: {})
      {
        "approval_chain": response.presence || public_approval_chain_microservice_base_response
      }
    end

    def public_approval_microservice_base_response
      {
        "id": 2,
        "created_at": '2024-12-15T11:24:56Z',
        "updated_at": '2024-12-18T06:07:45Z',
        "member_id": 1,
        "user_id": 1,
        "level_id": 2,
        "delegatee_id": nil,
        "approval_type": 2,
        "approval_status": {
          "id": 3,
          "name": 'cancelled'
        }
      }
    end

    def public_approval_group_microservice_base_response
      {
        "id": 2,
        "name": 'Approval Group 2',
        "rule": 2,
        "status": {
          "id": 3,
          "name": 'cancelled'
        },
        "created_at": '2024-12-15T11:24:56Z',
        "updated_at": '2024-12-18T06:07:45Z',
        "level": 1,
        "approvals": [
          public_approval_microservice_base_response
        ]
      }
    end

    def validate_json_schema(schema_type, data)
      schema_path = "#{Dir.pwd}/#{SCHEMA_PATH[schema_type]}"
      JSON::Validator.validate!(schema_path, data, strict: false)
    end
  end
end
