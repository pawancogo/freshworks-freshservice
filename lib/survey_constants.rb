# frozen_string_literal: true
module SurveyConstants

  INDEX_FIELDS = %w( active workspace_id).freeze

  SURVEY_SEND_WHILE = {
    "Ticket Closure" => 3,
    "Ticket Resolution" => 2,
    "All Replies" => 1,
    "Agent Specified Emails" => 4
  }.freeze

  SURVEY_ORDERS = {
    "Good to Bad" => 0,
    "Bad to Good" => 1
  }.freeze

  SURVEY_RATINGS = {
    2 => {"Good"=>101, "Bad"=>301},
    3 => {"Good" => 101, "Neutral" => 201, "Bad" => 301},
    4 => {"Very Good" => 101, "Good" => 102, "Bad" => 301, "Very Bad" => 302},
    5 => {"Very Good" => 101, "Good" => 102, "Neutral" => 201, "Bad" => 301, "Very Bad" => 302}
  }.deep_freeze

  SURVEY_CONTENTS = {
    "Very Good" => "Thank you for your feedback! You made our day! Wish to say more? Feel free to add your ideas/suggestions.",
    "Good" =>  "Thank you for your feedback! You made our day! Wish to say more? Feel free to add your ideas/suggestions.",
    "Neutral" => "Thank you for your feedback! Let us know how we can improve your experience.",
    "Bad" => "We're sorry for the inconvenience! Please let us know how we can improve your experience.",
    "Very Bad" => "We're so sorry for the inconvenience caused! Kindly let us know how we can make it up to you."
  }.deep_freeze

  THANK_YOU_MSG = "Thank you! We have successfully submitted your feedback!"

  DEFAULT_NAME = "Default 3-point survey"

  DEFAULT_QUESTION = "Please tell us what you think of your support experience."

  QUESTION_TYPE = {
      1 => "single_select",
      2 => "multi_select",
      3 => "text",
      4 => "rating_star"
  }.freeze

  QUESTION_TYPE_BY_VALUE = QUESTION_TYPE.invert

  RULES_CONDITION_OPERATORS = {
    1 => "is",
    2 => "is_not",
    3 => "includes",
    4 => "does_not_include",
    5 => "is_empty",
    6 => "is_not_empty"
  }.freeze

  RULES_ACTION_OPERATORS = {
    1 => "hide",
    2 => "show",
    3 => "jump_to"
  }.freeze

  RULES_CONDITION_OPERATORS_BY_VALUE = RULES_CONDITION_OPERATORS.invert
  RULES_ACTION_OPERATORS_BY_VALUE = RULES_ACTION_OPERATORS.invert
  QUESTION_LENGTH = 1024
  CHOICE_LENGTH = 255
  CHOICE_MIN_COUNT = 2
  CHOICE_MAX_COUNT = 5
  QUESTION_MAX_COUNT = 10
  QUESTION_MAX_COUNT_V4 = 30

  SURVEY_STATE = {
    active: 1,
    inactive: 0
  }

  QUESTION_PROP = {
      mandatory: 0,
      emoticon: 1,
      score: 2
  }
end
