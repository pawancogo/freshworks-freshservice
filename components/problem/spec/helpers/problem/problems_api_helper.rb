# frozen_string_literal: true
module Problem
  module ProblemsApiHelper
    def build_public_index_params(params = {})
      stub_public_api
      params_hash = {
        order_by: (params[:order_by] || 'created_at'),
        order_type: (params[:order_type] || 'asc'),
        page: (params[:page] || '1'),
        type: 'PROBLEM'
      }
      params_hash[:include] = params[:include] if params[:include]
      params_hash[:filter_name] = params[:filter_name] if params[:filter_name]
      params_hash[:requester_id] = params[:requester_id] if params[:requester_id]
      params_hash[:email] = params[:email] if params[:email]
      params_hash
    end

    def build_private_index_params(params = {})
      stub_private_api
      params_hash = {
        filter: (params[:filter] || 'all'),
        include: (params[:include] || 'requester, problem_status, agent, department, group'),
        order_by: (params[:order_by] || 'created_at'),
        order_type: (params[:order_type] || 'asc'),
        page: (params[:page] || '1'),
        version: '_',
        type: 'PROBLEM'
      }
      params_hash[:query_hash] = params[:query_hash] if params[:query_hash]
      params_hash[:only] = params[:only] if params[:only]
      params_hash[:requester_id] = params[:requester_id] if params[:requester_id]
      params_hash[:email] = params[:email] if params[:email]
      params_hash
    end
  end
end
