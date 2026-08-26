# frozen_string_literal: true

module SkillCore
  module Skillsets
    class OperationTracker
      class << self
        def publish_in_progress?(workspace)
          ::BaseRedis.key_exists?(publish_key(workspace))
        end

        def discard_in_progress?(workspace)
          ::BaseRedis.key_exists?(discard_key(workspace))
        end

        def mutation_in_progress?(workspace)
          publish_in_progress?(workspace) || discard_in_progress?(workspace)
        end

        def publish_key(workspace)
          ::Redis::RedisKeys::SKILLSET_PUBLISH_MIGRATION_LOCK % {
            account_id: workspace.account_id,
            workspace_id: workspace.display_id
          }
        end

        def discard_key(workspace)
          ::Redis::RedisKeys::SKILLSET_DISCARD_MIGRATION_LOCK % {
            account_id: workspace.account_id,
            workspace_id: workspace.display_id
          }
        end
      end
    end
  end
end
