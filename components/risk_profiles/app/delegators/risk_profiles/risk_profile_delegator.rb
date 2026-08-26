# frozen_string_literal: true

module RiskProfiles
  class RiskProfileDelegator < BaseDelegator
    include ::RiskProfiles::Public::Constants

    attr_accessor :item, :action_name
    attr_reader :permitted_params, :workspace, :cname, :account_id

    validate :validate_risk_profile_count_per_workspace, if: -> { @action_name == :create && errors.blank? }
    validate :validate_name_uniqueness, if: -> { %i[create update save_draft activate_profile].include?(@action_name) && errors.blank? }
    validate :validate_parent_exists, if: -> { @action_name == :create && permitted_params[:status] == 'draft' && permitted_params[:published_risk_profile_id].present? && errors.blank? }
    validate :validate_draft_profile_uniqueness_for_parent, if: -> { @action_name == :create && permitted_params[:status] == 'draft' && permitted_params[:published_risk_profile_id].present? && errors.blank? }
    validate :validate_no_associated_policies_on_destroy, if: -> { @action_name == :destroy && errors.blank? }

    def initialize(options = {})
      @action_name = options[:action_name]&.to_sym
      @workspace = options[:workspace]
      @cname = options[:cname]
      @account_id = options[:account_id]
      @permitted_params = options[:permitted_params]
      @item = options[:record]
      super(@item || RiskProfile.new)
    end

    private

    # Count: each active profile = 1; each standalone draft (no parent) = 1; draft with active parent = 0.
    def validate_risk_profile_count_per_workspace
      return if permitted_params[:status].to_s == 'draft' && permitted_params[:published_risk_profile_id].present?
      current_count = risk_profile_count_for_workspace
      return if current_count < MAX_RISK_PROFILES_PER_WORKSPACE

      errors.add(:base, 'Limit reached per workspace.', code: :invalid_value)
    end

    def risk_profile_count_for_workspace
      @workspace.change_risk_profiles.where(published_risk_profile_id: nil).count
    end

    # Same name allowed only for parent and its draft - if same name is found check for an active profile - check if it is its draft profile and vice-versa.
    def validate_name_uniqueness
      scope = @workspace.change_risk_profiles.where('LOWER(name) = ?', @permitted_params[:name].to_s.downcase)
      scope = item&.persisted? ? scope.where.not(id: item.id) : scope
      return unless scope.exists?

      status = @permitted_params[:status]&.to_sym
      name_exists_for_same_status_scope = scope.where(status: status).exists?
      if name_exists_for_same_status_scope
        return errors.add(:name, duplicate_profile_name_message) unless promote_draft_to_parent_same_name_allowed?(scope)
      end

      if status == :active
        validate_name_uniqueness_for_active(scope)
      else
        validate_name_uniqueness_for_draft(scope)
      end
    end

    def validate_name_uniqueness_for_active(scope)
      draft_profile_with_same_name = scope.where(status: :draft).first
      is_draft_profile_of_this_record = draft_profile_with_same_name && item.id.present? && (draft_profile_with_same_name.published_risk_profile_id == item.id)
      errors.add(:name, duplicate_profile_name_message) if scope.where(status: :draft).exists? && !is_draft_profile_of_this_record
    end

    def promote_draft_to_parent_same_name_allowed?(scope)
      @action_name == :activate_profile && item&.draft? && item.published_risk_profile_id.present? &&
        scope.where(status: :active).where(id: item.published_risk_profile_id).exists?
    end

    def validate_name_uniqueness_for_draft(scope)
      parent_id = @permitted_params[:published_risk_profile_id] || item&.published_risk_profile_id
      active_profile_with_same_name = scope.where(status: :active).first
      is_parent_profile_of_this_record = active_profile_with_same_name && parent_id.present? && parent_id.to_i == active_profile_with_same_name.id
      errors.add(:name, duplicate_profile_name_message) if active_profile_with_same_name && !is_parent_profile_of_this_record
    end

    def validate_parent_exists
      return if @workspace.change_risk_profiles.exists?(id: @permitted_params[:published_risk_profile_id])
      errors.add(:published_risk_profile_id, 'Parent ID must be a valid risk profile in the current workspace', code: :invalid_value)
    end

    def validate_draft_profile_uniqueness_for_parent
      return unless @workspace.change_risk_profiles.exists?(published_risk_profile_id: @permitted_params[:published_risk_profile_id], status: :draft)
      errors.add(:published_risk_profile_id, 'A draft already exists for this parent profile', code: :invalid_value)
    end

    def associated_policies_published_count
      risk_profile_id = @item.id
      policies_by_profile = ::Policy::Policies::FetchAssociatedPoliciesService.new(
        policy_attribute: 'action_data',
        risk_profile_ids: [risk_profile_id],
        only_count_flag: true
      ).call
      count = policies_by_profile.dig(risk_profile_id, :count) || 0
      count
    end

    def validate_no_associated_policies_on_destroy
      return if associated_policies_published_count.zero?
      errors.add(:base, 'Risk policies must be unlinked to delete the risk profile', code: :invalid_value)
    end

    def duplicate_profile_name_message
      I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: permitted_params[:name].to_s.strip)
    end
  end
end
