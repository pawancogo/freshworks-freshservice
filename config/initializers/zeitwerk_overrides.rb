# frozen_string_literal: true

if Rails.autoloaders.zeitwerk_enabled?
  # Rails.autoloaders.main.log!
  Rails.autoloaders.main.inflector.inflect('ci_level_0_field' => 'CiLevel_0Field')
  Rails.autoloaders.main.inflector.inflect('ci_level_1_field' => 'CiLevel_1Field')
  Rails.autoloaders.main.inflector.inflect('ci_level_2_field' => 'CiLevel_2Field')
  Rails.autoloaders.main.inflector.inflect('ci_level_3_field' => 'CiLevel_3Field')
  Rails.autoloaders.main.inflector.inflect('ci_level_4_field' => 'CiLevel_4Field')
  Rails.autoloaders.main.inflector.inflect('archived_db' => 'ArchivedDB')

  features = Rails.root.join('app/models/features').to_s
  Rails.autoloaders.main.collapse(features)
  unless Rails.application.config.eager_load
    Rails.application.config.to_prepare do
      Rails.autoloaders.main.eager_load_dir(features)
    end
  end

  if Rails.env.production?
    Rails.autoloaders.main.ignore(Rails.root.join('app/workers/db_migration_worker.rb').to_s)
    Rails.autoloaders.main.ignore(Rails.root.join('app/workers/data_populator/').to_s)
    Rails.autoloaders.main.ignore(Rails.root.join('lib/internal_staging_bots/helper.rb').to_s)
    Rails.autoloaders.main.ignore(Rails.root.join('lib/redis/test_language_redis.rb').to_s)
    Rails.autoloaders.main.ignore(Rails.root.join('app/controllers/fdadmin/internal_staging_bots_controller.rb').to_s)
  end
end
