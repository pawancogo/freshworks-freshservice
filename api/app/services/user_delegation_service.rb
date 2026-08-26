# frozen_string_literal: true

class UserDelegationService
  attr_reader :response, :error

  PARAM_KEY = :user_delegation

  def initialize(params:, current_user: User.current, validator_class: UserDelegationValidator, delegator_class: UserDelegator, sanitizer: RailsFullSanitizer)
    @user_id           = params[:user_id].to_i
    @delegation_params = params[PARAM_KEY] || {}
    @current_user      = current_user
    @validator_class   = validator_class
    @delegator_class   = delegator_class
    @sanitizer         = sanitizer
    @response          = nil
    @error             = nil
  end

  def show
    return failure(@errors) if validation_failed?(:show)

    success(delegation)
  end

  def create
    return failure(@errors) if validation_failed?(:create)

    sanitize_notes!
    delegation_create
  end

  def update
    return failure(@errors) if validation_failed?(:update)

    sanitize_notes!
    delegation_update
  end

  def destroy
    return failure(@errors) if validation_failed?(:destroy)

    delegation.destroy ? success(delegation) : failure(delegation)
  end

  private

  def target_user
    @target_user ||= ::Account.current.users.find_by(id: @user_id)
  end

  def delegation
    @delegation ||= target_user.delegation
  end

  def validation_failed?(action)
    @errors = validate_params(action)
    @errors.present?
  end

  def validate_params(action)
    validator = build_validator(action)
    return validator unless validator.valid?

    delegator = build_delegator(action)
    return delegator unless delegator.valid?

    nil
  end

  def build_validator(action)
    @validator_class.new(@delegation_params.merge(user_id: @user_id, action: action))
  end

  def build_delegator(action)
    @delegator_class.new(@delegation_params.merge(user_id: @user_id, action: action, current_user: @current_user))
  end

  def delegation_create
    new_delegation = target_user.create_delegation(@delegation_params.merge(user_id: target_user.id, created_by: User.current.id))
    new_delegation.persisted? ? success(new_delegation) : failure(new_delegation)
  end

  def delegation_update
    delegation.update(@delegation_params) ? success(delegation) : failure(delegation)
  end

  def sanitize_notes!
    return unless @delegation_params.key?(:notes)

    raw = @delegation_params[:notes]
    @delegation_params[:notes] = @sanitizer.sanitize(raw)
  end

  def success(resource)
    @response = resource
    @error    = nil
    true
  end

  def failure(resource)
    @response = resource
    @error    = true
    false
  end
end
