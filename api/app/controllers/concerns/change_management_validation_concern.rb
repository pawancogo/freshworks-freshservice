module ChangeManagementValidationConcern extend ActiveSupport::Concern
	
  included do
    before_action :validate_create_draft, only: [:create_draft]
    before_action :validate_update_draft, only: [:update_draft]
    before_action :validate_toggle_state , only: [:toggle_state]
    before_action :validate_publish_draft , only: [:publish_draft]
    before_action :validate_request, only:[:update_draft, :draft_and_publish, :publish_draft], unless: proc { params[:skip_sync_error] == true }
    before_action :validate_draft_and_publish, only: [:draft_and_publish]
  end

	def validate_update_draft
      if @item.status != StateMachine::StateFlow::STATES[:draft] 
        error_code = :not_a_draft
      elsif (!params[:state_flow][:parent_id].nil? && params[:state_flow][:parent_id].to_i != @item.parent_id)
        error_code = :draft_parent_change
      end
      render_request_error(:action_restricted, 403, action: "update_draft", 
        reason: ChangeManagementConstants::ERROR_MESSAGE_MAP[error_code]) and return if error_code 
    end

    def validate_create_draft
      parent_id = params[:state_flow][:parent_id].to_i
      if parent_id.zero?
        error_code = :empty_parent 
      elsif scoper.find(parent_id).status == StateMachine::StateFlow::STATES[:draft]
        error_code = :draft_parent
      elsif scoper.draft.where(parent_id: parent_id).any?
        error_code = :duplicate_draft
      end
      render_request_error(:action_restricted, 403, action: "create_draft", 
        reason: ChangeManagementConstants::ERROR_MESSAGE_MAP[error_code]) and return if error_code
    end

    def validate_toggle_state
      unless [StateMachine::StateFlow::STATES[:inactive], StateMachine::StateFlow::STATES[:active]].include?(@item.status)
        render_request_error(:action_restricted, 403, action: "toggle_state", 
        reason: ChangeManagementConstants::ERROR_MESSAGE_MAP[:draft_toggle_state])
      end
    end

    def validate_publish_draft
      if @item.status != StateMachine::StateFlow::STATES[:draft]
        render_request_error(:action_restricted, 403, action: "publish_draft", 
        reason: ChangeManagementConstants::ERROR_MESSAGE_MAP[:item_not_draft])
      end
    end

    def validate_draft_and_publish
      parent_status = scoper.find(params[:state_flow][:parent_id]).status
      render_request_error(:lifecycle_already_published, 403) if parent_status == StateMachine::StateFlow::STATES[:archive]
    end

    def validate_request
      if @item && @item.updated_at.to_i != params[:token]
        render_request_error(:item_not_in_sync, 403)
      end
    end

end