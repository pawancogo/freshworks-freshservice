# frozen_string_literal: true
class JsonDrop
  include Itil::ParserConstants
  attr_reader :source

  def initialize(source)
    @source = source
  end

  def resolve_path(paths)
    begin
      @mappings = @source[:output_data]
      while paths.present?
        current_path = paths.shift
        traverse(current_path, paths)
      end
      return if @mappings.is_a?(Array)
      resolved_value = JsonPath.new(@mappings[PARSER_PATH]).on(@source[:source])
      resolved_value = filter_pattern?(@mappings[PARSER_PATH]) ? resolved_value : resolved_value.first
      return (resolved_value.present? && (resolved_value.is_a?(Hash) || resolved_value.is_a?(Array))) ? resolved_value.to_json : resolved_value
    rescue Exception => e
      Rails.logger.info("Error while resolving JSON path #{e.inspect} for path: #{paths} for account_id: #{Account.current.id}")
    end
  end

  def traverse(current_path, paths)
    find = false
    @mappings.each do |output|
      if current_path == output[OUTPUT_NAME]
        @mappings = (paths.length == 0) ? output : output[PARSER_CHILD]
        find = true
      end
      if find == false
        @mappings = output[PARSER_CHILD]
        traverse(current_path, paths)
      end
    end
  end

  def to_liquid
    self
  end

  private

  def filter_pattern?(path)
    # [/\$.*\.\*.*/] - considered as filter expression when $.* or $..* - Anything that ends with *.
    # [/\$.*\[(([^0-9'"]+)|([0-9]*[^0-9'"]+[0-9]*)).*\].*/] - considered as filter expression when no numbers are
    # present inside square brackets or no two numbers are present next to each other inside square brackets
    # or no string is present inside the square brackets.
    path.scan(/\$.*\.\*.*/).present? || (path.scan(/\$.*\[(([^0-9'"]+)|([0-9]*[^0-9'"]+[0-9]*)).*\].*/).present?)
  end
end
