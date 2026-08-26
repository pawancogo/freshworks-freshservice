# frozen_string_literal: true
module Export::CustomReports::Constants::S3Constants
  S3_BUCKET_NAME = S3_CONFIG[:reports_bucket]
  S3_PREFIX = 'fs_report_migration'
  COMMON_FILE_NAME = 'meta.json'
  MIGRATION_SUCCESS_DIR = 'migrated_successfully'
  MIGRATION_FAILURE_DIR = 'migration_failed'
  EDIT_SUCCESS_DIR = 'edited_successfully'
  EDIT_FAILURE_DIR = 'edit_failed'
  DEFAULT_FILE_PATH = 'reports_deprecation/default'

  # Default report migration s3 paths
  CR_MIGRATION_FOLDER = 'custom_reports'
  CR_MIGRATION_DIR = "#{S3_PREFIX}/#{CR_MIGRATION_FOLDER}"
  CR_EDIT_DIR = "#{S3_PREFIX}/#{CR_MIGRATION_FOLDER}"

  DR_MIGRATION_FOLDER = 'default_reports'
  DR_MIGRATION_DIR = "#{S3_PREFIX}/#{DR_MIGRATION_FOLDER}"
  DR_EDIT_DIR = "#{S3_PREFIX}/#{DR_MIGRATION_FOLDER}"
  SCHEDULE_DIRECTORY = 'schedules_information'
end
