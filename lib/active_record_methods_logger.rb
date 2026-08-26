# frozen_string_literal: true
module ActiveRecordMethodsLogger
  private

  def log_caller_info(class_name:, ar_type:)
    locations = caller_locations.select { |loc| loc.path.to_s.include?(Rails.root.to_s) }
    caller_location = locations[1]
    return if caller_location.blank?

    structured_log(caller_location: caller_location, ar_type: ar_type, class_name: class_name)
  end

  def structured_log(caller_location:, ar_type:, class_name:)
    # rubocop:disable Cop/CopDisableFinder, Rails/FilePath
    file_path = caller_location.path.sub("#{Rails.root}/", '')
    # rubocop:enable Cop/CopDisableFinder, Rails/FilePath
    file_name, method_name_from_location = String(caller_location.label).split('#')
    log_content = "model_class=#{class_name},ar_type=#{ar_type},file_path=#{file_path},line_no=#{caller_location.lineno},file_name=#{file_name},method_name=#{method_name_from_location}"
    Rails.logger.info(log_content)
  end

  def prod_env?
    Rails.env.production?
  end
end
