# frozen_string_literal: true
class RuboCop::Cop::CopDisableFinder < RuboCop::Cop::Base
  MSG = "Use of 'rubocop:disable' is limited to specific cop"
  def on_new_investigation
    comments = processed_source.comments
    comments.each do |comment|
      next unless comment.text.include?('rubocop:todo') || unallowed_cop_disabled?(comment)
      add_offense(comment.loc.expression, message: format(MSG))
    end
  end
  
  private
  
  def unallowed_cop_disabled?(comment)
    return false unless comment.text.include?('rubocop:disable')
    disabled_cops = RuboCop::DirectiveComment.new(comment).cop_names
    (disabled_cops - cop_config["AllowedCops"]).any?
  end
end
