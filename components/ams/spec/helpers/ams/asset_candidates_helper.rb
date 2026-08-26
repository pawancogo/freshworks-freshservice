# frozen_string_literal: true

require_relative 'channel_auth_helper'
module Ams
  module AssetCandidatesHelper
    include ChannelAuthHelper

    def asset_candidate_response(asset_candidate)
      {
        asset_candidate: {
          id: asset_candidate.id,
          account_id: @account.id,
          source_id: asset_candidate.source_id,
          source_type: asset_candidate.source_type,
          meta: asset_candidate.meta,
          discovered_asset_name: asset_candidate.discovered_asset_name,
          asset_id: asset_candidate.asset_id,
          deleted: asset_candidate.deleted,
          created_at: asset_candidate.created_at,
          updated_at: asset_candidate.updated_at,
          workspace_id: asset_candidate.workspace_id
        }
      }
    end
  end
end
