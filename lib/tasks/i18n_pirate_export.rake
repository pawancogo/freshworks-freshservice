# =====================================================================================================
# This rake task helps to remove the pirate language placeholders from en.yml
#
# Author: Seetharaman Chandramouli <seetharaman.chandramouli@freshworks.com>
#
# Description:
# Pirate language is supported only for 'en'. For raising translation requests for non-en files,
# run this rake task to generate en.yml and en.json without the module placeholders.
#
# Example:
# en.yml                 --> 'admin.workflow.modules.ticket': '%{{Ticket}}'
# en-translations.yml    --> 'admin.workflow.modules.ticket': 'Ticket'
#
# Supported locales :
# :en
#
# Invocation:
#    bundle exec rake i18n:pirate:export
# ======================================================================================================

namespace "i18n:pirate" do

  # Default task
  task export: [:export_yml, :export_json]

  ###################################################################################################
  desc "Removes the pirate language placeholders from en.yml"
  ###################################################################################################
  # Invocation:
  # bundle exec rake i18n:pirate:export_yml               ---> Removes the placeholder from en.yml
  task :export_yml => :environment do
    abort('Can execute only in development environment') unless Rails.env.development?
    puts "*** loading the YML file ***"
    en_yml_file_contents = YAML.load_file("config/locales/en.yml")
    module_names = en_yml_file_contents["en"].delete("module_names")
    puts "*** generating non-pirate YML strings ***"
    final_hash = iterate(en_yml_file_contents, '', module_names, /%{{([\w]*)}}/)
    puts "*** writing non-pirate strings to config/locales/en-translations.yml ***"
    File.open("config/locales/en-translations.yml", 'w') { |file| file.write(Psych.dump(final_hash, line_width: -1)) }
    puts "*** changing UNICODES to emoji in newly generated file ***"
    unicode_to_smiley
    puts "*** comparing generated file with original ***"
    en_yml_file_contents = YAML.load_file("config/locales/en.yml")
    en_yml_file_contents["en"].delete("module_names")
    final_hash = YAML.load_file("config/locales/en-translations.yml")
    mismatch = validate_en_yml(en_yml_file_contents, '', module_names, /%{{([\w]*)}}/, final_hash, [])
    if mismatch.present?
      File.delete("config/locales/en-translations.yml")
      abort("*** Aborting and deleting the file ***")
    end
    puts "*** success ***"
  end

  ###################################################################################################
  desc "Removes the pirate language placeholders from en.json"
  ###################################################################################################
  # Invocation:
  # bundle exec rake i18n:pirate:export_json              ---> Removes the placeholder from en.json
  task :export_json do
    abort('Can execute only in development environment') unless Rails.env.development?
    puts "*** loading the JSON file ***"
    en_json_file_contents = File.read("frontend/translations/en.json")
    en_yml_file_contents = YAML.load_file("config/locales/en.yml")
    module_names = en_yml_file_contents["en"]["module_names"]
    en_file_data = JSON.parse(en_json_file_contents)
    en_flat_hash = flatten_data_hash(en_file_data)
    puts "*** generating non-pirate JSON strings ***"
    final_hash = iterate(en_flat_hash, '', module_names, /'{([\w]*)}'/)
    en_unflat_hash = unflatten_data_hash(final_hash)
    puts "*** writing non-pirate strings to frontend/translations/en-translations.json ***"
    File.open("frontend/translations/en-translations.json", 'w') do |file|
      formatted = JSON.pretty_generate(en_unflat_hash, indent: "\t")
      file.write(formatted)
    end
    puts "*** success ***"
  end

  private

  def iterate(lang_hash, parent = "", module_names, pattern)
    lang_hash.each do |k, v|
      path = parent + k.to_s
      if v.is_a?(Hash)
        iterate(v, path + ".", module_names, pattern)
      else
        begin
          if v.scan(pattern).present?
            v.gsub!(pattern) do
              module_names[$1]
            end
          end
        rescue
        end
      end
    end
  end

  def validate_en_yml(lang_hash, parent = "", module_names, pattern, final_hash, mismatch)
    lang_hash.each do |k, v|
      path = parent + k.to_s
      if v.is_a?(Hash)
        validate_en_yml(v, path + ".", module_names, pattern, final_hash, mismatch)
      else
        begin
          full_path = parent.split('.')
          full_path << k
          if v.scan(pattern).present?
            v.gsub!(pattern) do
              module_names[$1]
            end
          end
          final_value = final_hash.dig(*full_path)
          if !final_value.eql?(v)
            mismatch << full_path.join('.')
            puts "------------------------------------------------------------------------------------------"
            puts "Output mismatch for: #{full_path.join('.')}"
            puts
            puts "Orignal value: #{v}\n"
            puts
            puts "After removal of placeholders: #{final_value}"
          end
        rescue
        end
      end
    end
    mismatch
  end

  # If new emoji is used in en.yml kindly add the unicode and the corresponding emoji here
  def unicode_to_smiley
    final_hash = File.read("config/locales/en-translations.yml")
    Helpdesk::Utils::LocaleMethods::UNICODE_EMOJI_MAP.each do |k, v|
      final_hash.gsub!(k.to_s, v)
    end
    File.open("config/locales/en-translations.yml", "w") { |file| file.puts final_hash }
  end

  def flatten_data_hash(ember_json_file_data)
    flatten_hash(ember_json_file_data)
  end

  def flatten_hash(param, prefix = nil)
    param.reduce({}) do |a, (k, v)|
      v.is_a?(Hash) ? a.merge(flatten_hash(v, "#{prefix}#{k}.")) : a.merge("#{prefix}#{k}".to_sym => v)
    end
  end

  def unflatten_data_hash(flat_json_data_hash)
    new_hash = unflatten_hash(flat_json_data_hash)
    new_hash.deep_stringify_keys!
  end

  def unflatten_hash(param)
    param.map do |pkey, pvalue|
      pkey.to_s.split(".").reverse.inject(pvalue) do |value, key|
        {key.to_sym => value}
      end
    end.inject(&:deep_merge)
  end

end
