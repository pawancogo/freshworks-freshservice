# frozen_string_literal: true
module ChangeLifecycleErrorsHelper
  def render_change_lifecycle_errors
    render_data(construct_lifecycle_rules_error(@item.errors[:lifecycle_rules].dup), status: :bad_request)
  end

  private

  def construct_lifecycle_rules_error(error_msg_arrofhash, error_field_mappings = Itil::ApiItilConstants::FIELD_MAPPINGS)
    error_msg = {
      errors: [
        code: :violated_change_lifecycle,
        description: {},
        message: ErrorConstants::ERROR_MESSAGES[:violated_change_lifecycle_rules]
      ]
    }
    error_msg_arrofhash.each do |err|
      err.each do |title, msg|
        if error_field_mappings.key?(title) || error_field_mappings.key?(title.to_sym)
          title = (error_field_mappings[title] || error_field_mappings[title.to_sym]).to_s
        elsif title.split('_').last.to_i == Account.current.id
          title = "#{title.split('_')[0..-2].join('_')}"
        end
        error_msg[:errors][0][:description][title] = msg
      end
    end
    error_msg
  end
end
