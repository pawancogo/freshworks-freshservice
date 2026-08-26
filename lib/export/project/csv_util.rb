# frozen_string_literal: true
require 'csv'

module Export
  module Project
    module CsvUtil
  def serialize_active_record(file_path, relation)
    total_rows = serialize_fields(file_path, relation.columns, relation.rows)
    total_rows
  end

  def serialize_fields(file_path, column_names, values)
    total_rows = 0
    ::CSV.open(file_path, 'wb') do |csv|
      csv << column_names
      values.each do |row|
        csv << row
        total_rows += 1
      end
    end
    total_rows
  end

  def parse_csv(csv_text)
    CSV.parse(csv_text, headers: true)
  end

  def parse_csv_users(user_csv)
    parsed_users = []
    users = parse_csv(user_csv)
    users.each do |user|
      parsed_users << {
        fr_user_access: user['privileges']&.to_sym,
        user: {
          email: user['email'],
          first_name: user['name'],
          helpdesk_agent: false,
          address: user['address'],
          time_zone: user['time_zone'],
          time_format: user['time_format'],
          language: user['language'],
          privileges: Export::Project::Constants::USER_PRIVS_BY_FR_ACCESS_TYPE[user['privileges']&.to_sym],
          active: user['status'].present? && !user['status'].eql?('deactivated')
        }
      }
    end
    parsed_users
  end
    end
  end
end
