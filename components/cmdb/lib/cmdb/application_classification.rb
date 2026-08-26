# frozen_string_literal: true
module Cmdb::ApplicationClassification
  YAML.load_file("#{Rails.root}/config/cmdb_application.yml").each do |k, v|
    const_set(k.upcase, v)
  end

  def software_info(app_name)
    info = SOFTWARE[app_name.gsub(/\s+\d+\z/, '').gsub(/\s+/, ' ').downcase]
    return info if !info.nil?
    status = (IGNORED_LIST.find_index { |p| true if app_name.index(Regexp.new("(\\A|\\s)#{p}(\\s|\\z)", true)) }) ? 'ignored' : nil
    info = { 'type' => status }
    info
  end
end
