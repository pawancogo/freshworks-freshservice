# =====================================================================================================
# This rake task helps to generate the language files by combining keys from crowdin and prestaging
#
# Author: John Collins <arokia.joseph@freshworks.com>
#
# Description:
# For common translation work, get the crowdin file and save it as 'crowdin-<language>.yml' (say crowdin-fr.yml for french) in tmp directory
# run this rake task to generate language.yml and language.json containing keys from both crowdin and prestaging
#
# Invocation:
#    bundle exec rake combine:translation:files
# ======================================================================================================

namespace "combine:translation:files" do

  # Default task
  task export: [:export_yml, :export_json]

  ###################################################################################################
  desc "Generates language.yml files by combining keys from crowdin and prestaging"
  ###################################################################################################
  # Invocation:
  # bundle exec rake combine:translation:files:export_yml
  task :export_yml => :environment do
    lang = ENV['LANG']
    abort('Can execute only in development environment') unless Rails.env.development?
    puts "loading prestaging en.yml (tmp/prestaging-en.yml)"
    prestaging_en_yml = YAML.load_file("#{Rails.root}/tmp/prestaging-en.yml")
    puts "loading prestaging #{lang}.yml (tmp/prestaging-#{lang}.yml)"
    prestaging_lang_yml = YAML.load_file("#{Rails.root}/tmp/prestaging-#{lang}.yml")
    puts "loading crowdin #{lang}.yml (config/locales/#{lang}.yml)"
    crowdin_lang_yml = YAML.load_file("#{Rails.root}/config/locales/#{lang}.yml")
    # recursively merging crowdin and prestaging language yml files
    final_lang_yml = prestaging_lang_yml.merge_recursive(crowdin_lang_yml)
    # delete the extra keys from final_lang
    remove_missing_keys(prestaging_en_yml.values.first, final_lang_yml.values.first)
    puts "writing file in original directory (config/locales/#{lang}.yml)"
    File.open("#{Rails.root}/config/locales/#{lang}.yml", 'w') {|f| f.write Psych.dump(final_lang_yml, line_width: -1) }
    puts "*** changing UNICODES to emoji in newly generated file ***"
    unicode_to_emoji(lang)
    puts "*** success ***"
  end

  ###################################################################################################
  desc "Generates language.json files by combining keys from crowdin and prestaging"
  ###################################################################################################
  # Invocation:
  # bundle exec rake combine:translation:files_json
  task :export_json do
    lang = ENV['LANG']
    abort('Can execute only in development environment') unless Rails.env.development?
    puts "loading prestaging en.json (tmp/prestaging-en.json)"
    prestaging_en_json_file = File.open("#{Rails.root}/tmp/prestaging-en.json")
    prestaging_en_json = JSON.load prestaging_en_json_file
    puts "loading prestaging #{lang}.json (tmp/prestaging-#{lang}.json)"
    prestaging_lang_json_file = File.open("#{Rails.root}/tmp/prestaging-#{lang}.json")
    prestaging_lang_json = JSON.load prestaging_lang_json_file
    puts "loading crowdin #{lang}.json (frontend/translations/#{lang}.json)"
    crowdin_lang_json_file = File.open("#{Rails.root}/frontend/translations/#{lang}.json")
    crowdin_lang_json = JSON.load crowdin_lang_json_file
    # recursively merging crowdin and prestaging language yml files
    final_lang_json = prestaging_lang_json.merge_recursive(crowdin_lang_json)
    # delete the extra keys from final_lang
    remove_missing_keys(prestaging_en_json, final_lang_json)
    puts "writing file in original directory (frontend/translations/#{lang}.json)"
    File.open("#{Rails.root}/frontend/translations/#{lang}.json","w") { |f| f.write(JSON.pretty_generate(final_lang_json, :indent => "\t")) }
    puts "*** success ***"
  end

  ###################################################################################################
  desc "Generates language.json files by combining keys from crowdin and current branch"
  ###################################################################################################
  # Download the translation files from crowdin using the export option
  # Move the folder inside the 'tmp' directory
  # Rename the folder as 'crowdin-json'
  # Pass the file name and language as a parameter while triggering the rake job as mentioned below
  # Invocation:
  # FILE_NAME=25_01_2024_FS-12345_stellar LANG=ar,ca,cs,cy-GB,da,de,es,es-LA,et,fi,fr,he,hr,hu,id,it,ja-JP,ko,lv-LV,nl,nb-NO,pl,pt-BR,pt-PT,ro,ru-RU,sk,sl,sv-SE,th,tr,uk,vi,zh-CN,zh-TW bundle exec rake combine:translation:files:custom_export_json
  task :custom_export_json do
    abort('Can execute only in development environment') unless Rails.env.development?
    languages = ENV['LANG']
    file_name = ENV['FILE_NAME']
    # For the following languages, Crowdin has its own locale codes whereas we have our own.
    # We transform our locale codes to their codes for correctly loading the file from the corresponding language folders in order to reduce manual work.
    # If we add a new language in the future that doesn't adhere to our locale code, remember to update it here.
    CROWDIN_LANG_NAME_HASH = {
      'cy-GB' => 'cy',
      'es'    => 'es-ES',
      'es-LA' => 'es-MX',
      'ja-JP' => 'ja',
      'lv-LV' => 'lv',
      'nb-NO' => 'no',
      'ru-RU' => 'ru',
    }.freeze
    languages.split(',').each do |lang|
      begin
        puts "loading current branch #{lang}.json (frontend/translations/#{lang}.json)"
        current_branch_lang_json_file = File.open("#{Rails.root}/frontend/translations/#{lang}.json")
        current_branch_lang_json = JSON.load current_branch_lang_json_file
        crowdin_folder_name = CROWDIN_LANG_NAME_HASH[lang] || lang
        puts "loading crowdin #{lang}.json (tmp/crowdin-json/#{crowdin_folder_name}/#{file_name}.json)"
        crowdin_lang_json_file = File.open("#{Rails.root}/tmp/crowdin-json/#{crowdin_folder_name}/#{file_name}.json")
        crowdin_lang_json = JSON.load crowdin_lang_json_file
        # recursively merging crowdin and current branch language json files
        final_lang_json = current_branch_lang_json.merge_recursive(crowdin_lang_json)
        puts "writing file in original directory (frontend/translations/#{lang}.json)"
        File.open("#{Rails.root}/frontend/translations/#{lang}.json","w") { |f| f.write(JSON.pretty_generate(final_lang_json, :indent => "\t")) }
        puts "*** success ***"
      rescue => e
        puts "Error ouccured while processing #{lang} - #{e.message}"
      end
    end
  end

  private

  def remove_missing_keys(prestaging_en, final_lang)
    final_lang.each do |k,v|
      final_lang.delete(k) if final_lang[k].class != prestaging_en[k].class || !prestaging_en.keys.include?(k)
      if final_lang[k].is_a?(Hash)
        if prestaging_en[k].is_a?(Hash)
          remove_missing_keys(prestaging_en[k], final_lang[k])
        else
          final_lang.delete(k)
        end
      end
    end
  end

  def unicode_to_emoji(lang)
    final_hash = File.read("#{Rails.root}/config/locales/#{lang}.yml")
    Helpdesk::Utils::LocaleMethods::UNICODE_EMOJI_MAP.each do |k, v|
      final_hash.gsub!(k.to_s, v)
    end
    File.open("#{Rails.root}/config/locales/#{lang}.yml", "w") { |file| file.puts final_hash }
  end
end
