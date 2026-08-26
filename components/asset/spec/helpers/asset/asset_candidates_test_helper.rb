# frozen_string_literal: true

module Asset
  module AssetCandidatesTestHelper
    def asset_candidates_index_pattern(candidates, meta_hash)
      {
        'asset_candidates' => candidates.map { |candidate| asset_candidate_hash(candidate) },
        'meta' => meta_hash
      }.as_json
    end

    def asset_candidates_show_pattern(asset_candidate)
      {
        'asset_candidate': asset_candidate_hash(asset_candidate)
      }.as_json
    end

    def asset_candidate_hash(asset_candidate)
      {
        id: asset_candidate.id,
        created_at: asset_candidate.created_at,
        updated_at: asset_candidate.updated_at,
        source_id: asset_candidate.source_id,
        source_type: asset_candidate.source_type,
        meta: asset_candidate.meta,
        discovered_asset_name: asset_candidate.discovered_asset_name,
        asset_id: asset_candidate.asset_id,
        deleted: asset_candidate.deleted
      }.tap { |hsh| hsh[:workspace_id] = asset_candidate.workspace_id if Account.current.multi_workspace_mode? }
    end
  end
end
