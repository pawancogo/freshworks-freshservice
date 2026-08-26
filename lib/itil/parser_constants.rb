# frozen_string_literal: true

module Itil::ParserConstants
  PARSER_CHILD = 'c'
  PARSER_PATH = 'p'
  OUTPUT_NAME = 'n'
  PARSER_TYPE = 't'
  PARSER_ID = 'id'
  OUTPUT_DATA_TYPES = [:added, :edited, :removed]
  PARSER_NODE_LIST = [[:name, :path, :type], [:name, :type], [:name, :path], [:path, :type]]
end
