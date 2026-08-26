# frozen_string_literal: true

class UserDelegator
  include ActiveModel::Validations
  include FreshserviceSdk::Msp::Model::Validations

  attr_reader :delegatee_id, :user_id, :end_date, :start_date, :current_user
  attr_accessor :error_options

  validate :verify_user_exists
  validate :verify_delegation_access, if: -> { errors.blank? }
  validate :verify_delegatee_exists, if: -> { @action == :create }
  validate :verify_delegation_exists, if: -> { %i[update show destroy].include?(@action) && errors.blank? }
  validate :verify_duplication_delegation, if: -> { @action == :create && errors.blank? }
  validate :verify_start_date_end_date, if: -> { end_date.present? && effective_start_date.present? && errors.blank? }

  def initialize(params)
    @delegatee_id  = params[:delegatee_id]
    @user_id       = params[:user_id]
    @action        = params[:action]
    @start_date    = params[:start_date]
    @end_date      = params[:end_date]
    @current_user  = params[:current_user]
    @error_options = {}
  end

  private

  def verify_delegatee_exists
    delegatee = find_user(delegatee_id)
    errors.add(:delegatee_id, :delegatee_not_found, code: :not_found) unless delegatee
  end

  def verify_user_exists
    @user = find_user(user_id)
    errors.add(:user_id, :user_not_found, code: :not_found) unless @user
  end

  def verify_delegation_access
    return if current_user.id == user_id.to_i
    return if can_assume_identity?

    errors.add(:user_id, :user_not_authorized_to_manage_delegation)
  end

  def can_assume_identity?
    privilege = @user.customer? ? :assume_contact_identity : :assume_agent_identity
    current_user.privilege?(privilege, options: { check_for_any_workspace: true }) && current_user.can_assume?(@user)
  end

  def find_user(user_id)
    ::Account.current.users.find_by(id: user_id)
  end

  def verify_delegation_exists
    errors.add(:delegation, :delegation_not_found, code: :not_found) unless delegation
  end

  def verify_duplication_delegation
    errors.add(:delegation, :duplicate_value) if delegation
  end

  def verify_start_date_end_date
    parsed_start_date = effective_start_date
    parsed_end_date = Time.zone.parse(end_date)
    errors.add(:end_date, :must_be_at_least_15_minutes_after_start_date) if (parsed_end_date - parsed_start_date) < 15.minutes
  end

  def effective_start_date
    start_date.present? ? Time.zone.parse(start_date) : delegation&.start_date
  end

  def delegation
    @delegation ||= @user.delegation
  end
end
