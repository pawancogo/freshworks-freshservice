# frozen_string_literal: true
module TimeOff
  class Request < ApplicationRecord
    include ::UtilityConcerns::CentralService

    scope :by_user, ->(user_id = User.current.id) { where(user_id: user_id) }
    scope :order_by_start_date, -> { order(start_date: :desc) }

    scope :timeoff_requests_by_current_user, -> (account = Account.current, user_id = User.current.id) { where(account: account, user_id: user_id) }

    belongs_to_account
    belongs_to :user, class_name: 'User'
    belongs_to :requested_by, class_name: 'User'

    after_commit -> { TimeOff::Services::RequestCallbacksService.handle_after_commit(self, action_performed) }
    central_publishable central_target: :time_off_request, blueprint: TimeOff::RequestBlueprint, on: [:create, :update, :destroy]

    def started?
      start_date <= Time.zone.now
    end

    def past_time_off?
      end_date < Time.zone.now
    end

    private

    def push_to_central_v2?
      return true if central_v2_operation.eql?(:destroy)
      saved_changes?
    end

    def action_performed
      if transaction_include_any_action?([:create])
        :create
      elsif transaction_include_any_action?([:update])
        :update
      elsif transaction_include_any_action?([:destroy])
        :destroy
      end
    end
  end
end
