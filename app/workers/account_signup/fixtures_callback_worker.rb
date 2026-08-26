# frozen_string_literal: true
module AccountSignup
  class FixturesCallbackWorker < BaseWorker
    include FixturesHelper
    sidekiq_options queue: :signup

    # This worker will trigger the callbacks that are skipped during the fixture seeding
    def perform(args)
      current_account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id).make_current
      MODEL_CLASSES.each do |model_class|
        model_class.constantize.trigger_post_signup_callbacks
      end
    end

    private

    def current_account
      Account.current
    end
  end
end
